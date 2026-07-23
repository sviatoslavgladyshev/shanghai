import "dart:async";

import "package:flutter/widgets.dart";
import "package:hugeicons/hugeicons.dart";

import "../../../core/config/legal_config.dart";
import "../../../core/theme/theme.dart";
import "../../../services/auth_service.dart";
import "../../../services/moderation_guard_service.dart";
import "../../widgets/misc/app_state_widgets.dart";
import "../../widgets/misc/ateno_circle_icon.dart";
import "../../widgets/misc/button_custom.dart";
import "../../widgets/misc/page_content.dart";
import "../../widgets/misc/screen_scaffold.dart";
import "../../widgets/misc/slide_route.dart";
import "../room/web_view_screen.dart";

class AccountBannedScreen extends StatelessWidget {
  final AccountModerationBlock block;

  const AccountBannedScreen({super.key, required this.block});

  Future<void> _returnToSignIn() async {
    ModerationGuardService.clearBlockedState();
    try {
      await AuthService.signOut();
    } catch (_) {
      // ignore sign-out failures; the block state is still cleared
    }
  }

  void _openSupport(BuildContext context) {
    Navigator.of(context).push(
      SlideRoute(
        page: WebViewScreen(
          url: LegalConfig.supportUrl,
          title: "Support",
          subtitle: "Ateno Help",
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final text = context.appText;
    final safeReason = (block.reason ?? "").trim();
    final safeBannedAt = (block.bannedAt ?? "").trim();
    final hasReason = safeReason.isNotEmpty;

    return ScreenScaffold(
      bodyColor: theme.background,
      children: [
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: AppPageContent(
              maxWidth: AppDimens.compactContentMaxWidth,
              topPadding: AppDimens.gapXL,
              bottomPadding: AppDimens.gapXL,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: AtenoCircleIcon(
                      size: 92,
                      child: const HugeIcon(
                        icon: HugeIcons.strokeRoundedAlert02,
                        size: 40,
                        color: AppColors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppDimens.gapL),
                  Text(
                    "Account Access Restricted",
                    textAlign: TextAlign.center,
                    style: text.screenTitle.copyWith(
                      color: theme.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppDimens.gapS),
                  Text(
                    "Your account cannot currently access Ateno features.",
                    textAlign: TextAlign.center,
                    style: text.body.copyWith(color: theme.textSecondary),
                  ),
                  const SizedBox(height: AppDimens.gapL),
                  AppSurface(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppDimens.gapL),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const AppSectionLabel("ACCOUNT MODERATION"),
                        const SizedBox(height: AppDimens.gapS),
                        Text(
                          block.message,
                          style: text.body.copyWith(
                            color: theme.textSecondary,
                            height: 1.45,
                          ),
                        ),
                        if (hasReason) ...[
                          const SizedBox(height: AppDimens.gapM),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(AppDimens.gapM),
                            decoration: BoxDecoration(
                              color: theme.muted,
                              borderRadius: BorderRadius.circular(
                                AppDimens.radiusM,
                              ),
                              border: Border.all(color: theme.borderLight),
                            ),
                            child: Text(
                              safeReason,
                              style: text.body.copyWith(
                                color: theme.textPrimary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                        if (safeBannedAt.isNotEmpty) ...[
                          const SizedBox(height: AppDimens.gapM),
                          Text(
                            "Status updated: $safeBannedAt",
                            style: text.caption.copyWith(
                              color: theme.textMuted,
                            ),
                          ),
                        ],
                        const SizedBox(height: AppDimens.gapM),
                        Text(
                          "If you think this is a mistake, contact ${LegalConfig.supportEmail} for review.",
                          style: text.caption.copyWith(
                            color: theme.textSecondary,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppDimens.gapM),
                  AtenoButton(
                    label: "Contact Support",
                    variant: ButtonVariant.secondary,
                    icon: HugeIcons.strokeRoundedArrowRight01,
                    onTap: () => _openSupport(context),
                  ),
                  const SizedBox(height: AppDimens.gapS),
                  AtenoButton(
                    label: "Return to Sign In",
                    onTap: () => unawaited(_returnToSignIn()),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
