import 'package:flutter/widgets.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';

import '../../../core/theme/theme.dart';
import '../../../services/auth_service.dart';
import '../../../services/theme_mode_service.dart';
import '../../widgets/buttons/toggle.dart';
import '../../widgets/misc/action_row.dart';
import '../../widgets/misc/app_state_widgets.dart';
import '../../widgets/misc/header_app.dart';
import '../../widgets/misc/page_content.dart';
import '../../widgets/misc/screen_scaffold.dart';
import '../../widgets/modals/confirm_dialog.dart';
import '../auth/auth_required_prompt.dart';

/// Settings screen with theme toggle, Sign Out, and Delete Account actions.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _deletingAccount = false;
  bool get _isGuest => AuthService.isGuestSession;

  Future<void> _confirmSignOut() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Sign Out',
      body: 'Are you sure you want to sign out?',
      confirmLabel: 'Sign Out',
    );

    if (confirmed == true) {
      await AuthService.signOut();
      if (mounted) {
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete Account',
      body:
          'Your account will be scheduled for deletion and can be recovered by signing back in within 14 days. After that, deletion becomes permanent.',
      confirmLabel: 'Delete Account',
      isDestructive: true,
    );

    if (confirmed == true) {
      setState(() => _deletingAccount = true);

      try {
        await AuthService.deleteAccount();
      } catch (e) {
        debugPrint('[Settings] Delete failed: $e');
      }

      if (mounted) {
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
    }
  }

  Future<void> _promptForSignIn() {
    return showAuthRequiredPrompt(
      context,
      title: 'Create an account to manage your settings',
      message:
          'Create an account to manage your profile, saved designs, and sync across devices.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return ScreenScaffold(
      header: const AppHeader(showBackButton: true, title: 'Settings'),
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
                  _buildSectionLabel('APPEARANCE'),
                  const SizedBox(height: AppDimens.gapS),
                  ValueListenableBuilder<AppThemeMode>(
                    valueListenable: ThemeModeService.modeListenable,
                    builder: (context, mode, _) => ThemeModeToggle(
                      value: mode,
                      onChanged: ThemeModeService.setMode,
                      showIcons: true,
                    ),
                  ),
                  const SizedBox(height: AppDimens.gapL),
                  _buildSectionLabel('ACCOUNT'),
                  const SizedBox(height: AppDimens.gapS),
                  _SettingsRow(
                    title: _isGuest ? 'Create Account' : 'Sign Out',
                    onTap: _isGuest ? _promptForSignIn : _confirmSignOut,
                  ),
                  if (!_isGuest) ...[
                    const SizedBox(height: AppDimens.gapL),
                    _buildSectionLabel('DANGER ZONE'),
                    const SizedBox(height: AppDimens.gapS),
                    _SettingsRow(
                      title: 'Delete Account',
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

class _SettingsRow extends StatefulWidget {
  final String title;
  final bool isDestructive;
  final bool isLoading;
  final VoidCallback onTap;

  const _SettingsRow({
    required this.title,
    required this.onTap,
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

    return Listener(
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
              color: theme.isDark ? const Color(0x42FFFFFF) : theme.glassBorder,
              width: _pressed ? 1.2 : 0.9,
            ),
          ),
          child: IntrinsicHeight(
            child: LiquidGlass.withOwnLayer(
              settings: LiquidGlassSettings(
                thickness: _pressed ? 30 : 24,
                blur: _pressed ? 24 : 20,
                glassColor: theme.isDark
                    ? (_pressed
                          ? const Color(0x38FFFFFF)
                          : const Color(0x24000000))
                    : (_pressed ? theme.glassCardPressed : theme.glassCard),
                lightIntensity: theme.glassLightIntensity,
                ambientStrength: theme.glassAmbientStrength,
                saturation: theme.isDark ? 1.1 : 1.18,
              ),
              shape: const LiquidRoundedSuperellipse(borderRadius: radius),
              clipBehavior: Clip.none,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child: AppActionRow(
                  title: widget.isLoading ? 'Deleting…' : widget.title,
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
    );
  }
}
