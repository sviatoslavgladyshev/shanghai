import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/auth/cognito_auth_service.dart';
import '../../core/config/legal_config.dart';
import '../../core/theme/theme.dart';
import '../../data/discovery/discovery_repository.dart';
import '../../data/platform/platform_api.dart';
import '../../l10n/app_strings.dart';
import '../../services/push_notification_service.dart';
import '../../services/theme_mode_service.dart';
import '../../ui/screens/auth/auth_required_prompt.dart';
import '../../ui/screens/profile/settings_screen.dart';
import '../../ui/screens/shared/main_tab_controller.dart';
import '../../ui/screens/shared/privacy_policy_screen.dart';
import '../../ui/screens/shared/terms_of_service_screen.dart';
import '../../ui/widgets/buttons/toggle.dart';
import '../../ui/widgets/loaders/custom_loader.dart';
import '../../ui/widgets/misc/slide_route.dart';
import '../../ui/widgets/modals/confirm_dialog.dart';
import '../../ui/widgets/profile/avatar_edit_flow.dart';
import '../../ui/widgets/profile/editable_avatar.dart';
import 'app_language.dart';
import 'discovery_chrome.dart';
import 'discovery_interests.dart';
import 'discovery_preferences.dart';
import 'discovery_screens.dart' show BusinessCard;
import 'profile_avatar_service.dart';

part 'profile_reviews.dart';

/// Compact app version shown on the About screen (matches pubspec).
const String _kProfileAppVersion = '1.0.2';
const String _kProfileAppBuild = '93';

/// Whether a real recently-viewed history store exists.
/// Kept false until a dedicated history source is wired.
const bool _kHasRecentlyViewedHistory = false;

class DiscoveryProfileScreen extends StatefulWidget {
  const DiscoveryProfileScreen({super.key});

  @override
  State<DiscoveryProfileScreen> createState() => _DiscoveryProfileScreenState();
}

class _DiscoveryProfileScreenState extends State<DiscoveryProfileScreen>
    with AutomaticKeepAliveClientMixin {
  String? _displayName;
  String? _email;
  String? _picture;
  bool _loadingProfile = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    unawaited(PushNotificationService.instance.loadPermissionStatus());
    CognitoAuthService.instance.authState.addListener(_onAuthChanged);
    CognitoAuthService.instance.guestModeListenable.addListener(_onAuthChanged);
    CognitoAuthService.instance.cachedUserProfile.addListener(_onCachedProfile);
    _seedFromCache();
    _loadProfile();
  }

  @override
  void dispose() {
    CognitoAuthService.instance.authState.removeListener(_onAuthChanged);
    CognitoAuthService.instance.guestModeListenable.removeListener(
      _onAuthChanged,
    );
    CognitoAuthService.instance.cachedUserProfile.removeListener(
      _onCachedProfile,
    );
    super.dispose();
  }

  void _onAuthChanged() => _loadProfile();

  void _onCachedProfile() => _seedFromCache();

  void _seedFromCache() {
    final auth = CognitoAuthService.instance;
    if (auth.isGuestSession ||
        auth.authState.value != StartupAuthState.authenticated) {
      return;
    }
    final cached = auth.cachedUserProfile.value;
    if (cached == null) return;
    if (!mounted) {
      _email = cached.email;
      _displayName = cached.displayName;
      _picture = cached.picture;
      return;
    }
    setState(() {
      _email = cached.email;
      _displayName = cached.displayName;
      _picture = cached.picture;
    });
  }

  Future<void> _loadProfile() async {
    final auth = CognitoAuthService.instance;
    if (auth.isGuestSession ||
        auth.authState.value != StartupAuthState.authenticated) {
      if (!mounted) return;
      setState(() {
        _displayName = null;
        _email = null;
        _picture = null;
        _loadingProfile = false;
      });
      return;
    }

    await auth.hydrateCachedUserProfile();
    _seedFromCache();

    if (_loadingProfile) return;
    _loadingProfile = true;
    try {
      final profile = await auth.verifyCurrentUser();
      if (!mounted) return;
      final email = profile['email']?.toString();
      final name = profile['name']?.toString();
      var picture = profile['picture']?.toString();
      try {
        final me = await PlatformApi().get('/me');
        final user = me is Map ? me['user'] : null;
        if (user is Map) {
          final avatar =
              user['avatarUrl']?.toString() ?? user['picture']?.toString();
          if (avatar != null && avatar.isNotEmpty) {
            picture = avatar;
            await auth.updateCachedPicture(avatar);
          }
        }
      } catch (_) {
        // Avatar sync is best-effort; Cognito profile remains the fallback.
      }
      setState(() {
        _email = (email != null && email.isNotEmpty) ? email : null;
        _displayName = (name != null && name.isNotEmpty)
            ? name
            : (_email ?? 'Путешественник');
        _picture = (picture != null && picture.isNotEmpty) ? picture : null;
        _loadingProfile = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _displayName ??= 'Путешественник';
        _loadingProfile = false;
      });
    }
  }

  Future<void> _changePhoto() async {
    final auth = CognitoAuthService.instance;
    if (auth.isGuestSession) {
      await _openSignIn();
      return;
    }
    final hasAvatar = _picture != null && _picture!.trim().isNotEmpty;
    await startAvatarEditFlow(context, hasExistingAvatar: hasAvatar);
  }

  Future<void> _openAccountSettings() async {
    final auth = CognitoAuthService.instance;
    if (auth.isGuestSession) {
      await showAuthRequiredPrompt(
        context,
        title: 'Войдите, чтобы управлять аккаунтом',
        message:
            'Создайте аккаунт или войдите, чтобы выходить из профиля, удалять аккаунт и синхронизировать данные.',
      );
      return;
    }

    if (!mounted) return;
    await Navigator.push(
      context,
      discoveryGlassPageRoute(const SettingsScreen()),
    );
  }

  Future<void> _openSignIn() {
    return showAuthRequiredPrompt(
      context,
      title: 'Войдите в Ateno',
      message:
          'Создайте аккаунт или войдите, чтобы сохранять данные между устройствами.',
    );
  }

  void _openTripsTab() {
    MainTabController.selectTab(MainTabController.trips);
  }

  void _openAppearanceSheet() {
    Navigator.of(
      context,
    ).push(FadeOverlayRoute<void>(builder: (_) => const _AppearanceSheet()));
  }

  String _appearanceLabel(AppStrings strings, AppThemeMode mode) {
    switch (mode) {
      case AppThemeMode.light:
        return strings.profileAppearanceLight;
      case AppThemeMode.dark:
        return strings.profileAppearanceDark;
      case AppThemeMode.system:
        return strings.profileAppearanceSystem;
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final preferences = DiscoveryPreferences.instance;
    unawaited(preferences.load());
    final theme = context.appTheme;
    final isGuest = CognitoAuthService.instance.isGuestSession;

    return AnimatedBuilder(
      animation: DiscoveryPreferences.instance,
      builder: (context, child) {
        final prefs = DiscoveryPreferences.instance;
        final strings = AppStrings.forCode(prefs.language.code);
        final resolvedName = prefs.displayName?.trim().isNotEmpty == true
            ? prefs.displayName
            : _displayName;
        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
            children: [
              Text(strings.profile, style: theme.text.screenTitle),
              const SizedBox(height: 16),
              ValueListenableBuilder<AvatarSessionState>(
                valueListenable: ProfileAvatarService.instance.session,
                builder: (context, avatarSession, _) {
                  return _ProfileIdentityCard(
                    isGuest: isGuest,
                    displayName: resolvedName,
                    email: _email,
                    picture: _picture,
                    previewBytes: avatarSession.previewBytes,
                    uploadingPhoto: avatarSession.uploading,
                    onTap: isGuest ? _openSignIn : _openAccountSettings,
                    onSignIn: _openSignIn,
                    onChangePhoto: isGuest ? null : _changePhoto,
                  );
                },
              ),
              if (prefs.onboardingCompleted) ...[
                const SizedBox(height: 12),
                _ProfileTripCard(
                  city: discoveryCityLabel(prefs.city),
                  interests: prefs.interestedCategoryLabels,
                ),
              ],
              const SizedBox(height: 24),
              _ProfileSectionLabel(strings.profileMyActivity),
              const SizedBox(height: 10),
              ValueListenableBuilder<Set<String>>(
                valueListenable: DiscoveryRepositories.current.savedIds,
                builder: (context, saved, _) {
                  final count = saved.length;
                  return _ProfileGroupedSection(
                    children: [
                      _ProfileGroupedRow(
                        key: const ValueKey('profile-saved-places'),
                        icon: HugeIcons.strokeRoundedFavourite,
                        title: strings.profileSavedPlaces,
                        value: count > 0 ? '$count' : null,
                        semanticsLabel: strings.profileSavedCountSemantics(
                          count,
                        ),
                        onTap: () => Navigator.push(
                          context,
                          discoveryGlassPageRoute(const _SavedPlacesScreen()),
                        ),
                      ),
                      _ProfileGroupedRow(
                        key: const ValueKey('profile-my-reviews'),
                        icon: HugeIcons.strokeRoundedComment01,
                        title: strings.profileMyReviews,
                        subtitle: strings.profileMyReviewsSubtitle,
                        onTap: () => Navigator.push(
                          context,
                          discoveryGlassPageRoute(
                            const _ProfileDetailScreen(
                              kind: _ProfileDetailKind.myReviews,
                            ),
                          ),
                        ),
                      ),
                      if (_kHasRecentlyViewedHistory)
                        _ProfileGroupedRow(
                          key: const ValueKey('profile-recently-viewed'),
                          icon: HugeIcons.strokeRoundedClock01,
                          title: 'Недавно просмотренные',
                          subtitle: 'Вернуться к местам',
                          onTap: () {},
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              _ProfileSectionLabel(strings.profileTripsAndServices),
              const SizedBox(height: 10),
              _ProfileGroupedSection(
                children: [
                  _ProfileGroupedRow(
                    key: const ValueKey('profile-my-trips'),
                    icon: HugeIcons.strokeRoundedLuggage01,
                    title: strings.profileMyTrips,
                    subtitle: strings.profileMyTripsSubtitle,
                    semanticsLabel: strings.profileOpenTripsSemantics,
                    onTap: _openTripsTab,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _ProfileSectionLabel(strings.profileAppSection),
              const SizedBox(height: 10),
              ValueListenableBuilder<AppThemeMode>(
                valueListenable: ThemeModeService.modeListenable,
                builder: (context, mode, _) {
                  final appearance = _appearanceLabel(strings, mode);
                  return _ProfileGroupedSection(
                    children: [
                      _ProfileGroupedRow(
                        key: const ValueKey('profile-city'),
                        icon: HugeIcons.strokeRoundedCity01,
                        title: strings.profileCurrentCity,
                        value: discoveryCityLabel(prefs.city),
                        semanticsLabel: strings.profileCitySemantics(
                          discoveryCityLabel(prefs.city),
                        ),
                        onTap: () => Navigator.push(
                          context,
                          discoveryGlassPageRoute(
                            const _ProfileDetailScreen(
                              kind: _ProfileDetailKind.city,
                            ),
                          ),
                        ),
                      ),
                      _ProfileGroupedRow(
                        key: const ValueKey('profile-language'),
                        icon: HugeIcons.strokeRoundedTranslate,
                        title: strings.profileAppLanguage,
                        value: prefs.languageLabel,
                        semanticsLabel: strings.profileLanguageSemantics(
                          prefs.languageLabel,
                        ),
                        onTap: () => Navigator.push(
                          context,
                          discoveryGlassPageRoute(
                            const _ProfileDetailScreen(
                              kind: _ProfileDetailKind.language,
                            ),
                          ),
                        ),
                      ),
                      _ProfileGroupedRow(
                        key: const ValueKey('profile-appearance'),
                        icon: HugeIcons.strokeRoundedPaintBoard,
                        title: strings.profileAppearance,
                        value: appearance,
                        semanticsLabel: strings.profileAppearanceSemantics(
                          appearance,
                        ),
                        onTap: _openAppearanceSheet,
                      ),
                      _ProfileGroupedRow(
                        key: const ValueKey('profile-notifications'),
                        icon: HugeIcons.strokeRoundedNotification03,
                        title: strings.profileNotifications,
                        subtitle: strings.profileNotificationsSubtitle,
                        value: () {
                          final status = PushNotificationService
                              .instance
                              .permissionStatus
                              .value;
                          return switch (status) {
                            PushPermissionStatus.granted =>
                              strings.profilePushStatusGranted,
                            PushPermissionStatus.denied =>
                              strings.profilePushStatusDenied,
                            PushPermissionStatus.unknown =>
                              strings.profilePushStatusUnknown,
                          };
                        }(),
                        onTap: () => Navigator.push(
                          context,
                          discoveryGlassPageRoute(
                            const _ProfileDetailScreen(
                              kind: _ProfileDetailKind.notifications,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              _ProfileSectionLabel(strings.profileHelpAndInfo),
              const SizedBox(height: 10),
              _ProfileGroupedSection(
                children: [
                  _ProfileGroupedRow(
                    key: const ValueKey('profile-privacy'),
                    icon: HugeIcons.strokeRoundedSecurityLock,
                    title: strings.profilePrivacy,
                    subtitle: strings.profilePrivacySubtitle,
                    onTap: () => Navigator.push(
                      context,
                      discoveryGlassPageRoute(
                        const _ProfileDetailScreen(
                          kind: _ProfileDetailKind.privacy,
                        ),
                      ),
                    ),
                  ),
                  _ProfileGroupedRow(
                    key: const ValueKey('profile-help'),
                    icon: HugeIcons.strokeRoundedHelpCircle,
                    title: strings.profileHelp,
                    onTap: () => Navigator.push(
                      context,
                      discoveryGlassPageRoute(
                        const _ProfileDetailScreen(
                          kind: _ProfileDetailKind.help,
                        ),
                      ),
                    ),
                  ),
                  _ProfileGroupedRow(
                    key: const ValueKey('profile-about'),
                    icon: HugeIcons.strokeRoundedInformationCircle,
                    title: strings.profileAbout,
                    onTap: () => Navigator.push(
                      context,
                      discoveryGlassPageRoute(
                        const _ProfileDetailScreen(
                          kind: _ProfileDetailKind.about,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ProfileIdentityCard extends StatelessWidget {
  final bool isGuest;
  final String? displayName;
  final String? email;
  final String? picture;
  final Uint8List? previewBytes;
  final bool uploadingPhoto;
  final VoidCallback onTap;
  final VoidCallback onSignIn;
  final VoidCallback? onChangePhoto;

  const _ProfileIdentityCard({
    required this.isGuest,
    required this.displayName,
    required this.email,
    required this.onTap,
    required this.onSignIn,
    this.picture,
    this.previewBytes,
    this.uploadingPhoto = false,
    this.onChangePhoto,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final prefsName = DiscoveryPreferences.instance.displayName?.trim();
    final name = isGuest
        ? ((prefsName != null && prefsName.isNotEmpty)
              ? prefsName
              : strings.profileGuestName)
        : (displayName ?? strings.profileTravelerFallback);
    final subtitle = isGuest
        ? strings.profileGuestSubtitle
        : (email ?? strings.profileTravelerFallback);
    final initials = CognitoUserProfile(name: name, email: email).initials;
    final semantics = isGuest
        ? strings.profileIdentityGuestSemantics
        : strings.profileIdentitySignedInSemantics(name, subtitle);

    return Semantics(
      button: true,
      label: semantics,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: DiscoveryGlassSurface(
          key: const ValueKey('profile-identity-card'),
          radius: 28,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  EditableAvatar(
                    size: 64,
                    remoteUrl: isGuest ? null : picture,
                    previewBytes: isGuest ? null : previewBytes,
                    initials: isGuest ? null : initials,
                    showEditBadge: !isGuest,
                    uploading: uploadingPhoto,
                    semanticsLabel: strings.profileChangePhotoSemantics,
                    onEdit: isGuest || onChangePhoto == null || uploadingPhoto
                        ? null
                        : onChangePhoto,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: theme.text.title),
                        const SizedBox(height: 3),
                        Text(subtitle, style: theme.text.caption),
                      ],
                    ),
                  ),
                  if (!isGuest)
                    HugeIcon(
                      icon: HugeIcons.strokeRoundedArrowRight01,
                      color: theme.textSecondary,
                      size: 20,
                    ),
                ],
              ),
              if (isGuest) ...[
                const SizedBox(height: 14),
                Semantics(
                  button: true,
                  label: strings.profileSignInSemantics,
                  child: DiscoveryGlassButton(
                    key: const ValueKey('profile-sign-in'),
                    label: strings.profileSignIn,
                    icon: HugeIcons.strokeRoundedArrowRight01,
                    onTap: onSignIn,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileTripCard extends StatelessWidget {
  final String city;
  final List<String> interests;

  const _ProfileTripCard({required this.city, required this.interests});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final interestText = interests.isEmpty
        ? strings.profileInterestsEmpty
        : interests.join(' · ');

    return Semantics(
      label:
          '${strings.profileAboutYou}. ${strings.profileDestinationCity}: $city. ${strings.profileInterests}: $interestText',
      child: DiscoveryGlassSurface(
        key: const ValueKey('profile-trip-card'),
        radius: 28,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings.profileAboutYou,
              style: theme.text.caption.copyWith(
                color: theme.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                HugeIcon(
                  icon: HugeIcons.strokeRoundedCity01,
                  size: 18,
                  color: theme.textSecondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.profileDestinationCity,
                        style: theme.text.caption.copyWith(
                          color: theme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        city,
                        style: theme.text.label.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HugeIcon(
                  icon: HugeIcons.strokeRoundedFavourite,
                  size: 18,
                  color: theme.textSecondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.profileInterests,
                        style: theme.text.caption.copyWith(
                          color: theme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (interests.isEmpty)
                        Text(
                          strings.profileInterestsEmpty,
                          style: theme.text.label,
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final label in interests)
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: theme.isDark
                                      ? const Color(0x18FFFFFF)
                                      : theme.glassCard.withValues(alpha: 0.7),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: theme.glassBorder,
                                    width: 0.8,
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  child: Text(
                                    label,
                                    style: theme.text.caption.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileSectionLabel extends StatelessWidget {
  final String text;
  const _ProfileSectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.only(left: 4),
        child: Text(text, style: context.appTheme.text.title),
      ),
    );
  }
}

class _ProfileGroupedSection extends StatelessWidget {
  final List<Widget> children;
  const _ProfileGroupedSection({required this.children});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    if (children.isEmpty) return const SizedBox.shrink();

    return DiscoveryGlassSurface(
      radius: 26,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: ColoredBox(
                  color: theme.glassBorder.withValues(alpha: 0.55),
                  child: const SizedBox(height: 0.5, width: double.infinity),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _ProfileGroupedRow extends StatelessWidget {
  final List<List<dynamic>> icon;
  final String title;
  final String? subtitle;
  final String? value;
  final String? semanticsLabel;
  final VoidCallback onTap;

  const _ProfileGroupedRow({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.value,
    this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Semantics(
      button: true,
      label: semanticsLabel ?? [title, ?subtitle, ?value].join('. '),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              14,
              subtitle == null ? 14 : 12,
              12,
              subtitle == null ? 14 : 12,
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 34,
                  height: 34,
                  child: Center(
                    child: HugeIcon(icon: icon, color: theme.accent, size: 22),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(title, style: theme.text.label),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(subtitle!, style: theme.text.caption),
                      ],
                    ],
                  ),
                ),
                if (value != null) ...[
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 140),
                    child: Text(
                      value!,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.text.caption,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                HugeIcon(
                  icon: HugeIcons.strokeRoundedArrowRight01,
                  color: theme.textSecondary,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _ProfileDetailKind {
  city,
  language,
  myReviews,
  notifications,
  privacy,
  help,
  about,
}

class _ProfileDetailScreen extends StatelessWidget {
  final _ProfileDetailKind kind;
  const _ProfileDetailScreen({required this.kind});

  String _title(AppStrings strings) {
    switch (kind) {
      case _ProfileDetailKind.city:
        return strings.profileCurrentCity;
      case _ProfileDetailKind.language:
        return strings.profileAppLanguage;
      case _ProfileDetailKind.myReviews:
        return strings.profileMyReviews;
      case _ProfileDetailKind.notifications:
        return strings.profileNotifications;
      case _ProfileDetailKind.privacy:
        return strings.profilePrivacy;
      case _ProfileDetailKind.help:
        return strings.profileHelp;
      case _ProfileDetailKind.about:
        return strings.profileAbout;
    }
  }

  @override
  Widget build(BuildContext context) {
    unawaited(DiscoveryPreferences.instance.load());
    final theme = context.appTheme;
    return AnimatedBuilder(
      animation: DiscoveryPreferences.instance,
      builder: (context, child) {
        final strings = AppStrings.forCode(
          DiscoveryPreferences.instance.language.code,
        );
        return ColoredBox(
          color: theme.background,
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                DiscoveryGlassHeader(
                  title: _title(strings),
                  onBack: () => Navigator.pop(context),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 40),
                    children: _content(context, strings),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _content(BuildContext context, AppStrings strings) {
    final theme = context.appTheme;
    switch (kind) {
      case _ProfileDetailKind.city:
        final preferences = DiscoveryPreferences.instance;
        return [
          const _ProfileIntro(
            icon: HugeIcons.strokeRoundedCity01,
            title: 'Где вы сейчас?',
            text: 'Каталог и рекомендации будут учитывать выбранный город.',
          ),
          const SizedBox(height: 18),
          ...discoveryLiveCities().map(
            (city) => _ProfileChoiceRow(
              label: discoveryCityLabel(city),
              selected: city == preferences.city,
              onTap: () {
                preferences.setCity(city);
                showDiscoveryMessage(
                  context,
                  '${strings.profileDestinationCity}: ${discoveryCityLabel(city)}',
                );
              },
            ),
          ),
          if (discoveryLiveCities().isEmpty)
            const DiscoveryEmptyCard(
              'Городов пока нет',
              'Города появятся автоматически, когда бизнесы присоединятся к платформе.',
            ),
        ];
      case _ProfileDetailKind.language:
        final preferences = DiscoveryPreferences.instance;
        return [
          _ProfileIntro(
            icon: HugeIcons.strokeRoundedTranslate,
            title: strings.profileAppLanguage,
            text: strings.profileLanguageIntro,
          ),
          const SizedBox(height: 18),
          ...AppLanguage.values.map(
            (language) => _ProfileChoiceRow(
              label: language.displayName,
              selected: language == preferences.language,
              onTap: () {
                preferences.setLanguage(language);
                showDiscoveryMessage(
                  context,
                  '${AppStrings.forCode(language.code).profileLanguageSaved}: ${language.displayName}',
                );
              },
            ),
          ),
        ];
      case _ProfileDetailKind.myReviews:
        return const [
          _ProfileIntro(
            icon: HugeIcons.strokeRoundedComment01,
            title: 'Ваши впечатления',
            text: 'Оценки заведений, которые вы оставили в приложении.',
          ),
          SizedBox(height: 18),
          _MyBusinessReviewsList(),
        ];
      case _ProfileDetailKind.notifications:
        return [
          _ProfileIntro(
            icon: HugeIcons.strokeRoundedNotification01,
            title: strings.profileNotifications,
            text: strings.profilePushEnabledHint,
          ),
          const SizedBox(height: 18),
          const _PushNotificationPreferences(),
        ];
      case _ProfileDetailKind.privacy:
        return [
          _ProfileInfoCard(
            icon: HugeIcons.strokeRoundedPinLocation01,
            title: strings.profilePrivacyLocationTitle,
            text: strings.profilePrivacyLocationBody,
          ),
          const SizedBox(height: 12),
          _ProfileInfoCard(
            icon: HugeIcons.strokeRoundedHardDrive,
            title: strings.profilePrivacyLocalTitle,
            text: strings.profilePrivacyLocalBody,
          ),
          const SizedBox(height: 18),
          DiscoveryGlassButton(
            key: const ValueKey('profile-clear-local-data'),
            label: strings.profileClearLocalData,
            icon: HugeIcons.strokeRoundedDelete02,
            onTap: () async {
              final confirmed = await showConfirmDialog(
                context,
                title: strings.profileClearLocalDataTitle,
                body: strings.profileClearLocalDataBody,
                confirmLabel: strings.profileClearLocalData,
                isDestructive: true,
              );
              if (confirmed != true) return;
              await DiscoveryPreferences.instance.clear();
              DiscoveryRepositories.current.clearSaved();
              if (context.mounted) {
                showDiscoveryMessage(
                  context,
                  strings.profileClearLocalDataDone,
                );
              }
            },
          ),
        ];
      case _ProfileDetailKind.help:
        return [
          _ProfileIntro(
            icon: HugeIcons.strokeRoundedHelpCircle,
            title: strings.profileHelpIntroTitle,
            text: strings.profileHelpIntroBody,
          ),
          const SizedBox(height: 18),
          const _HelpFaqList(),
        ];
      case _ProfileDetailKind.about:
        return [
          DiscoveryGlassSurface(
            radius: discoveryGlassCardRadius,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(strings.profileAboutAppName, style: theme.text.title),
                const SizedBox(height: 6),
                Text(
                  '${strings.profileAboutVersionLabel} $_kProfileAppVersion ($_kProfileAppBuild)',
                  style: theme.text.caption,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          DiscoveryGlassListRow(
            icon: HugeIcons.strokeRoundedShield01,
            label: strings.profilePrivacyPolicy,
            onTap: () => Navigator.push(
              context,
              discoveryGlassPageRoute(const PrivacyPolicyScreen()),
            ),
          ),
          DiscoveryGlassListRow(
            icon: HugeIcons.strokeRoundedLicense,
            label: strings.profileTermsOfUse,
            onTap: () => Navigator.push(
              context,
              discoveryGlassPageRoute(const TermsOfServiceScreen()),
            ),
          ),
          const SizedBox(height: 8),
          Text(LegalConfig.supportEmail, style: theme.text.caption),
        ];
    }
  }
}

class _ProfileIntro extends StatelessWidget {
  final List<List<dynamic>> icon;
  final String title;
  final String text;
  const _ProfileIntro({
    required this.icon,
    required this.title,
    required this.text,
  });

  @override
  Widget build(BuildContext context) => DiscoveryGlassSurface(
    radius: discoveryGlassCardRadius,
    padding: const EdgeInsets.all(20),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HugeIcon(icon: icon, color: context.appTheme.accent, size: 30),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.appTheme.text.title),
              const SizedBox(height: 6),
              Text(text, style: context.appTheme.text.body),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ProfileInfoCard extends StatelessWidget {
  final List<List<dynamic>> icon;
  final String title;
  final String text;
  const _ProfileInfoCard({
    required this.icon,
    required this.title,
    required this.text,
  });

  @override
  Widget build(BuildContext context) => DiscoveryGlassSurface(
    radius: discoveryGlassCardRadius,
    padding: const EdgeInsets.all(18),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HugeIcon(icon: icon, color: context.appTheme.accent, size: 24),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.appTheme.text.title),
              const SizedBox(height: 5),
              Text(text, style: context.appTheme.text.body),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ProfileChoiceRow extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _ProfileChoiceRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: DiscoveryGlassSurface(
        radius: 24,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(child: Text(label, style: context.appTheme.text.label)),
            HugeIcon(
              icon: selected
                  ? HugeIcons.strokeRoundedCheckmarkCircle02
                  : HugeIcons.strokeRoundedCircle,
              color: selected
                  ? context.appTheme.accent
                  : context.appTheme.textMuted,
              size: 22,
            ),
          ],
        ),
      ),
    ),
  );
}

class _PushNotificationPreferences extends StatelessWidget {
  const _PushNotificationPreferences();

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.forCode(
      DiscoveryPreferences.instance.language.code,
    );
    final theme = context.appTheme;
    final push = PushNotificationService.instance;

    return ValueListenableBuilder<PushPermissionStatus>(
      valueListenable: push.permissionStatus,
      builder: (context, status, _) {
        final statusLabel = switch (status) {
          PushPermissionStatus.granted => strings.profilePushStatusGranted,
          PushPermissionStatus.denied => strings.profilePushStatusDenied,
          PushPermissionStatus.unknown => strings.profilePushStatusUnknown,
        };
        final granted = status == PushPermissionStatus.granted;
        final denied = status == PushPermissionStatus.denied;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DiscoveryGlassSurface(
              radius: discoveryGlassCardRadius,
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  HugeIcon(
                    icon: granted
                        ? HugeIcons.strokeRoundedCheckmarkCircle02
                        : denied
                        ? HugeIcons.strokeRoundedCancel01
                        : HugeIcons.strokeRoundedNotification01,
                    color: granted
                        ? theme.accent
                        : denied
                        ? theme.destructive
                        : theme.textSecondary,
                    size: 26,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.profilePushPermissionTitle,
                          style: theme.text.label,
                        ),
                        const SizedBox(height: 4),
                        Text(statusLabel, style: theme.text.title),
                        const SizedBox(height: 4),
                        Text(
                          denied
                              ? strings.profilePushDeniedHint
                              : strings.profilePushPermissionHint,
                          style: theme.text.caption,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (!granted)
              DiscoveryGlassButton(
                key: const ValueKey('profile-enable-push'),
                label: denied
                    ? strings.profileOpenNotificationSettings
                    : strings.profileEnablePush,
                icon: HugeIcons.strokeRoundedNotification01,
                onTap: () async {
                  if (denied) {
                    await push.openSystemSettings();
                    return;
                  }
                  final allowed = await push.requestPermission();
                  if (!context.mounted) return;
                  showDiscoveryMessage(
                    context,
                    allowed
                        ? strings.profilePushPermissionUpdated
                        : strings.profilePushPermissionDenied,
                  );
                },
              ),
            if (status == PushPermissionStatus.unknown) ...[
              const SizedBox(height: 8),
              DiscoveryGlassButton(
                key: const ValueKey('profile-deny-push'),
                label: strings.profileDeclinePush,
                icon: HugeIcons.strokeRoundedCancel01,
                onTap: () async {
                  await push.markPermissionDenied();
                  if (context.mounted) {
                    showDiscoveryMessage(
                      context,
                      strings.profilePushPermissionUpdated,
                    );
                  }
                },
              ),
            ],
          ],
        );
      },
    );
  }
}

class _HelpFaqItem {
  final String question;
  final String answer;
  const _HelpFaqItem(this.question, this.answer);
}

const _kHelpFaq = <_HelpFaqItem>[
  _HelpFaqItem(
    'Карта не определяет геопозицию',
    'Проверьте, что службы геолокации включены на устройстве и приложению разрешён доступ к геопозиции. Затем вернитесь на карту и нажмите кнопку «Моё местоположение». Если GPS недоступен, выберите точку вручную.',
  ),
  _HelpFaqItem(
    'Как пользоваться адресом на китайском',
    'В карточке места есть китайский адрес и перевод. Для такси или доставки покажите китайский адрес водителю или курьеру — он отображается крупно на отдельном экране.',
  ),
  _HelpFaqItem(
    'Как сохранить место в поездку',
    'Откройте карточку заведения и нажмите «Сохранить». Сохранённые места появятся во вкладке «Поездки» в разделе «Планы» и в профиле в «Сохранённых местах».',
  ),
  _HelpFaqItem(
    'Проблема с построением маршрута',
    'Маршрут строится по координатам места. Убедитесь, что у заведения указаны координаты, и что геопозиция устройства доступна. При сбое откройте карту ещё раз или выберите точку отправления вручную.',
  ),
];

class _HelpFaqList extends StatefulWidget {
  const _HelpFaqList();

  @override
  State<_HelpFaqList> createState() => _HelpFaqListState();
}

class _HelpFaqListState extends State<_HelpFaqList> {
  int? _expandedIndex;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Column(
      children: [
        for (var i = 0; i < _kHelpFaq.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() {
                _expandedIndex = _expandedIndex == i ? null : i;
              }),
              child: DiscoveryGlassSurface(
                radius: 24,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _kHelpFaq[i].question,
                            style: theme.text.label,
                          ),
                        ),
                        HugeIcon(
                          icon: _expandedIndex == i
                              ? HugeIcons.strokeRoundedArrowUp01
                              : HugeIcons.strokeRoundedArrowDown01,
                          color: theme.textSecondary,
                          size: 18,
                        ),
                      ],
                    ),
                    if (_expandedIndex == i) ...[
                      const SizedBox(height: 10),
                      Text(_kHelpFaq[i].answer, style: theme.text.body),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _AppearanceSheet extends StatelessWidget {
  const _AppearanceSheet();

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    return GestureDetector(
      onTap: () => Navigator.of(context).pop(),
      child: ColoredBox(
        color: const Color(0x66000000),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: GestureDetector(
            onTap: () {},
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
              child: DiscoveryGlassSurface(
                radius: 28,
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(strings.profileAppearance, style: theme.text.title),
                    const SizedBox(height: 4),
                    Text(
                      'Светлая, тёмная или как в системе',
                      style: theme.text.caption,
                    ),
                    const SizedBox(height: 14),
                    ValueListenableBuilder<AppThemeMode>(
                      valueListenable: ThemeModeService.modeListenable,
                      builder: (context, mode, _) => ThemeModeToggle(
                        value: mode,
                        onChanged: ThemeModeService.setMode,
                        showIcons: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SavedPlacesScreen extends StatelessWidget {
  const _SavedPlacesScreen();

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final repository = DiscoveryRepositories.current;

    return ColoredBox(
      color: theme.background,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            DiscoveryGlassHeader(
              title: strings.profileSavedPlaces,
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: ValueListenableBuilder<Set<String>>(
                valueListenable: repository.savedIds,
                builder: (context, savedIds, _) {
                  final savedBusinesses = repository
                      .businesses()
                      .where((business) => savedIds.contains(business.id))
                      .toList();
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 40),
                    children: [
                      if (savedBusinesses.isEmpty)
                        const DiscoveryEmptyCard(
                          'Пока ничего нет',
                          'Сохраняйте места из каталога — они появятся здесь.',
                        )
                      else
                        ...savedBusinesses.map(
                          (business) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: BusinessCard(business: business),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
