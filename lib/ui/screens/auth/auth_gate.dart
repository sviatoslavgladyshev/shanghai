import "dart:async";

import "package:firebase_auth/firebase_auth.dart";
import "package:flutter/scheduler.dart";
import "package:flutter/widgets.dart";

import "../../../core/theme/theme.dart";
import "../../../core/utils/status_bar.dart";
import "../../../services/auth_service.dart";
import "../../../services/design_service.dart";
import "../../../services/home_initial_data_service.dart";
import "../../../services/moderation_guard_service.dart";
import "../../widgets/misc/immersive_loading_scene.dart";
import "../onboarding/post_signup_onboarding_flow_screen.dart";
import "../shared/main_host.dart";
import "account_banned_screen.dart";
import "auth_intro_screen.dart";

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  String? _activeUid;

  bool _verifyingUser = false;
  bool _userVerified = false;

  bool _checkingSignUp = false;
  bool? _signUpCompleted;
  AccountRecoveryAvailableException? _recoveryInfo;
  bool _accountRecoverySubmitting = false;

  bool _preloadingMainData = false;
  bool _mainDataPreloaded = false;

  // ── timing ──────────────────────────────────────────────────────────────
  static DateTime? _t0;
  static String _ts() {
    final t = _t0;
    if (t == null) return '[+??ms]';
    return '[+${DateTime.now().difference(t).inMilliseconds}ms]';
  }

  @override
  void initState() {
    super.initState();
    unawaited(AuthService.restoreLocalSessionState());
  }

  void _resetState() {
    _verifyingUser = false;
    _userVerified = false;
    _signUpCompleted = null;
    _recoveryInfo = null;
    _accountRecoverySubmitting = false;
    _checkingSignUp = false;
    _preloadingMainData = false;
    _mainDataPreloaded = false;
  }

  void _syncUser(User? user) {
    if (user == null) {
      _activeUid = null;
      _resetState();
      MainHost.resetPersistedNavigation();
      return;
    }

    if (_activeUid != user.uid) {
      _t0 = DateTime.now();
      debugPrint(
        '[AuthGate] ══ new user uid=…${user.uid.substring(user.uid.length - 6)} ══',
      );
      _resetState();
      MainHost.resetPersistedNavigation();
      _activeUid = user.uid;
    }
  }

  Future<void> _verifyUserStillExists(User user) async {
    debugPrint('[AuthGate] ${_ts()} verify_user: START');
    final sw = Stopwatch()..start();
    try {
      await user.reload();
    } on FirebaseAuthException catch (error) {
      debugPrint(
        '[AuthGate] ${_ts()} verify_user: FirebaseAuthException ${error.code} after ${sw.elapsedMilliseconds}ms',
      );
      if (error.code == "user-disabled") {
        debugPrint("[AuthGate] User disabled, triggering moderation block");
        _resetState();
        await ModerationGuardService.reportBlocked(
          message: "Your account has been restricted.",
          code: "ACCOUNT_BANNED",
          source: "firebase_auth",
          forceSignOut: true,
        );
        return;
      }

      final shouldForceSignOut =
          error.code == "user-not-found" || error.code == "invalid-user-token";

      if (shouldForceSignOut) {
        debugPrint(
          "[AuthGate] User no longer valid (${error.code}), signing out",
        );
        if (mounted) {
          _resetState();
          await AuthService.signOut();
        }
        return;
      }

      debugPrint(
        "[AuthGate] reload FirebaseAuthException (non-fatal) ${error.code}: ${error.message}",
      );
    } catch (error) {
      debugPrint("[AuthGate] reload failed (non-fatal): $error");
    }

    debugPrint(
      '[AuthGate] ${_ts()} verify_user: DONE in ${sw.elapsedMilliseconds}ms',
    );
    _setStateSafe(() {
      _userVerified = true;
      _verifyingUser = false;
    });
  }

  Future<void> _checkSignUpStatus() async {
    final uid = _activeUid;
    debugPrint('[AuthGate] ${_ts()} signup_check: START');
    final sw = Stopwatch()..start();
    try {
      await AuthService.ensureCurrentUserProfileDocument();
    } on AccountRecoveryAvailableException catch (error) {
      _setStateSafe(() {
        if (_activeUid != uid) return;
        _recoveryInfo = error;
        _checkingSignUp = false;
      });
      return;
    } catch (error) {
      debugPrint(
        "[AuthGate] Failed to persist allowed user profile (non-fatal): $error",
      );
    }
    debugPrint(
      '[AuthGate] ${_ts()} signup_check: ensureProfile done in ${sw.elapsedMilliseconds}ms',
    );

    final completed = await AuthService.isSignUpCompleted();
    debugPrint(
      '[AuthGate] ${_ts()} signup_check: DONE completed=$completed in ${sw.elapsedMilliseconds}ms',
    );
    _setStateSafe(() {
      if (_activeUid != uid) return;
      _signUpCompleted = completed;
      _checkingSignUp = false;
    });
  }

  Future<void> _preloadMainData(User user) async {
    if (_preloadingMainData) return;
    final uid = user.uid;
    _preloadingMainData = true;
    debugPrint('[AuthGate] ${_ts()} preload: START');
    final sw = Stopwatch()..start();
    _setStateSafe(() {
      _preloadingMainData = true;
    });

    // Fast path: warm service caches from disk so home renders instantly,
    // then kick off a background network refresh.
    try {
      final diskData = await HomeInitialDataService.loadFromDisk();
      debugPrint(
        '[AuthGate] ${_ts()} preload: disk=${diskData != null ? "HIT (${diskData.designs.length} designs)" : "MISS"} in ${sw.elapsedMilliseconds}ms',
      );
      if (diskData != null && _activeUid == uid) {
        HomeInitialDataService.populateCachesFrom(diskData);
        debugPrint(
          '[AuthGate] ${_ts()} preload: caches populated from disk — firing background refresh',
        );
        _setStateSafe(() {
          if (_activeUid == uid) {
            _mainDataPreloaded = true;
            _preloadingMainData = false;
          }
        });
        unawaited(
          HomeInitialDataService.fetchAndCache(
            forceRefresh: true,
          ).catchError((_) => null),
        );
        // Runs concurrently with the background list refresh above — not
        // sequentially after it. allChecksDone gates on this, but
        // verify_user/signup_check already take ~0.4-2s+ on their own, so
        // this rarely adds visible splash time; the timeout caps the worst
        // case so a slow network can't hang the splash indefinitely.
        unawaited(_prefetchRecentDesignDetails(uid));
        return;
      }
    } catch (_) {}

    // Slow path: no disk data, wait for the network (first launch behaviour).
    debugPrint(
      '[AuthGate] ${_ts()} preload: no disk data — fetching from network',
    );
    try {
      await HomeInitialDataService.fetchAndCache();
    } catch (error) {
      debugPrint(
        "[AuthGate] ${_ts()} preload: network fetch failed (non-fatal): $error",
      );
    }

    // This path already blocks the splash on the full network fetch, so
    // there's no separate "concurrent with what" framing — just await it
    // inline before flipping the flags below.
    await _prefetchRecentDesignDetails(uid);

    debugPrint(
      '[AuthGate] ${_ts()} preload: DONE (network path) in ${sw.elapsedMilliseconds}ms',
    );
    _setStateSafe(() {
      if (_activeUid == uid) {
        _mainDataPreloaded = true;
      }
      _preloadingMainData = false;
    });
  }

  /// Warms full furniture/concepts for the most recent designs so opening
  /// one from Home is instant — see DesignService.prefetchDesignDetails.
  /// Best-effort: any design that doesn't get warmed in time just falls
  /// back to DesignResultScreen's normal on-demand fetch when opened.
  Future<void> _prefetchRecentDesignDetails(String uid) async {
    final recentIds = (DesignService.cachedDesigns ?? const [])
        .take(3)
        .map((design) => design.id)
        .where((id) => id.trim().isNotEmpty)
        .toList();

    if (recentIds.isNotEmpty) {
      try {
        await DesignService.prefetchDesignDetails(
          recentIds,
          timeout: const Duration(seconds: 3),
        );
      } catch (_) {
        // Best-effort warm-up — failures here should never block the splash.
      }
    }

    // Best-effort warm-up only; no UI state depends on completion.
  }

  Future<void> _onOnboardingComplete() async {
    try {
      await AuthService.completeSignUp();
    } catch (error) {
      // Non-fatal: profile sync can retry later; don't block the user from
      // entering the app because of a transient backend/Firestore hiccup.
      debugPrint('[AuthGate] completeSignUp failed (non-fatal): $error');
    }
    _setStateSafe(() {
      _signUpCompleted = true;
    });
  }

  Future<void> _handleRecoveryChoice(AccountRecoveryAction action) async {
    final previousRecoveryInfo = _recoveryInfo;
    _setStateSafe(() {
      _accountRecoverySubmitting = true;
      _checkingSignUp = true;
      _recoveryInfo = null;
    });

    try {
      await AuthService.ensureCurrentUserProfileDocument(
        recoveryAction: action,
      );
      final completed = await AuthService.isSignUpCompleted();
      _setStateSafe(() {
        _signUpCompleted = completed;
        _accountRecoverySubmitting = false;
        _checkingSignUp = false;
        _preloadingMainData = false;
        _mainDataPreloaded = false;
      });
    } catch (error) {
      debugPrint('[AuthGate] recovery choice failed: $error');
      _setStateSafe(() {
        _accountRecoverySubmitting = false;
        _checkingSignUp = false;
        _recoveryInfo = error is AccountRecoveryAvailableException
            ? error
            : previousRecoveryInfo;
      });
    }
  }

  void _setStateSafe(VoidCallback update) {
    if (!mounted) return;

    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      if (mounted) setState(update);
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(update);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AccountModerationBlock?>(
      valueListenable: ModerationGuardService.blockedState,
      builder: (context, block, _) {
        if (block != null) {
          return AccountBannedScreen(block: block);
        }

        return ValueListenableBuilder<bool?>(
          valueListenable: AuthService.guestModeListenable,
          builder: (context, guestModeEnabled, _) {
            return StreamBuilder<User?>(
              stream: AuthService.authStateChanges,
              builder: (context, snapshot) {
                Widget next;
                String viewKey;
                bool isSplashState = false;

                if (snapshot.connectionState == ConnectionState.waiting) {
                  final cachedUser = FirebaseAuth.instance.currentUser;
                  if (cachedUser != null) {
                    _syncUser(cachedUser);
                    debugPrint(
                      '[AuthGate] ${_ts()} auth_waiting: cached user present, rendering MainHost',
                    );
                    next = const MainHost(animateHomeOnMount: true);
                    viewKey = 'main_waiting_auth';
                  } else {
                    next = const _AtenoSplash(
                      subtitle: "Checking your session",
                    );
                    viewKey = "splash";
                    isSplashState = true;
                  }
                } else if (snapshot.data == null) {
                  _syncUser(null);
                  if (guestModeEnabled == null) {
                    next = const _AtenoSplash(subtitle: "Preparing your app");
                    viewKey = "guest_restore";
                    isSplashState = true;
                  } else if (guestModeEnabled) {
                    // Always the same widget type/key at this slot — MainHost
                    // itself gates the one-shot reveal animation internally
                    // (see _homeRevealConsumed), so branching the widget
                    // *type* here on previousStableViewKey is unnecessary and
                    // actively harmful: Flutter treats a type change at a
                    // stable KeyedSubtree slot as "different widget," tearing
                    // down and recreating the entire MainHost/HomeScreen
                    // subtree (losing all cached state) instead of just
                    // updating props in place.
                    next = const MainHost(animateHomeOnMount: true);
                    viewKey = "guest_main";
                  } else {
                    next = const AuthIntroScreen();
                    viewKey = "auth_intro";
                  }
                } else {
                  final user = snapshot.data!;
                  final isAnonymousGuest =
                      guestModeEnabled == true && user.isAnonymous;

                  if (isAnonymousGuest) {
                    _syncUser(user);
                    viewKey = "guest_main";
                    next = const MainHost(animateHomeOnMount: true);

                    return AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      switchInCurve: AppMotion.emphasize,
                      switchOutCurve: AppMotion.exit,
                      transitionBuilder: AppTransitions.fadeSwitcher(
                        beginScale: 1.0,
                      ),
                      child: KeyedSubtree(key: ValueKey(viewKey), child: next),
                    );
                  }

                  _syncUser(user);

                  if (_accountRecoverySubmitting) {
                    next = const _AtenoSplash(
                      subtitle: "Preparing your account",
                    );
                    viewKey = "account_recovery_submitting";
                    isSplashState = true;
                  } else {
                    final recoveryInfo = _recoveryInfo;
                    if (recoveryInfo != null) {
                      next = _AccountRecoveryChoiceScreen(
                        info: recoveryInfo,
                        onRecover: () => _handleRecoveryChoice(
                          AccountRecoveryAction.recover,
                        ),
                        onStartFresh: () =>
                            _handleRecoveryChoice(AccountRecoveryAction.fresh),
                      );
                      viewKey = "account_recovery_choice";

                      return AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        switchInCurve: AppMotion.emphasize,
                        switchOutCurve: AppMotion.exit,
                        transitionBuilder: AppTransitions.fadeSwitcher(
                          beginScale: 1.0,
                        ),
                        child: KeyedSubtree(
                          key: ValueKey(viewKey),
                          child: next,
                        ),
                      );
                    }

                    // ── Launch all checks in parallel ───────────────────────
                    if (!_preloadingMainData && !_mainDataPreloaded) {
                      _preloadMainData(user);
                    }
                    if (!_userVerified && !_verifyingUser) {
                      _verifyingUser = true;
                      unawaited(_verifyUserStillExists(user));
                    }
                    if (_signUpCompleted == null && !_checkingSignUp) {
                      _checkingSignUp = true;
                      unawaited(_checkSignUpStatus());
                    }

                    // ── Determine what to show ──────────────────────────────
                    if (_signUpCompleted == false) {
                      next = PostSignupOnboardingFlowScreen(
                        onComplete: _onOnboardingComplete,
                      );
                      viewKey = "post_onboarding";
                    } else {
                      // Signed-in users should enter the app immediately; all
                      // verification/preload tasks continue in background and
                      // can still correct state (sign out, moderation block,
                      // onboarding redirect) once their results arrive.
                      next = const MainHost(animateHomeOnMount: true);
                      viewKey = "main";
                    }
                  }
                }

                final stableViewKey = isSplashState ? "splash" : viewKey;

                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  switchInCurve: AppMotion.emphasize,
                  switchOutCurve: AppMotion.exit,
                  transitionBuilder: AppTransitions.fadeSwitcher(
                    beginScale: 1.0,
                  ),
                  child: KeyedSubtree(
                    key: ValueKey(stableViewKey),
                    child: next,
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

class _AccountRecoveryChoiceScreen extends StatefulWidget {
  final AccountRecoveryAvailableException info;
  final Future<void> Function() onRecover;
  final Future<void> Function() onStartFresh;

  const _AccountRecoveryChoiceScreen({
    required this.info,
    required this.onRecover,
    required this.onStartFresh,
  });

  @override
  State<_AccountRecoveryChoiceScreen> createState() =>
      _AccountRecoveryChoiceScreenState();
}

class _AccountRecoveryChoiceScreenState
    extends State<_AccountRecoveryChoiceScreen> {
  _AccountRecoveryAction? _loading;

  Future<void> _run(
    _AccountRecoveryAction action,
    Future<void> Function() task,
  ) async {
    if (_loading != null) return;
    setState(() => _loading = action);
    try {
      await task();
    } finally {
      if (mounted) setState(() => _loading = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final recoverableUntil = widget.info.recoverableUntil;
    final dateLabel = recoverableUntil == null
        ? '${widget.info.recoveryWindowDays} days'
        : _formatRecoveryDate(recoverableUntil);

    return StatusBar(
      brightness: theme.isDark ? Brightness.dark : Brightness.light,
      child: ColoredBox(
        color: theme.background,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Recover account?',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.screenTitle.copyWith(
                      color: theme.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'This account is scheduled for deletion. You can restore your saved designs and profile, or start fresh with an empty account. Recovery is available until $dateLabel.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body.copyWith(
                      color: theme.textSecondary,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 28),
                  _RecoveryActionButton(
                    label: 'Recover account',
                    isPrimary: true,
                    isLoading: _loading == _AccountRecoveryAction.recover,
                    isDisabled: _loading != null,
                    onTap: () =>
                        _run(_AccountRecoveryAction.recover, widget.onRecover),
                  ),
                  const SizedBox(height: 12),
                  _RecoveryActionButton(
                    label: 'Start fresh',
                    isPrimary: false,
                    isLoading: _loading == _AccountRecoveryAction.fresh,
                    isDisabled: _loading != null,
                    onTap: () =>
                        _run(_AccountRecoveryAction.fresh, widget.onStartFresh),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _formatRecoveryDate(DateTime value) {
    final local = value.toLocal();
    final year = local.year.toString().padLeft(4, '0');
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}

enum _AccountRecoveryAction { recover, fresh }

class _RecoveryActionButton extends StatelessWidget {
  final String label;
  final bool isPrimary;
  final bool isLoading;
  final bool isDisabled;
  final VoidCallback onTap;

  const _RecoveryActionButton({
    required this.label,
    required this.isPrimary,
    required this.isLoading,
    required this.isDisabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final enabled = !isDisabled;
    final background = isPrimary ? theme.textPrimary : theme.card;
    final foreground = isPrimary ? theme.background : theme.textPrimary;

    return GestureDetector(
      onTap: enabled ? onTap : null,
      behavior: HitTestBehavior.opaque,
      child: AnimatedOpacity(
        duration: AppMotion.fast,
        opacity: enabled || isLoading ? 1 : 0.55,
        child: Container(
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: theme.border),
          ),
          child: Text(
            isLoading ? 'Please wait...' : label,
            style: AppTextStyles.body.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _AtenoSplash extends StatelessWidget {
  final String? subtitle;

  const _AtenoSplash({this.subtitle});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return StatusBar(
      brightness: theme.isDark ? Brightness.dark : Brightness.light,
      child: ColoredBox(
        color: theme.background,
        child: AtenoLoadingScene(title: "Ateno", subtitle: subtitle),
      ),
    );
  }
}
