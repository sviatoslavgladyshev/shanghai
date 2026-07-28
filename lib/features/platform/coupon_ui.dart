import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/theme/theme.dart';
import '../../data/platform/platform_models.dart';
import '../../l10n/app_strings.dart';
import 'booking_detail_ui.dart';
import 'booking_ui.dart';
import 'liquid_platform_ui.dart';
import 'messaging_ui.dart' show ConversationAvatar;

/// Business context under the nav header on venue coupon lists.
class CouponsBusinessHeader extends StatelessWidget {
  final String businessName;
  final int availableCount;

  const CouponsBusinessHeader({
    super.key,
    required this.businessName,
    required this.availableCount,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(businessName, style: theme.text.sectionTitle),
        if (availableCount > 0) ...[
          const SizedBox(height: 4),
          Text(
            strings.couponsAvailableCount(availableCount),
            style: theme.text.caption.copyWith(color: theme.textSecondary),
          ),
        ],
      ],
    );
  }
}

class CouponDiscountBadge extends StatelessWidget {
  final String label;
  final bool muted;

  const CouponDiscountBadge({
    super.key,
    required this.label,
    this.muted = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final fg = muted ? theme.textSecondary : theme.textPrimary;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: muted
            ? theme.glassCard.withValues(alpha: theme.isDark ? 0.35 : 0.7)
            : theme.isDark
            ? AppColors.white.withValues(alpha: 0.12)
            : AppColors.black.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.glassBorder, width: 0.75),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(
          label,
          style: theme.text.sectionTitle.copyWith(
            color: fg,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
      ),
    );
  }
}

class CouponOfferCard extends StatelessWidget {
  final CouponSummary coupon;
  final String? businessNameOverride;
  final bool claiming;
  final String? actionError;
  final VoidCallback? onSave;
  final VoidCallback? onOpenWallet;

  const CouponOfferCard({
    super.key,
    required this.coupon,
    this.businessNameOverride,
    this.claiming = false,
    this.actionError,
    this.onSave,
    this.onOpenWallet,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final state = coupon.uiState;
    final muted =
        state == CouponUiState.expired ||
        state == CouponUiState.used ||
        state == CouponUiState.unavailable;
    final businessName =
        (businessNameOverride ?? coupon.businessName)?.trim().isNotEmpty == true
        ? (businessNameOverride ?? coupon.businessName)!.trim()
        : strings.couponsBusinessFallback;
    final value = coupon.valueLabel;
    final expiry = strings.couponsValidUntil(
      BookingPresentation.formatDate(coupon.expiresAt),
    );
    final semanticsParts = <String>[
      ?value,
      coupon.offerTitle,
      businessName,
      expiry,
      switch (state) {
        CouponUiState.available => strings.couponsAvailableState,
        CouponUiState.saved => strings.couponsSavedState,
        CouponUiState.used => strings.couponsUsedState,
        CouponUiState.expired => strings.couponsExpiredState,
        CouponUiState.unavailable => strings.couponsUnavailableState,
      },
    ];

    return Semantics(
      container: true,
      label: semanticsParts.join('. '),
      child: Opacity(
        opacity: muted ? 0.72 : 1,
        child: LiquidGlassCouponCard(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ConversationAvatar(initials: coupon.initials, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      businessName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.text.label.copyWith(
                        fontWeight: FontWeight.w600,
                        color: theme.textPrimary,
                      ),
                    ),
                  ),
                  if (value != null) ...[
                    const SizedBox(width: 10),
                    CouponDiscountBadge(label: value, muted: muted),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              Text(
                coupon.offerTitle,
                style: theme.text.sectionTitle.copyWith(
                  color: theme.textPrimary,
                ),
              ),
              if (coupon.description != null &&
                  coupon.description!.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  coupon.description!,
                  style: theme.text.body.copyWith(color: theme.textSecondary),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  HugeIcon(
                    icon: HugeIcons.strokeRoundedClock01,
                    size: 16,
                    color: theme.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      expiry,
                      style: theme.text.caption.copyWith(
                        color: theme.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              CouponSaveAction(
                state: state,
                claiming: claiming,
                error: actionError,
                onSave: onSave,
                onOpenWallet: onOpenWallet,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CouponSaveAction extends StatelessWidget {
  final CouponUiState state;
  final bool claiming;
  final String? error;
  final VoidCallback? onSave;
  final VoidCallback? onOpenWallet;

  const CouponSaveAction({
    super.key,
    required this.state,
    this.claiming = false,
    this.error,
    this.onSave,
    this.onOpenWallet,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);

    Widget body;
    switch (state) {
      case CouponUiState.available:
        body = LiquidGlassButton(
          label: claiming ? strings.couponsSaving : strings.couponsSaveAction,
          onTap: claiming || onSave == null ? null : onSave,
        );
      case CouponUiState.saved:
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                HugeIcon(
                  icon: HugeIcons.strokeRoundedTick02,
                  size: 18,
                  color: theme.textPrimary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    strings.couponsSavedState,
                    style: theme.text.label.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (onOpenWallet != null) ...[
              const SizedBox(height: 10),
              LiquidGlassButton(
                label: strings.couponsOpenWallet,
                onTap: onOpenWallet,
              ),
            ],
          ],
        );
      case CouponUiState.used:
        body = Text(
          strings.couponsUsedState,
          style: theme.text.label.copyWith(color: theme.textSecondary),
        );
      case CouponUiState.expired:
        body = Text(
          strings.couponsExpiredState,
          style: theme.text.label.copyWith(color: theme.textSecondary),
        );
      case CouponUiState.unavailable:
        body = Text(
          strings.couponsUnavailableState,
          style: theme.text.label.copyWith(color: theme.textSecondary),
        );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        body,
        if (error != null && error!.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            error!,
            style: theme.text.caption.copyWith(color: theme.destructive),
          ),
        ],
      ],
    );
  }
}

class CouponsLoadingState extends StatelessWidget {
  const CouponsLoadingState({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: const [
        _CouponSkeletonCard(),
        SizedBox(height: 16),
        _CouponSkeletonCard(),
      ],
    );
  }
}

class _CouponSkeletonCard extends StatelessWidget {
  const _CouponSkeletonCard();

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    Widget bar({required double width, required double height}) => DecoratedBox(
      decoration: BoxDecoration(
        color: theme.glassCard.withValues(alpha: theme.isDark ? 0.4 : 0.85),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.glassBorder, width: 0.6),
      ),
      child: SizedBox(width: width, height: height),
    );

    return LiquidGlassCouponCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: theme.glassCard,
                  border: Border.all(color: theme.glassBorder),
                ),
                child: const SizedBox(width: 40, height: 40),
              ),
              const SizedBox(width: 12),
              Expanded(child: bar(width: double.infinity, height: 14)),
              const SizedBox(width: 10),
              bar(width: 56, height: 28),
            ],
          ),
          const SizedBox(height: 14),
          bar(width: 180, height: 16),
          const SizedBox(height: 8),
          bar(width: 220, height: 12),
          const SizedBox(height: 14),
          bar(width: 160, height: 12),
          const SizedBox(height: 14),
          bar(width: double.infinity, height: 44),
        ],
      ),
    );
  }
}

class CouponsEmptyState extends StatelessWidget {
  final bool forBusiness;
  final VoidCallback? onPrimary;
  final VoidCallback? onSecondary;

  const CouponsEmptyState({
    super.key,
    required this.forBusiness,
    this.onPrimary,
    this.onSecondary,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: LiquidGlassCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: theme.glassCard,
                  border: Border.all(color: theme.glassBorder),
                ),
                child: Center(
                  child: HugeIcon(
                    icon: HugeIcons.strokeRoundedCoupon01,
                    size: 30,
                    color: theme.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                strings.couponsEmptyTitle,
                textAlign: TextAlign.center,
                style: theme.text.title,
              ),
              const SizedBox(height: 10),
              Text(
                forBusiness
                    ? strings.couponsEmptyBodyBusiness
                    : strings.couponsEmptyBodyGlobal,
                textAlign: TextAlign.center,
                style: theme.text.body.copyWith(color: theme.textSecondary),
              ),
              if (onPrimary != null) ...[
                const SizedBox(height: 18),
                LiquidGlassButton(
                  label: forBusiness
                      ? strings.couponsMessageBusiness
                      : strings.couponsBack,
                  onTap: onPrimary,
                ),
              ],
              if (onSecondary != null) ...[
                const SizedBox(height: 10),
                LiquidGlassButton(
                  label: strings.couponsBack,
                  onTap: onSecondary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class CouponsErrorState extends StatelessWidget {
  final VoidCallback onRetry;

  const CouponsErrorState({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: LiquidGlassCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                strings.couponsLoadFailed,
                textAlign: TextAlign.center,
                style: theme.text.body,
              ),
              const SizedBox(height: 14),
              LiquidGlassButton(
                label: strings.couponsRetry,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onRetry();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String couponStateLabel(AppStrings strings, CouponUiState state, {bool wallet = false}) {
  return switch (state) {
    CouponUiState.available => strings.couponsAvailableState,
    CouponUiState.saved =>
      wallet ? strings.couponsActiveState : strings.couponsSavedState,
    CouponUiState.used => strings.couponsUsedState,
    CouponUiState.expired => strings.couponsExpiredBadge,
    CouponUiState.unavailable => strings.couponsUnavailableState,
  };
}

class CouponStatusBadge extends StatelessWidget {
  final CouponUiState state;
  final bool wallet;

  const CouponStatusBadge({
    super.key,
    required this.state,
    this.wallet = false,
  });

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final muted =
        state == CouponUiState.used ||
        state == CouponUiState.expired ||
        state == CouponUiState.unavailable;
    return LiquidGlassStatusBadge(
      couponStateLabel(strings, state, wallet: wallet),
      muted: muted,
    );
  }
}

class CouponWalletHeader extends StatelessWidget {
  final int activeCount;

  const CouponWalletHeader({super.key, required this.activeCount});

  @override
  Widget build(BuildContext context) {
    if (activeCount <= 0) return const SizedBox.shrink();
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Text(
        strings.couponsActiveCount(activeCount),
        style: theme.text.caption.copyWith(color: theme.textSecondary),
      ),
    );
  }
}

class CouponWalletCard extends StatefulWidget {
  final CouponSummary coupon;
  final VoidCallback onOpen;

  const CouponWalletCard({
    super.key,
    required this.coupon,
    required this.onOpen,
  });

  @override
  State<CouponWalletCard> createState() => _CouponWalletCardState();
}

class _CouponWalletCardState extends State<CouponWalletCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final coupon = widget.coupon;
    final state = coupon.uiState;
    final muted =
        state == CouponUiState.expired ||
        state == CouponUiState.used ||
        state == CouponUiState.unavailable;
    final businessName =
        coupon.businessName?.trim().isNotEmpty == true
        ? coupon.businessName!.trim()
        : strings.couponsBusinessFallback;
    final value = coupon.valueLabel;
    final dateLabel = BookingPresentation.formatDate(coupon.expiresAt);
    final stateLabel = couponStateLabel(strings, state, wallet: true);
    final meta = '$stateLabel · ${strings.couponsUntilShort(dateLabel)}';

    return Semantics(
      button: true,
      label: [
        ?value,
        coupon.offerTitle,
        businessName,
        stateLabel,
        meta,
      ].join('. '),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onOpen();
        },
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? 0.985 : 1,
          duration: const Duration(milliseconds: 100),
          child: Opacity(
            opacity: muted ? 0.72 : 1,
            child: LiquidGlassCouponCard(
              padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      ConversationAvatar(initials: coupon.initials, size: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          businessName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.text.label.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (value != null) ...[
                        const SizedBox(width: 8),
                        Text(
                          value,
                          style: theme.text.sectionTitle.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                            color: muted
                                ? theme.textSecondary
                                : theme.textPrimary,
                          ),
                        ),
                      ],
                      const SizedBox(width: 4),
                      HugeIcon(
                        icon: HugeIcons.strokeRoundedArrowRight01,
                        size: 18,
                        color: theme.textSecondary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    coupon.offerTitle,
                    style: theme.text.sectionTitle.copyWith(
                      color: theme.textPrimary,
                    ),
                  ),
                  if (coupon.description != null &&
                      coupon.description!.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      coupon.description!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.text.body.copyWith(
                        color: theme.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      CouponStatusBadge(state: state, wallet: true),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          strings.couponsUntilShort(dateLabel),
                          style: theme.text.caption.copyWith(
                            color: theme.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CouponPassCard extends StatelessWidget {
  final CouponSummary coupon;

  const CouponPassCard({super.key, required this.coupon});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final state = coupon.uiState;
    final muted =
        state == CouponUiState.expired ||
        state == CouponUiState.used ||
        state == CouponUiState.unavailable;
    final businessName =
        coupon.businessName?.trim().isNotEmpty == true
        ? coupon.businessName!.trim()
        : strings.couponsBusinessFallback;
    final value = coupon.valueLabel;

    return Opacity(
      opacity: muted ? 0.78 : 1,
      child: LiquidGlassCouponCard(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ConversationAvatar(initials: coupon.initials, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    businessName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.text.label.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (value != null) ...[
              const SizedBox(height: 14),
              Text(
                value,
                style: theme.text.screenTitle.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.8,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(coupon.offerTitle, style: theme.text.sectionTitle),
            if (coupon.description != null &&
                coupon.description!.trim().isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                coupon.description!,
                style: theme.text.body.copyWith(color: theme.textSecondary),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                CouponStatusBadge(state: state, wallet: true),
                const Spacer(),
                Text(
                  strings.couponsValidUntil(
                    BookingPresentation.formatDateLong(coupon.expiresAt),
                  ),
                  style: theme.text.caption.copyWith(
                    color: theme.textSecondary,
                  ),
                ),
              ],
            ),
            if (coupon.code != null && coupon.code!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                strings.couponsCodeLabel,
                style: theme.text.caption.copyWith(color: theme.textSecondary),
              ),
              const SizedBox(height: 2),
              Text(
                coupon.code!,
                style: theme.text.label.copyWith(
                  letterSpacing: 0.6,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class CouponQrSection extends StatelessWidget {
  final CouponSummary coupon;
  final String? qrPayload;
  final String? businessName;
  final VoidCallback? onCopyCode;
  final VoidCallback? onEnlarge;

  const CouponQrSection({
    super.key,
    required this.coupon,
    required this.qrPayload,
    this.businessName,
    this.onCopyCode,
    this.onEnlarge,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final state = coupon.uiState;

    if (state == CouponUiState.used) {
      return LiquidGlassCouponCard(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(strings.couponsAlreadyUsed, style: theme.text.sectionTitle),
            if (coupon.redeemedAt != null) ...[
              const SizedBox(height: 6),
              Text(
                BookingPresentation.formatDateLong(coupon.redeemedAt!),
                style: theme.text.caption.copyWith(color: theme.textSecondary),
              ),
            ],
          ],
        ),
      );
    }
    if (state == CouponUiState.expired) {
      return LiquidGlassCouponCard(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Text(strings.couponsExpiredMessage, style: theme.text.body),
      );
    }
    if (qrPayload == null || qrPayload!.isEmpty) {
      return LiquidGlassCouponCard(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Text(
          strings.couponsRedemptionUnavailable,
          style: theme.text.body,
        ),
      );
    }

    return LiquidGlassCouponCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        children: [
          Text(
            strings.couponsShowQrHint,
            textAlign: TextAlign.center,
            style: theme.text.caption.copyWith(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: onEnlarge,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFFFFFFFF),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: theme.glassBorder.withValues(alpha: 0.55),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: QrImageView(
                  data: qrPayload!,
                  size: 168,
                  backgroundColor: const Color(0xFFFFFFFF),
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: Color(0xFF111111),
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: Color(0xFF111111),
                  ),
                ),
              ),
            ),
          ),
          if (coupon.code != null && coupon.code!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              coupon.code!,
              style: theme.text.label.copyWith(
                fontSize: 15,
                letterSpacing: 0.6,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              if (onCopyCode != null &&
                  coupon.code != null &&
                  coupon.code!.isNotEmpty)
                Expanded(
                  child: GlassSecondaryActionChip(
                    icon: HugeIcons.strokeRoundedCopy01,
                    label: strings.couponsCopyCode,
                    onTap: onCopyCode!,
                  ),
                ),
              if (onCopyCode != null &&
                  coupon.code != null &&
                  coupon.code!.isNotEmpty &&
                  onEnlarge != null)
                const SizedBox(width: 8),
              if (onEnlarge != null)
                Expanded(
                  child: GlassSecondaryActionChip(
                    icon: HugeIcons.strokeRoundedQrCode01,
                    label: strings.couponsEnlargeQr,
                    onTap: onEnlarge!,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class CouponActionsSection extends StatelessWidget {
  final bool showAppleWallet;
  final bool showGoogleWallet;
  final bool showCalendar;
  final VoidCallback? onAppleWallet;
  final VoidCallback? onGoogleWallet;
  final void Function(Rect anchor)? onCalendar;

  const CouponActionsSection({
    super.key,
    this.showAppleWallet = false,
    this.showGoogleWallet = false,
    this.showCalendar = false,
    this.onAppleWallet,
    this.onGoogleWallet,
    this.onCalendar,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final rows = <Widget>[];

    if (showAppleWallet && onAppleWallet != null) {
      rows.add(
        BookingActionRow(
          leading: const _CouponBrandSvg(
            'assets/branding/apple_wallet.svg',
            size: 24,
          ),
          title: strings.couponsAddToAppleWallet,
          subtitle: strings.bookingWalletSubtitle,
          onTap: (_) => onAppleWallet!(),
          showDivider: showGoogleWallet || showCalendar,
        ),
      );
    }
    if (showGoogleWallet && onGoogleWallet != null) {
      rows.add(
        BookingActionRow(
          leading: const _CouponBrandSvg(
            'assets/branding/google_wallet.svg',
            size: 24,
          ),
          title: strings.couponsAddToGoogleWallet,
          subtitle: strings.bookingWalletSubtitle,
          onTap: (_) => onGoogleWallet!(),
          showDivider: showCalendar,
        ),
      );
    }
    if (showCalendar && onCalendar != null) {
      rows.add(
        BookingActionRow(
          leading: _CouponBrandSvg(
            defaultTargetPlatform == TargetPlatform.android
                ? 'assets/branding/google_calendar.svg'
                : 'assets/branding/apple_calendar.svg',
            size: 22,
          ),
          title: strings.couponsAddReminder,
          subtitle: strings.couponsAddReminderSubtitle,
          onTap: onCalendar,
          showDivider: false,
        ),
      );
    }

    if (rows.isEmpty) return const SizedBox.shrink();

    return LiquidGlassCouponCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
            child: Text(strings.couponsActionsTitle, style: theme.text.sectionTitle),
          ),
          ...rows,
        ],
      ),
    );
  }
}

class _CouponBrandSvg extends StatelessWidget {
  final String asset;
  final double size;
  const _CouponBrandSvg(this.asset, {this.size = 24});

  @override
  Widget build(BuildContext context) {
    final needsPlate = asset.contains('apple_calendar');
    final icon = SvgPicture.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      allowDrawingOutsideViewBox: true,
    );
    if (!needsPlate) {
      return SizedBox(width: size, height: size, child: icon);
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFFF2F2F7),
        borderRadius: BorderRadius.circular(size * 0.22),
      ),
      alignment: Alignment.center,
      child: icon,
    );
  }
}

class CouponTermsSection extends StatelessWidget {
  final CouponSummary coupon;

  const CouponTermsSection({super.key, required this.coupon});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final rows = <({String label, String value})>[];

    if (coupon.startsAt != null) {
      rows.add((
        label: strings.couponsTermsValidFrom,
        value: BookingPresentation.formatDateLong(coupon.startsAt!),
      ));
    }
    rows.add((
      label: strings.couponsTermsValidUntil,
      value: BookingPresentation.formatDateLong(coupon.expiresAt),
    ));
    final minSpend = coupon.minimumSpendMinor;
    if (minSpend != null && minSpend > 0) {
      rows.add((
        label: strings.couponsTermsMinSpend,
        value: CouponSummary.formatMoneyMinor(minSpend, coupon.currency),
      ));
    }
    final maxDiscount = coupon.maximumDiscountMinor;
    if (maxDiscount != null && maxDiscount > 0) {
      rows.add((
        label: strings.couponsTermsMaxDiscount,
        value: CouponSummary.formatMoneyMinor(maxDiscount, coupon.currency),
      ));
    }
    final perUser = coupon.perCustomerLimit;
    if (perUser != null && perUser > 0) {
      rows.add((
        label: strings.couponsTermsPerUser,
        value: '$perUser',
      ));
    }
    if (coupon.combinable == false) {
      rows.add((
        label: strings.couponsTermsCombinable,
        value: strings.couponsTermsNotCombinable,
      ));
    }
    final freeText = coupon.termsText;
    if (freeText != null) {
      rows.add((label: strings.couponsTermsOther, value: freeText));
    }

    if (rows.isEmpty) return const SizedBox.shrink();

    return LiquidGlassCouponCard(
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(strings.couponsTermsTitle, style: theme.text.sectionTitle),
          const SizedBox(height: 12),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            Text(
              rows[i].label,
              style: theme.text.caption.copyWith(color: theme.textSecondary),
            ),
            const SizedBox(height: 2),
            Text(rows[i].value, style: theme.text.body),
          ],
        ],
      ),
    );
  }
}

class CouponBusinessSection extends StatelessWidget {
  final CouponSummary coupon;
  final VoidCallback? onOpen;

  const CouponBusinessSection({
    super.key,
    required this.coupon,
    this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final businessName =
        coupon.businessName?.trim().isNotEmpty == true
        ? coupon.businessName!.trim()
        : strings.couponsBusinessFallback;
    if (coupon.businessId == null || coupon.businessId!.isEmpty) {
      return const SizedBox.shrink();
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onOpen == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onOpen!();
            },
      child: LiquidGlassCouponCard(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Row(
          children: [
            ConversationAvatar(initials: coupon.initials, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                businessName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.text.label.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            if (onOpen != null)
              HugeIcon(
                icon: HugeIcons.strokeRoundedArrowRight01,
                size: 18,
                color: theme.textSecondary,
              ),
          ],
        ),
      ),
    );
  }
}

class CouponStatusTimeline extends StatelessWidget {
  final CouponSummary coupon;

  const CouponStatusTimeline({super.key, required this.coupon});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final entries = <({String title, String? subtitle, bool done})>[];

    if (coupon.claimedAt != null || coupon.claimed) {
      entries.add((
        title: strings.couponsHistorySaved,
        subtitle: coupon.claimedAt == null
            ? null
            : BookingPresentation.formatDateLong(coupon.claimedAt!),
        done: true,
      ));
    }
    if (coupon.uiState == CouponUiState.used || coupon.redeemedAt != null) {
      entries.add((
        title: strings.couponsHistoryUsed,
        subtitle: coupon.redeemedAt == null
            ? null
            : BookingPresentation.formatDateLong(coupon.redeemedAt!),
        done: true,
      ));
    } else if (coupon.uiState == CouponUiState.saved) {
      entries.add((
        title: strings.couponsHistoryUsePending,
        subtitle: strings.couponsHistoryAwaiting,
        done: false,
      ));
    } else if (coupon.uiState == CouponUiState.expired) {
      entries.add((
        title: strings.couponsExpiredBadge,
        subtitle: BookingPresentation.formatDateLong(coupon.expiresAt),
        done: true,
      ));
    }

    if (entries.isEmpty) return const SizedBox.shrink();

    return LiquidGlassCouponCard(
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(strings.couponsHistoryTitle, style: theme.text.sectionTitle),
          const SizedBox(height: 12),
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: entries[i].done
                          ? theme.textPrimary
                          : theme.glassBorder,
                    ),
                    child: const SizedBox(width: 8, height: 8),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(entries[i].title, style: theme.text.label),
                      if (entries[i].subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          entries[i].subtitle!,
                          style: theme.text.caption.copyWith(
                            color: theme.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class CouponStickyAction extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final String? message;

  static double scrollBottomPadding(
    BuildContext context, {
    bool hasMessage = false,
  }) {
    final safe = MediaQuery.paddingOf(context).bottom;
    return 12 + (hasMessage ? 46 : 0) + 52 + 12 + safe + 16;
  }

  const CouponStickyAction({
    super.key,
    required this.label,
    this.onTap,
    this.message,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (message != null && message!.isNotEmpty) ...[
              LiquidGlassCard(
                margin: EdgeInsets.zero,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Text(message!, style: theme.text.caption),
              ),
              const SizedBox(height: 8),
            ],
            LiquidGlassButton(label: label, onTap: onTap),
          ],
        ),
      ),
    );
  }
}

Future<void> showCouponQrOverlay(
  BuildContext context, {
  required String qrPayload,
  String? code,
  String? businessName,
}) {
  final strings = AppStrings.of(context);
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'qr',
    barrierColor: const Color(0xCC000000),
    pageBuilder: (dialogContext, animation, secondaryAnimation) {
      return SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: LiquidGlassCouponCard(
                margin: EdgeInsets.zero,
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (businessName != null && businessName.isNotEmpty) ...[
                      Text(
                        businessName,
                        textAlign: TextAlign.center,
                        style: context.appTheme.text.label.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFFFF),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: QrImageView(
                          data: qrPayload,
                          size: 260,
                          backgroundColor: const Color(0xFFFFFFFF),
                          eyeStyle: const QrEyeStyle(
                            eyeShape: QrEyeShape.square,
                            color: Color(0xFF111111),
                          ),
                          dataModuleStyle: const QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: Color(0xFF111111),
                          ),
                        ),
                      ),
                    ),
                    if (code != null && code.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        code,
                        style: context.appTheme.text.label.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    LiquidGlassButton(
                      label: strings.couponsCloseQr,
                      onTap: () => Navigator.pop(dialogContext),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
