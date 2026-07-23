import "package:flutter/widgets.dart";
import "package:liquid_glass_widgets/liquid_glass_renderer.dart";

import "../../../core/theme/theme.dart";
import "../../../core/utils/status_bar.dart";
import "../../../services/beta_eligibility_service.dart";
import "../../widgets/buttons/primary_button.dart";

class BetaAccessStateScreen extends StatelessWidget {
  final BetaEligibilityResult? result;
  final String? errorMessage;
  final VoidCallback onRetry;
  final VoidCallback onJoinWaitlist;
  final bool isJoiningWaitlist;

  const BetaAccessStateScreen({
    super.key,
    this.result,
    this.errorMessage,
    required this.onRetry,
    required this.onJoinWaitlist,
    this.isJoiningWaitlist = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final text = context.appText;
    final content = _resolveContent();
    final access = result?.access;
    final showAccessMeta =
        access != null &&
        result?.signup != null &&
        access.decision != "not_registered";

    return StatusBar(
      brightness: theme.isDark ? Brightness.dark : Brightness.light,
      child: Container(
        color: theme.background,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppDimens.gapL),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: _AccessGlassPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _StatusDot(color: content.color),
                      const SizedBox(height: AppDimens.gapL),
                      Text(
                        content.eyebrow,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.overline.copyWith(
                          color: content.color,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: AppDimens.gapS),
                      Text(
                        content.title,
                        textAlign: TextAlign.center,
                        style: text.screenTitle,
                      ),
                      const SizedBox(height: AppDimens.gapM),
                      Text(
                        content.message,
                        textAlign: TextAlign.center,
                        style: text.body.copyWith(color: theme.textSecondary),
                      ),
                      if (showAccessMeta) ...[
                        const SizedBox(height: AppDimens.gapL),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: AppDimens.gapS,
                          runSpacing: AppDimens.gapS,
                          children: [
                            _InfoChip(label: access.tier),
                            _InfoChip(label: access.accessStatus),
                            if ((access.productInterest ?? "").isNotEmpty)
                              _InfoChip(
                                label: "Product: ${access.productInterest!}",
                              ),
                            if ((access.platformInterest ?? "").isNotEmpty)
                              _InfoChip(
                                label: "Platform: ${access.platformInterest!}",
                              ),
                          ],
                        ),
                      ],
                      if (content.primaryLabel != null ||
                          content.secondaryLabel != null) ...[
                        const SizedBox(height: AppDimens.gapXL),
                        if (content.primaryLabel != null)
                          PrimaryButton(
                            label: content.primaryLabel!,
                            onPressed: content.primaryIsWaitlistAction
                                ? onJoinWaitlist
                                : onRetry,
                            isLoading:
                                content.primaryIsWaitlistAction &&
                                isJoiningWaitlist,
                          ),
                        if (content.primaryLabel != null &&
                            content.secondaryLabel != null)
                          const SizedBox(height: AppDimens.gapM),
                        if (content.secondaryLabel != null)
                          _SecondaryButton(
                            label: content.secondaryLabel!,
                            onPressed: onRetry,
                          ),
                      ],
                      if (content.footer.isNotEmpty) ...[
                        const SizedBox(height: AppDimens.gapL),
                        Text(
                          content.footer,
                          textAlign: TextAlign.center,
                          style: text.caption.copyWith(color: theme.textMuted),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  _ScreenContent _resolveContent() {
    if (errorMessage != null && errorMessage!.trim().isNotEmpty) {
      return _ScreenContent(
        eyebrow: "VERIFICATION",
        title: "We couldn't verify your access.",
        message: errorMessage!,
        footer:
            "Please try again. If the issue persists, reach out to us at info@ateno.co.",
        primaryLabel: "Try Again",
        color: const Color(0xFFF59E0B),
      );
    }

    final access = result?.access;
    if (access == null) {
      return _ScreenContent(
        eyebrow: "BETA STATUS",
        title: "Verifying your access...",
        message:
            "Just a moment while we securely confirm your beta eligibility.",
        footer: "",
        color: const Color(0xFF38BDF8),
      );
    }

    switch (access.decision) {
      case "not_registered":
        final hasSeats = access.hasAvailableSeats || access.spotsRemaining > 0;
        return _ScreenContent(
          eyebrow: "EARLY ACCESS",
          title: hasSeats
              ? "A beta seat is available."
              : "Beta seats are currently full.",
          message: hasSeats
              ? "You don't have app beta access yet. Do you want to join the beta test now?"
              : "No seats are available right now. Join the waitlist and we'll notify you via email when a seat opens up.",
          footer: hasSeats
              ? "Join now to claim your beta seat."
              : "Join the waitlist now and we'll notify you via email when a seat is available.",
          primaryLabel: hasSeats ? "Join Beta Test" : "Join Waitlist",
          primaryIsWaitlistAction: true,
          color: const Color(0xFFF59E0B),
        );
      case "product_mismatch":
        return _ScreenContent(
          eyebrow: "APP ACCESS",
          title: "App access not included.",
          message: access.message,
          footer:
              "If you recently updated your account, please refresh your status.",
          secondaryLabel: "Refresh Status",
          color: const Color(0xFFF59E0B),
        );
      case "rejected":
      case "removed":
      case "expired":
        return _ScreenContent(
          eyebrow: "ACCESS UNAVAILABLE",
          title: "Beta access is unavailable.",
          message: access.message,
          footer:
              "If you believe this is an error, please contact info@ateno.co for support.",
          secondaryLabel: "Check Status",
          color: const Color(0xFFF87171),
        );
      default:
        return _ScreenContent(
          eyebrow: "WAITING LIST",
          title: "You're on the list.",
          message: access.message,
          footer:
              "We'll update your status right here as soon as you're invited.",
          secondaryLabel: "Refresh Status",
          color: const Color(0xFFF59E0B),
        );
    }
  }
}

class _AccessGlassPanel extends StatelessWidget {
  final Widget child;

  const _AccessGlassPanel({required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    const radius = 28.0;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: theme.shadow.withValues(alpha: theme.isDark ? 0.38 : 0.14),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: theme.isDark ? const Color(0x4DFFFFFF) : theme.glassBorder,
          width: 1,
        ),
      ),
      child: IntrinsicHeight(
        child: LiquidGlass.withOwnLayer(
          settings: LiquidGlassSettings(
            thickness: 26,
            blur: 22,
            glassColor: theme.isDark
                ? const Color(0x26000000)
                : theme.glassCard,
            lightIntensity: theme.glassLightIntensity,
            ambientStrength: theme.isDark ? 0.5 : theme.glassAmbientStrength,
            saturation: theme.isDark ? 1.1 : 1.18,
          ),
          shape: const LiquidRoundedSuperellipse(borderRadius: radius),
          child: Padding(
            padding: const EdgeInsets.all(AppDimens.gapXL),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  final Color color;

  const _StatusDot({required this.color});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          shape: BoxShape.circle,
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Center(
          child: Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final String label;

  const _InfoChip({required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.gapM,
        vertical: AppDimens.gapS,
      ),
      decoration: BoxDecoration(
        color: theme.isDark ? const Color(0x24FFFFFF) : const Color(0x5CFFFFFF),
        borderRadius: BorderRadius.circular(AppDimens.radiusFull),
        border: Border.all(
          color: theme.isDark
              ? const Color(0x38FFFFFF)
              : const Color(0x9FFFFFFF),
        ),
      ),
      child: Text(
        label,
        style: AppTextStyles.overline.copyWith(color: theme.textSecondary),
      ),
    );
  }
}

class _SecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const _SecondaryButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return GestureDetector(
      onTap: onPressed,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: AppDimens.buttonHeight,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: theme.isDark ? const Color(0x42FFFFFF) : theme.glassBorder,
          ),
          color: theme.isDark ? const Color(0x22000000) : theme.glassCard,
          boxShadow: [
            BoxShadow(
              color: theme.shadow.withValues(alpha: theme.isDark ? 0.2 : 0.07),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Text(
          label,
          style: AppTextStyles.button.copyWith(color: theme.textPrimary),
        ),
      ),
    );
  }
}

class _ScreenContent {
  final String eyebrow;
  final String title;
  final String message;
  final String footer;
  final String? primaryLabel;
  final bool primaryIsWaitlistAction;
  final String? secondaryLabel;
  final Color color;

  const _ScreenContent({
    required this.eyebrow,
    required this.title,
    required this.message,
    required this.footer,
    this.primaryLabel,
    this.primaryIsWaitlistAction = false,
    this.secondaryLabel,
    required this.color,
  });
}
