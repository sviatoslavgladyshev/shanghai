import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../core/theme/theme.dart';
import '../../features/discovery/discovery_onboarding_screen.dart';
import '../../features/platform/liquid_platform_ui.dart';
import '../../ui/screens/auth/auth_intro_screen.dart';
import '../../ui/screens/shared/main_host.dart';
import '../../ui/widgets/loaders/custom_loader.dart';
import '../../ui/widgets/misc/auth_animated_background.dart';
import 'cognito_auth_service.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.authenticatedHome});

  final Widget authenticatedHome;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StartupAuthState? _previousState;

  @override
  void initState() {
    super.initState();
    // Warm the 4.6MB auth Lottie while the session check runs so the intro
    // screen does not sit on a solid fallback waiting for first decode.
    unawaited(AtenoAuthAnimatedBackground.precache(dark: true));
    CognitoAuthService.instance.checkStoredSession();
  }

  bool _isSessionHandoff(StartupAuthState from, StartupAuthState to) {
    final authToHome =
        from == StartupAuthState.unauthenticated &&
        to == StartupAuthState.authenticated;
    final homeToAuth =
        from == StartupAuthState.authenticated &&
        to == StartupAuthState.unauthenticated;
    return authToHome || homeToAuth;
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return ValueListenableBuilder<StartupAuthState>(
      valueListenable: CognitoAuthService.instance.authState,
      builder: (context, state, _) {
        final previous = _previousState;
        final handoff = previous != null && _isSessionHandoff(previous, state);

        if (previous == StartupAuthState.authenticated &&
            state == StartupAuthState.unauthenticated) {
          MainHost.resetPersistedNavigation();
        }

        _previousState = state;

        final Widget child;
        final String viewKey;

        switch (state) {
          case StartupAuthState.checking:
            child = const _AuthLoadingScreen();
            viewKey = 'checking';
          case StartupAuthState.authenticated:
            child = DiscoveryOnboardingGate(child: widget.authenticatedHome);
            viewKey = 'authenticated';
          case StartupAuthState.unauthenticated:
            child = const AuthIntroScreen();
            viewKey = 'auth_intro';
          case StartupAuthState.error:
            child = const _AuthErrorScreen();
            viewKey = 'error';
        }

        return AnimatedSwitcher(
          duration: handoff ? AppMotion.hero : AppMotion.medium,
          reverseDuration: handoff ? AppMotion.slow : AppMotion.fast,
          switchInCurve: AppMotion.settle,
          switchOutCurve: AppMotion.exit,
          transitionBuilder: handoff
              ? AppTransitions.authSessionHandoff()
              : AppTransitions.fadeSwitcher(beginScale: 1.0),
          layoutBuilder: (currentChild, previousChildren) {
            return Stack(
              fit: StackFit.expand,
              children: <Widget>[
                // Solid underlay so dark auth and light home never muddy-blend.
                ColoredBox(color: theme.background),
                ...previousChildren,
                ?currentChild,
              ],
            );
          },
          child: KeyedSubtree(key: ValueKey<String>(viewKey), child: child),
        );
      },
    );
  }
}

class _AuthLoadingScreen extends StatelessWidget {
  const _AuthLoadingScreen();

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return ColoredBox(
      color: theme.background,
      child: Center(
        child: CustomLoader(
          size: 36,
          color: theme.textPrimary.withValues(alpha: 0.72),
        ),
      ),
    );
  }
}

class _AuthErrorScreen extends StatelessWidget {
  const _AuthErrorScreen();

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final text = context.appText;
    return Stack(
      children: [
        const AtenoAuthAnimatedBackground(forceDark: true, repeat: false),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: LiquidGlassCard(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Сеанс не удалось восстановить',
                      textAlign: TextAlign.center,
                      style: text.title.copyWith(color: theme.textPrimary),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Пожалуйста, попробуйте снова войти в приложение.',
                      textAlign: TextAlign.center,
                      style: text.caption.copyWith(color: theme.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    LiquidGlassButton(
                      label: 'Попробовать еще раз',
                      onTap: () =>
                          CognitoAuthService.instance.checkStoredSession(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
