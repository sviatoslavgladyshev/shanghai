import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';

import '../../../core/auth/cognito_auth_service.dart';
import '../../../core/theme/theme.dart';
import '../../../features/discovery/discovery_preferences.dart';
import '../../../features/discovery/profile_avatar_service.dart';
import '../../../l10n/app_strings.dart';
import '../../widgets/misc/action_row.dart';
import '../../widgets/misc/app_state_widgets.dart';
import '../../widgets/misc/header_app.dart';
import '../../widgets/misc/page_content.dart';
import '../../widgets/misc/screen_scaffold.dart';
import '../../widgets/modals/confirm_dialog.dart';
import '../../widgets/profile/avatar_edit_flow.dart';
import '../../widgets/profile/editable_avatar.dart';
import '../auth/auth_required_prompt.dart';

/// Account-only settings: identity, sign-in/out, and delete account.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _deletingAccount = false;

  bool get _isGuest => CognitoAuthService.instance.isGuestSession;

  @override
  void initState() {
    super.initState();
    DiscoveryPreferences.instance.load();
  }

  Future<void> _confirmSignOut() async {
    final strings = AppStrings.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: 'Выйти из аккаунта',
      body: 'Вы уверены, что хотите выйти?',
      confirmLabel: strings.profileSignOut,
    );

    if (confirmed == true) {
      await CognitoAuthService.instance.signOut();
      if (mounted) {
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final strings = AppStrings.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: 'Удалить аккаунт',
      body:
          'Аккаунт будет удалён безвозвратно. Сохранённые данные и сессии перестанут быть доступны.',
      confirmLabel: strings.profileDeleteAccount,
      isDestructive: true,
    );

    if (confirmed == true) {
      setState(() => _deletingAccount = true);

      try {
        await CognitoAuthService.instance.deleteAccount();
      } catch (e) {
        debugPrint('[Settings] Delete failed: $e');
        if (mounted) {
          setState(() => _deletingAccount = false);
        }
        return;
      }

      if (mounted) {
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
    }
  }

  Future<void> _promptForSignIn() {
    return showAuthRequiredPrompt(
      context,
      title: 'Войдите, чтобы управлять аккаунтом',
      message:
          'Создайте аккаунт или войдите, чтобы выходить из профиля, удалять аккаунт и синхронизировать данные.',
    );
  }

  Future<void> _editAvatar({required bool hasExisting}) async {
    if (_isGuest) return;
    await startAvatarEditFlow(context, hasExistingAvatar: hasExisting);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return AnimatedBuilder(
      animation: DiscoveryPreferences.instance,
      builder: (context, _) {
        return ValueListenableBuilder<bool>(
          valueListenable: CognitoAuthService.instance.guestModeListenable,
          builder: (context, _, child) {
            return ValueListenableBuilder<StartupAuthState>(
              valueListenable: CognitoAuthService.instance.authState,
              builder: (context, _, child) {
                return ValueListenableBuilder<CognitoUserProfile?>(
                  valueListenable:
                      CognitoAuthService.instance.cachedUserProfile,
                  builder: (context, cached, _) {
                    return ValueListenableBuilder<AvatarSessionState>(
                      valueListenable: ProfileAvatarService.instance.session,
                      builder: (context, avatarSession, _) {
                        final isGuest = _isGuest;
                        final name =
                            cached?.displayName ??
                            strings.profileTravelerFallback;
                        final email = cached?.email;
                        final city = DiscoveryPreferences.instance.city;
                        final picture = cached?.picture;
                        final hasAvatar =
                            picture != null && picture.trim().isNotEmpty;

                        return ScreenScaffold(
                          header: AppHeader(
                            showBackButton: true,
                            title: strings.profileAccount,
                          ),
                          children: [
                            Expanded(
                              child: SingleChildScrollView(
                                physics: const BouncingScrollPhysics(),
                                clipBehavior: Clip.none,
                                child: AppPageContent(
                                  maxWidth: AppDimens.compactContentMaxWidth,
                                  minHorizontalPadding: AppDimens.gapL,
                                  maxHorizontalPadding: AppDimens.gapXL,
                                  child: Column(
                                    children: [
                                      if (isGuest) ...[
                                        _SettingsRow(
                                          key: const ValueKey(
                                            'settings-sign-in',
                                          ),
                                          title: strings.profileSignIn,
                                          icon: HugeIcons.strokeRoundedLogin01,
                                          onTap: _promptForSignIn,
                                        ),
                                        const SizedBox(height: AppDimens.gapS),
                                        _SettingsRow(
                                          key: const ValueKey(
                                            'settings-create-account',
                                          ),
                                          title: strings.profileCreateAccount,
                                          icon:
                                              HugeIcons.strokeRoundedUserAdd01,
                                          onTap: _promptForSignIn,
                                        ),
                                      ] else ...[
                                        _AccountIdentityCard(
                                          name: name,
                                          email: email,
                                          picture: picture,
                                          city: city,
                                          initials: CognitoUserProfile(
                                            name: name,
                                            email: email,
                                          ).initials,
                                          previewBytes:
                                              avatarSession.previewBytes,
                                          uploading: avatarSession.uploading,
                                          onEditAvatar: () => _editAvatar(
                                            hasExisting: hasAvatar,
                                          ),
                                        ),
                                        const SizedBox(height: AppDimens.gapL),
                                        _buildSectionLabel('АККАУНТ'),
                                        const SizedBox(height: AppDimens.gapS),
                                        _SettingsRow(
                                          key: const ValueKey(
                                            'settings-sign-out',
                                          ),
                                          title: strings.profileSignOut,
                                          icon: HugeIcons.strokeRoundedLogout01,
                                          onTap: _confirmSignOut,
                                        ),
                                        const SizedBox(height: AppDimens.gapL),
                                        _buildSectionLabel('ОПАСНАЯ ЗОНА'),
                                        const SizedBox(height: AppDimens.gapS),
                                        _SettingsRow(
                                          key: const ValueKey(
                                            'settings-delete-account',
                                          ),
                                          title: strings.profileDeleteAccount,
                                          icon: HugeIcons.strokeRoundedDelete02,
                                          isDestructive: true,
                                          isLoading: _deletingAccount,
                                          onTap: _confirmDeleteAccount,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildSectionLabel(String text) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: AppDimens.gapXS),
        child: AppSectionLabel(text),
      ),
    );
  }
}

class _AccountIdentityCard extends StatelessWidget {
  final String name;
  final String? email;
  final String? picture;
  final String city;
  final String initials;
  final Uint8List? previewBytes;
  final bool uploading;
  final VoidCallback onEditAvatar;

  const _AccountIdentityCard({
    required this.name,
    required this.city,
    required this.initials,
    required this.onEditAvatar,
    required this.uploading,
    this.email,
    this.picture,
    this.previewBytes,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);

    return Semantics(
      label: email == null || email!.isEmpty ? name : '$name, $email',
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: theme.glassBorder, width: 0.9),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  EditableAvatar(
                    key: const ValueKey('account-editable-avatar'),
                    size: 88,
                    remoteUrl: picture,
                    previewBytes: previewBytes,
                    initials: initials,
                    showEditBadge: true,
                    uploading: uploading,
                    semanticsLabel: strings.profileChangePhotoSemantics,
                    onEdit: uploading ? null : onEditAvatar,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: theme.text.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (email != null && email!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            email!,
                            style: theme.text.caption,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ColoredBox(
                color: theme.glassBorder.withValues(alpha: 0.55),
                child: const SizedBox(height: 0.5, width: double.infinity),
              ),
              const SizedBox(height: 12),
              _AccountDetailRow(
                icon: HugeIcons.strokeRoundedCity01,
                label: strings.profileAccountCity,
                value: city,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountDetailRow extends StatelessWidget {
  final List<List<dynamic>> icon;
  final String label;
  final String value;

  const _AccountDetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HugeIcon(icon: icon, color: theme.accent, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.text.caption),
              const SizedBox(height: 2),
              Text(value, style: theme.text.label),
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingsRow extends StatefulWidget {
  final String title;
  final List<List<dynamic>>? icon;
  final bool isDestructive;
  final bool isLoading;
  final VoidCallback onTap;

  const _SettingsRow({
    super.key,
    required this.title,
    required this.onTap,
    this.icon,
    this.isDestructive = false,
    this.isLoading = false,
  });

  @override
  State<_SettingsRow> createState() => _SettingsRowState();
}

class _SettingsRowState extends State<_SettingsRow> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    const radius = 24.0;

    return Semantics(
      button: true,
      label: widget.title,
      child: Listener(
        onPointerDown: widget.isLoading
            ? null
            : (_) => setState(() => _pressed = true),
        onPointerUp: widget.isLoading
            ? null
            : (_) => setState(() => _pressed = false),
        onPointerCancel: widget.isLoading
            ? null
            : (_) => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? 0.975 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              boxShadow: [
                BoxShadow(
                  color: theme.shadow.withValues(
                    alpha: _pressed
                        ? (theme.isDark ? 0.18 : 0.06)
                        : (theme.isDark ? 0.3 : 0.11),
                  ),
                  blurRadius: _pressed ? 8 : 22,
                  offset: Offset(0, _pressed ? 3 : 9),
                ),
              ],
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                color: theme.isDark
                    ? const Color(0x42FFFFFF)
                    : theme.glassBorder,
                width: _pressed ? 1.2 : 0.9,
              ),
            ),
            child: IntrinsicHeight(
              child: LiquidGlass.withOwnLayer(
                settings: theme.cleanGlassSettings(
                  thickness: _pressed ? 18 : 14,
                  blur: _pressed ? 16 : 12,
                  glassColor: theme.isDark
                      ? (_pressed
                            ? const Color(0x38FFFFFF)
                            : const Color(0x24000000))
                      : (_pressed ? theme.glassCardPressed : theme.glassCard),
                ),
                shape: const LiquidRoundedSuperellipse(borderRadius: radius),
                clipBehavior: Clip.none,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: AppActionRow(
                    title: widget.isLoading ? 'Удаляем…' : widget.title,
                    leading: widget.icon == null
                        ? null
                        : HugeIcon(
                            icon: widget.icon!,
                            size: 22,
                            color: widget.isDestructive
                                ? theme.destructive
                                : theme.accent,
                          ),
                    onTap: widget.onTap,
                    enabled: !widget.isLoading,
                    destructive: widget.isDestructive,
                    titleStyle: AppTextStyles.body.copyWith(
                      color: widget.isDestructive
                          ? theme.destructive
                          : theme.textPrimary,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
