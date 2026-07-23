import 'package:flutter/widgets.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../core/theme/theme.dart';
import '../../../services/auth_service.dart';
import '../../../services/design_service.dart';
import '../../../services/usage_service.dart';
import '../../widgets/cards/section_card.dart';
import '../../widgets/cards/usage_limit_card.dart';
import '../../widgets/misc/action_row.dart';
import '../../widgets/misc/page_content.dart';
import '../../widgets/misc/slide_route.dart';
import '../shared/header_provider.dart';
import '../auth/auth_required_prompt.dart';
import '../paywall/paywall_screen.dart';
import 'edit_profile_screen.dart';
import 'settings_screen.dart';
import '../shared/privacy_policy_screen.dart';
import '../shared/terms_of_service_screen.dart';
import '../shared/usage_limit_detail_screen.dart';

part 'profile_screen_widgets.dart';

class ProfileScreen extends StatefulWidget implements HeaderProvider {
  final Widget? screenHeader;

  const ProfileScreen({super.key, this.screenHeader});

  @override
  Widget? get header => screenHeader;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with AutomaticKeepAliveClientMixin<ProfileScreen> {
  User? get _user => AuthService.currentUser;
  bool get _isGuest => AuthService.isGuestSession;

  bool _isLoadingUsage = true;
  int _currentUsage = 0;
  UsageStats? _usageStats;
  bool get _isSubscribed => _usageStats?.isSubscribed == true;
  bool get _shouldShowUpgradeCta => !_isGuest && !_isSubscribed;
  int get _currentUsageLimit => _displayUsageTotal;

  int get _displayUsageTotal {
    final stats = _usageStats;
    if (stats == null) return UsageStats.freeDesignLimit;
    if (stats.isSubscribed) return stats.activeGenerationLimit;
    final limit = stats.freeAttemptsLimit;
    return limit > 0 ? limit : UsageStats.freeDesignLimit;
  }

  int get _displayUsageUsed {
    final stats = _usageStats;
    if (stats == null) return _currentUsage;
    if (stats.isSubscribed) return stats.activeGenerationsUsed;
    final limit = _displayUsageTotal;
    final remaining = stats.freeAttemptsRemaining.clamp(0, limit).toInt();
    final inferredUsed = limit - remaining;
    final used = stats.freeAttemptsUsed > 0
        ? stats.freeAttemptsUsed
        : inferredUsed;
    return used.clamp(0, limit).toInt();
  }

  int get _displayFreeRemaining {
    final stats = _usageStats;
    if (stats == null) return UsageStats.freeDesignLimit;
    return stats.freeAttemptsRemaining.clamp(0, _displayUsageTotal).toInt();
  }

  String get _usageCardTitle {
    if (_usageStats?.isAdmin == true) return 'Ateno Admin';
    return _isSubscribed ? 'Ateno Pro' : 'Free Designs';
  }

  String get _usageCardSubtitle {
    final stats = _usageStats;
    if (_isLoadingUsage && stats == null) return 'Loading access...';
    if (stats == null) return 'Syncing access...';
    if (stats.isAdmin) return 'Unlimited scans enabled for this admin account.';
    if (stats.isSubscribed) {
      return '${stats.activeGenerationsRemaining} of ${stats.activeGenerationLimit} Pro generations remaining';
    }
    return '$_displayFreeRemaining of $_displayUsageTotal free refine designs remaining';
  }

  PaywallReason get _upgradePaywallReason => PaywallReason.proFeature;

  @override
  bool get wantKeepAlive => true;

  String get _initials {
    final name = _user?.displayName ?? '';
    final parts = name
        .split(' ')
        .where((part) => part.trim().isNotEmpty)
        .toList();

    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    if (parts.isNotEmpty && parts[0].isNotEmpty) {
      return parts[0][0].toUpperCase();
    }
    return '?';
  }

  @override
  void initState() {
    super.initState();
    UsageService.notifier.addListener(_onUsageUpdated);

    final cachedUsage = UsageService.cachedStats;
    if (cachedUsage != null) {
      _currentUsage = cachedUsage.activeGenerationsUsed;
      _usageStats = cachedUsage;
      _isLoadingUsage = false;
    }

    _refreshUsage();
  }

  @override
  void dispose() {
    UsageService.notifier.removeListener(_onUsageUpdated);
    super.dispose();
  }

  void _onUsageUpdated() {
    final stats = UsageService.cachedStats;
    if (!mounted || stats == null || identical(stats, _usageStats)) return;
    setState(() {
      _currentUsage = stats.activeGenerationsUsed;
      _usageStats = stats;
      _isLoadingUsage = false;
    });
  }

  Future<void> _refreshUsage() async {
    try {
      final stats = await UsageService.fetchUsageStats();
      if (!mounted) return;
      if (stats == null) {
        setState(() {
          _isLoadingUsage = false;
          _usageStats = null;
          _currentUsage = 0;
        });
        return;
      }

      setState(() {
        _currentUsage = stats.activeGenerationsUsed;
        _usageStats = stats;
        _isLoadingUsage = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingUsage = false;
      });
    }
  }

  void _openEditProfile() {
    if (_isGuest) {
      showAuthRequiredPrompt(
        context,
        title: 'Create an account to edit your profile',
        message:
            'Create an account to save your profile and sync it across your devices.',
      );
      return;
    }

    Navigator.of(
      context,
    ).push(SlideRoute(page: const EditProfileScreen())).then((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _openPaywall() async {
    await Navigator.of(context).push(
      PaywallRoute(
        builder: (_) => PaywallScreen(
          reason: _upgradePaywallReason,
          onComplete: () {
            Navigator.of(context).pop();
          },
        ),
      ),
    );
    if (mounted) {
      await _refreshUsage();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = context.appTheme;
    final topPadding = MediaQuery.viewPaddingOf(context).top + AppDimens.gapM;

    return ColoredBox(
      color: theme.background,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        clipBehavior: Clip.none,
        child: AppPageContent(
          maxWidth: AppDimens.compactContentMaxWidth,
          minHorizontalPadding: AppDimens.gapL,
          maxHorizontalPadding: AppDimens.gapXL,
          bottomPadding: AppDimens.bottomNavHeight + AppDimens.gapL,
          topPadding: topPadding,
          child: Column(
            children: [
              _ProfileOverviewCard(
                user: _user,
                initials: _isGuest ? 'Sign In' : _initials,
                buildInitials: _buildInitials,
                onPhotoTap: _openEditProfile,
                titleOverride: _isGuest ? 'Sign in' : null,
                subtitleOverride: _isGuest
                    ? 'Create an account to save your designs, sync across devices, and keep more than 2 previews.'
                    : null,
              ),
              if (!_isGuest && _usageStats != null) ...[
                const SizedBox(height: AppDimens.gapM),
                UsageLimitCard(
                  key: const ValueKey<String>('usage_limit_card'),
                  used: _displayUsageUsed,
                  total: _currentUsageLimit,
                  title: _usageCardTitle,
                  subtitle: _usageCardSubtitle,
                  trailingLabel: _isSubscribed
                      ? _usageStats?.accessLabel
                      : null,
                  showProgress: true,
                  actionLabel: _shouldShowUpgradeCta ? 'Upgrade to Pro!' : null,
                  actionIcon: _shouldShowUpgradeCta
                      ? HugeIcons.strokeRoundedCrown
                      : null,
                  onActionTap: _shouldShowUpgradeCta ? _openPaywall : null,
                  onTap: () {
                    Navigator.of(context).push(
                      FadeRoute(
                        builder: (_) => UsageLimitDetailScreen(
                          used: _displayUsageUsed,
                          total: _currentUsageLimit,
                          stats: _usageStats,
                        ),
                      ),
                    );
                  },
                ),
              ],
              const SizedBox(height: AppDimens.gapM),
              _ProfileMenuCard(
                items: [
                  if (_isGuest)
                    _ProfileMenuItem(
                      title: 'Create Account',
                      onTap: () => showAuthRequiredPrompt(
                        context,
                        title: 'Create an account to save your progress',
                        message:
                            'Create an account to save designs, sync across devices, and personalize your profile.',
                      ),
                    ),
                  _ProfileMenuItem(
                    title: 'Edit Profile',
                    onTap: _openEditProfile,
                  ),
                  _ProfileMenuItem(
                    title: 'Settings',
                    onTap: () => Navigator.of(
                      context,
                    ).push(SlideRoute(page: const SettingsScreen())),
                  ),
                  _ProfileMenuItem(
                    title: 'Privacy Policy',
                    onTap: () => Navigator.of(
                      context,
                    ).push(SlideRoute(page: const PrivacyPolicyScreen())),
                  ),
                  _ProfileMenuItem(
                    title: 'Terms of Service',
                    onTap: () => Navigator.of(
                      context,
                    ).push(SlideRoute(page: const TermsOfServiceScreen())),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInitials() {
    final theme = context.appTheme;
    if (_isGuest) {
      return Center(
        child: Text(
          'Sign In',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: theme.textPrimary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
            height: 1.1,
          ),
        ),
      );
    }

    return Center(
      child: Text(
        _initials,
        style: TextStyle(
          color: theme.textPrimary,
          fontSize: 26,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.5,
        ),
      ),
    );
  }
}
