import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/theme.dart';
import '../../data/platform/platform_api.dart';
import '../../l10n/app_strings.dart';
import '../../services/booking_calendar.dart';
import '../../services/wallet_pass_service.dart';
import 'booking_ui.dart';
import 'liquid_platform_ui.dart';

bool get _preferGoogleCalendar =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

bool get _appleCalendarSupported =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

class BookingTimelineEntry {
  final String title;
  final String subtitle;
  final bool active;
  final bool upcoming;

  const BookingTimelineEntry({
    required this.title,
    required this.subtitle,
    this.active = true,
    this.upcoming = false,
  });
}

List<BookingTimelineEntry> buildBookingTimeline({
  required String status,
  required List history,
  required AppStrings strings,
  DateTime? createdAt,
  DateTime? startsAt,
}) {
  final entries = <BookingTimelineEntry>[];
  if (history.isNotEmpty) {
    for (final raw in history) {
      if (raw is! Map) continue;
      final next = raw['next_status']?.toString() ?? '';
      final at = raw['created_at']?.toString() ?? '';
      final parsed = DateTime.tryParse(at);
      entries.add(
        BookingTimelineEntry(
          title: BookingPresentation.statusLabel(next.isEmpty ? status : next),
          subtitle: parsed == null
              ? at
              : BookingPresentation.formatDateLong(parsed),
        ),
      );
    }
  } else {
    entries.add(
      BookingTimelineEntry(
        title: strings.bookingTimelineCreated,
        subtitle: createdAt == null
            ? strings.bookingTimelineJustNow
            : BookingPresentation.formatDateLong(createdAt),
      ),
    );
    final tone = BookingPresentation.statusTone(status);
    if (tone == BookingStatusTone.confirmed ||
        tone == BookingStatusTone.completed ||
        tone == BookingStatusTone.pending ||
        tone == BookingStatusTone.cancelled) {
      entries.add(
        BookingTimelineEntry(
          title: BookingPresentation.statusLabel(status),
          subtitle: strings.bookingTimelineStatusBody(status),
        ),
      );
    }
  }

  final upper = status.toUpperCase();
  if (upper == 'CONFIRMED' || upper == 'PENDING') {
    entries.add(
      BookingTimelineEntry(
        title: strings.bookingTimelineVisit,
        subtitle: startsAt == null
            ? strings.bookingTimelineVisitHint
            : BookingPresentation.formatDateLong(startsAt),
        upcoming: true,
        active: false,
      ),
    );
  }
  return entries;
}

class BookingHeroCard extends StatelessWidget {
  final String businessName;
  final String? chineseName;
  final String status;
  final DateTime? startsAt;
  final int partySize;
  final String confirmationCode;

  const BookingHeroCard({
    super.key,
    required this.businessName,
    required this.status,
    required this.partySize,
    required this.confirmationCode,
    this.chineseName,
    this.startsAt,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final accent = BookingPresentation.statusAccent(
      status,
      isDark: theme.isDark,
    );
    final initials = () {
      final parts = businessName
          .trim()
          .split(RegExp(r'\s+'))
          .where((p) => p.isNotEmpty)
          .toList();
      if (parts.isEmpty) return '?';
      if (parts.length == 1) {
        final s = parts.first;
        return s.substring(0, s.length >= 2 ? 2 : 1).toUpperCase();
      }
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }();

    return Semantics(
      label: [
        businessName,
        if (chineseName != null && chineseName!.isNotEmpty) chineseName!,
        BookingPresentation.statusLabel(status),
        if (startsAt != null) BookingPresentation.formatDateLong(startsAt!),
        if (startsAt != null) BookingPresentation.formatTime(startsAt!),
        BookingPresentation.formatGuests(partySize),
        confirmationCode,
      ].join('. '),
      child: LiquidGlassBookingCard(
        padding: EdgeInsets.zero,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: 4,
                child: ColoredBox(color: accent.withValues(alpha: 0.72)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accent.withValues(alpha: 0.12),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.28),
                            ),
                          ),
                          child: Text(
                            initials,
                            style: theme.text.label.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                businessName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.text.screenTitle.copyWith(
                                  fontSize: 28,
                                  height: 1.15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (chineseName != null &&
                                  chineseName!.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  chineseName!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.text.caption.copyWith(
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        BookingStatusCapsule(status),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (startsAt != null) ...[
                      BookingInfoRow(
                        icon: HugeIcons.strokeRoundedCalendar01,
                        label: BookingPresentation.formatDateLong(startsAt!),
                      ),
                      const SizedBox(height: 8),
                      BookingInfoRow(
                        icon: HugeIcons.strokeRoundedClock01,
                        label: BookingPresentation.formatTime(startsAt!),
                      ),
                      const SizedBox(height: 8),
                    ],
                    BookingInfoRow(
                      icon: HugeIcons.strokeRoundedUserGroup,
                      label: BookingPresentation.formatGuests(partySize),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      strings.bookingIdLabel,
                      style: theme.text.caption.copyWith(fontSize: 12),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      confirmationCode,
                      style: theme.text.caption.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: theme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BookingInfoRow extends StatelessWidget {
  final List<List<dynamic>> icon;
  final String label;

  const BookingInfoRow({super.key, required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Row(
      children: [
        HugeIcon(icon: icon, size: 18, color: theme.textSecondary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: theme.text.body.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class BookingQRCard extends StatelessWidget {
  final String qrPayload;
  final String confirmationCode;
  final String? expiresLabel;
  final VoidCallback onCopy;
  final void Function(Rect shareOrigin) onSaveImage;

  const BookingQRCard({
    super.key,
    required this.qrPayload,
    required this.confirmationCode,
    required this.onCopy,
    required this.onSaveImage,
    this.expiresLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    return LiquidGlassBookingCard(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      child: Column(
        children: [
          Text(
            strings.bookingQrCaption,
            textAlign: TextAlign.center,
            style: theme.text.caption.copyWith(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 14),
          DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFFFFFFFF),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: theme.glassBorder.withValues(alpha: 0.55),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: QrImageView(
                data: qrPayload,
                size: 196,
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
          const SizedBox(height: 12),
          Text(
            confirmationCode,
            style: theme.text.label.copyWith(
              fontSize: 15,
              letterSpacing: 0.6,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (expiresLabel != null) ...[
            const SizedBox(height: 4),
            Text(expiresLabel!, style: theme.text.caption),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _QrActionChip(
                  icon: HugeIcons.strokeRoundedCopy01,
                  label: strings.bookingCopyCode,
                  onTap: (_) => onCopy(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QrActionChip(
                  icon: HugeIcons.strokeRoundedImage01,
                  label: strings.bookingSaveImage,
                  onTap: onSaveImage,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Compact secondary action chip used inside QR / glass cards.
class GlassSecondaryActionChip extends StatelessWidget {
  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback onTap;

  const GlassSecondaryActionChip({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _QrActionChip(
      icon: icon,
      label: label,
      onTap: (_) => onTap(),
    );
  }
}

class _QrActionChip extends StatelessWidget {
  final List<List<dynamic>> icon;
  final String label;
  final void Function(Rect shareOrigin) onTap;

  const _QrActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.lightImpact();
          onTap(shareOriginFor(context));
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: theme.isDark
                  ? const Color(0x10FFFFFF)
                  : theme.glassCard.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: theme.glassBorder.withValues(alpha: 0.7),
                width: 0.8,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  HugeIcon(icon: icon, size: 16, color: theme.textSecondary),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: theme.text.caption.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        color: theme.textSecondary,
                      ),
                    ),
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

class _BrandSvg extends StatelessWidget {
  final String asset;
  final double size;
  const _BrandSvg(this.asset, {this.size = 24});

  @override
  Widget build(BuildContext context) {
    // Light plate so white-faced marks (Apple Calendar) stay readable on glass.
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
        border: Border.all(color: const Color(0x33000000), width: 0.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: icon,
    );
  }
}

class BookingTimeline extends StatelessWidget {
  final List<BookingTimelineEntry> entries;

  const BookingTimeline({super.key, required this.entries});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            strings.bookingTimelineTitle,
            style: theme.text.sectionTitle,
          ),
        ),
        LiquidGlassBookingCard(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            children: [
              for (var i = 0; i < entries.length; i++) ...[
                _TimelineRow(
                  entry: entries[i],
                  isLast: i == entries.length - 1,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _TimelineRow extends StatelessWidget {
  final BookingTimelineEntry entry;
  final bool isLast;

  const _TimelineRow({required this.entry, required this.isLast});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final dotColor = entry.upcoming
        ? theme.textMuted.withValues(alpha: 0.45)
        : theme.accent;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 18,
            child: Column(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: entry.active || entry.upcoming
                        ? dotColor
                        : theme.textMuted,
                    border: Border.all(color: theme.glassBorder, width: 0.8),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1.5,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: theme.glassBorder.withValues(alpha: 0.8),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.title,
                    style: theme.text.label.copyWith(
                      fontWeight: FontWeight.w600,
                      color: entry.upcoming
                          ? theme.textSecondary
                          : theme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(entry.subtitle, style: theme.text.caption),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class BookingActionRow extends StatelessWidget {
  final Widget leading;
  final String title;
  final String subtitle;
  final void Function(Rect shareOrigin)? onTap;
  final Widget? trailing;
  final Color? titleColor;
  final bool showDivider;

  const BookingActionRow({
    super.key,
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
    this.titleColor,
    this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final enabled = onTap != null;
    return Column(
      children: [
        Semantics(
          button: true,
          enabled: enabled,
          label: '$title. $subtitle',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap == null ? null : () => onTap!(shareOriginFor(context)),
            child: Opacity(
              opacity: enabled ? 1 : 0.48,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 28,
                        height: 28,
                        child: Center(child: leading),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: theme.text.label.copyWith(
                                fontWeight: FontWeight.w600,
                                color: titleColor ?? theme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(subtitle, style: theme.text.caption),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      trailing ??
                          HugeIcon(
                            icon: HugeIcons.strokeRoundedArrowRight01,
                            size: 18,
                            color: theme.textSecondary,
                          ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (showDivider)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: ColoredBox(
              color: theme.glassBorder.withValues(alpha: 0.55),
              child: const SizedBox(height: 0.5, width: double.infinity),
            ),
          ),
      ],
    );
  }
}

Future<String> resolveBookingShareText({
  required String businessName,
  required String code,
  required DateTime? startsAt,
  required int partySize,
  required String bookingId,
  PlatformApi? api,
}) async {
  final when = startsAt == null
      ? ''
      : '${BookingPresentation.formatDateLong(startsAt)} · ${BookingPresentation.formatTime(startsAt)}';
  final fallback = [
    businessName,
    if (when.isNotEmpty) when,
    BookingPresentation.formatGuests(partySize),
    code,
  ].join('\n');

  try {
    final data = await (api ?? PlatformApi()).post(
      '/bookings/$bookingId/share',
    );
    if (data is Map) {
      final shareText = data['shareText']?.toString().trim();
      if (shareText != null && shareText.isNotEmpty) {
        return shareText;
      }
    }
  } catch (_) {
    // Offline / API failure — still share the local summary.
  }
  return fallback;
}

Future<void> shareBookingSummary({
  required String bookingId,
  required String businessName,
  required String code,
  required DateTime? startsAt,
  required int partySize,
  required Rect sharePositionOrigin,
  PlatformApi? api,
}) async {
  final text = await resolveBookingShareText(
    bookingId: bookingId,
    businessName: businessName,
    code: code,
    startsAt: startsAt,
    partySize: partySize,
    api: api,
  );
  await SharePlus.instance.share(
    ShareParams(text: text, sharePositionOrigin: sharePositionOrigin),
  );
}

Future<String> resolveCouponShareText({
  required String couponId,
  required String title,
  String? businessName,
  String? discountLabel,
  String? code,
  DateTime? expiresAt,
  PlatformApi? api,
}) async {
  final expiry = expiresAt == null
      ? null
      : BookingPresentation.formatDateLong(expiresAt);
  final fallback = [
    if (businessName != null && businessName.trim().isNotEmpty)
      businessName.trim(),
    [
      if (discountLabel != null && discountLabel.isNotEmpty) discountLabel,
      title,
    ].join(' · '),
    if (code != null && code.trim().isNotEmpty) 'Код: ${code.trim()}',
    if (expiry != null) 'До: $expiry',
  ].where((line) => line.trim().isNotEmpty).join('\n');

  try {
    final data = await (api ?? PlatformApi()).post('/coupons/$couponId/share');
    if (data is Map) {
      final shareText = data['shareText']?.toString().trim();
      if (shareText != null && shareText.isNotEmpty) {
        return shareText;
      }
      final shareUrl = data['shareUrl']?.toString().trim();
      if (shareUrl != null && shareUrl.isNotEmpty) {
        return '$fallback\n\n$shareUrl';
      }
    }
  } catch (_) {
    // Offline / API failure — still share the local summary.
  }
  return fallback;
}

Future<void> shareCouponSummary({
  required String couponId,
  required String title,
  required Rect sharePositionOrigin,
  String? businessName,
  String? discountLabel,
  String? code,
  DateTime? expiresAt,
  PlatformApi? api,
}) async {
  final text = await resolveCouponShareText(
    couponId: couponId,
    title: title,
    businessName: businessName,
    discountLabel: discountLabel,
    code: code,
    expiresAt: expiresAt,
    api: api,
  );
  await SharePlus.instance.share(
    ShareParams(
      text: text,
      subject: [
        if (businessName != null && businessName.trim().isNotEmpty)
          businessName.trim(),
        title,
      ].join(' · '),
      sharePositionOrigin: sharePositionOrigin,
    ),
  );
}

Future<void> saveBookingQrImage({
  required String qrPayload,
  required String fileStem,
  required Rect sharePositionOrigin,
}) async {
  final painter = QrPainter(
    data: qrPayload,
    version: QrVersions.auto,
    gapless: true,
    eyeStyle: const QrEyeStyle(
      eyeShape: QrEyeShape.square,
      color: Color(0xFF111111),
    ),
    dataModuleStyle: const QrDataModuleStyle(
      dataModuleShape: QrDataModuleShape.square,
      color: Color(0xFF111111),
    ),
  );
  final imageData = await painter.toImageData(
    768,
    format: ui.ImageByteFormat.png,
  );
  if (imageData == null) return;
  final bytes = imageData.buffer.asUint8List();
  await SharePlus.instance.share(
    ShareParams(
      files: [
        XFile.fromData(bytes, mimeType: 'image/png', name: '$fileStem-qr.png'),
      ],
      sharePositionOrigin: sharePositionOrigin,
    ),
  );
}

Future<void> copyBookingCode(String code) async {
  await Clipboard.setData(ClipboardData(text: code));
}

/// Sticky bottom bar: Wallet / Calendar / Share always reachable.
///
/// Matches [BusinessDetailScreen] footer: floating liquid-glass pills over
/// the content (expanded primary + circular icon actions).
class BookingStickyFooter extends StatelessWidget {
  final bool walletAvailable;
  final bool walletBusy;
  final bool walletAdded;
  final VoidCallback? onWallet;
  final void Function(Rect anchor) onCalendar;
  final void Function(Rect shareOrigin) onShare;
  final String? message;

  static const double _controlRadius = 28;
  static const double _rowHeight = 52;
  static const double _outerPadding = 12;

  /// Bottom padding for the scroll content so Status is never under the footer.
  static double scrollBottomPadding(
    BuildContext context, {
    bool hasMessage = false,
  }) {
    final safe = MediaQuery.paddingOf(context).bottom;
    final messageBlock = hasMessage ? 46.0 : 0.0;
    return _outerPadding +
        messageBlock +
        _rowHeight +
        _outerPadding +
        safe +
        16;
  }

  const BookingStickyFooter({
    super.key,
    required this.walletAvailable,
    required this.onCalendar,
    required this.onShare,
    this.walletBusy = false,
    this.walletAdded = false,
    this.onWallet,
    this.message,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final walletEnabled = walletAvailable && !walletBusy && onWallet != null;
    final useGoogleWallet = WalletPassService.isGoogleWalletPlatform;
    final walletAsset = useGoogleWallet
        ? 'assets/branding/google_wallet.svg'
        : 'assets/branding/apple_wallet.svg';
    final calendarAsset = _preferGoogleCalendar
        ? 'assets/branding/google_calendar.svg'
        : 'assets/branding/apple_calendar.svg';
    final walletLabel = walletAdded
        ? strings.bookingWalletAdded
        : strings.bookingFooterWallet;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(_outerPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (message != null && message!.isNotEmpty) ...[
              _BookingFooterGlassSurface(
                radius: _controlRadius,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Text(
                  message!,
                  style: theme.text.caption,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: _BookingFooterPillButton(
                    label: walletLabel,
                    asset: walletAsset,
                    enabled: walletEnabled,
                    trailing: walletAdded
                        ? HugeIcon(
                            icon: HugeIcons.strokeRoundedTick02,
                            size: 16,
                            color: theme.accent,
                          )
                        : null,
                    onTap: walletEnabled ? onWallet : null,
                  ),
                ),
                const SizedBox(width: 8),
                Builder(
                  builder: (context) => _BookingFooterIconPill(
                    label: strings.bookingFooterCalendar,
                    asset: calendarAsset,
                    onTap: () => onCalendar(shareOriginFor(context)),
                  ),
                ),
                const SizedBox(width: 8),
                Builder(
                  builder: (context) => _BookingFooterIconPill(
                    label: strings.bookingFooterShare,
                    icon: HugeIcons.strokeRoundedShare01,
                    onTap: () => onShare(shareOriginFor(context)),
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

class _BookingFooterGlassSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  const _BookingFooterGlassSurface({
    required this.child,
    this.padding = EdgeInsets.zero,
    this.radius = BookingStickyFooter._controlRadius,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: theme.shadow.withValues(alpha: theme.isDark ? .3 : .1),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: LightweightLiquidGlass(
        settings: theme.cleanGlassSettings(
          thickness: 12,
          blur: 14,
          glassColor: theme.card.withValues(alpha: theme.isDark ? .48 : .88),
        ),
        shape: LiquidRoundedSuperellipse(borderRadius: radius),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: theme.glassCard,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: theme.glassControlBorder),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _BookingFooterPillButton extends StatelessWidget {
  final String label;
  final String asset;
  final bool enabled;
  final VoidCallback? onTap;
  final Widget? trailing;

  const _BookingFooterPillButton({
    required this.label,
    required this.asset,
    required this.enabled,
    this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: Opacity(
        opacity: enabled ? 1 : 0.42,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled
              ? () {
                  HapticFeedback.lightImpact();
                  onTap?.call();
                }
              : null,
          child: _BookingFooterGlassSurface(
            radius: BookingStickyFooter._controlRadius,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _BrandSvg(asset, size: 20),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: theme.text.button.copyWith(
                        color: theme.textPrimary,
                      ),
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 6),
                    trailing!,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BookingFooterIconPill extends StatelessWidget {
  final String label;
  final String? asset;
  final List<List<dynamic>>? icon;
  final VoidCallback onTap;

  const _BookingFooterIconPill({
    required this.label,
    required this.onTap,
    this.asset,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: _BookingFooterGlassSurface(
          radius: AppDimens.radiusFull,
          padding: const EdgeInsets.all(14),
          child: asset != null
              ? _BrandSvg(asset!, size: 22)
              : HugeIcon(icon: icon!, color: theme.textPrimary, size: 22),
        ),
      ),
    );
  }
}

/// iOS requires a non-zero share popover origin inside the source view.
Rect shareOriginFor(BuildContext context) {
  final box = context.findRenderObject() as RenderBox?;
  if (box != null && box.hasSize) {
    final size = box.size;
    if (size.width > 0 && size.height > 0) {
      return box.localToGlobal(Offset.zero) & size;
    }
  }
  final screen = MediaQuery.sizeOf(context);
  return Rect.fromCenter(
    center: Offset(screen.width / 2, screen.height / 2),
    width: 44,
    height: 44,
  );
}

enum BookingOverflowAction { refresh, copyCode, saveQr, manage }

enum BookingManageAction { reschedule, waitlist, cancel }

Future<BookingCalendarChoice?> showBookingCalendarMenu(
  BuildContext context, {
  required Rect anchor,
}) {
  HapticFeedback.selectionClick();
  return showGeneralDialog<BookingCalendarChoice>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Calendar apps',
    barrierColor: const Color(0x00000000),
    transitionDuration: Duration.zero,
    transitionBuilder: (context, animation, secondaryAnimation, child) => child,
    pageBuilder: (dialogContext, _, _) {
      return _BookingCalendarMenu(anchor: anchor);
    },
  );
}

class _BookingCalendarMenu extends StatefulWidget {
  final Rect anchor;

  const _BookingCalendarMenu({required this.anchor});

  @override
  State<_BookingCalendarMenu> createState() => _BookingCalendarMenuState();
}

class _BookingCalendarMenuState extends State<_BookingCalendarMenu> {
  final GlassMenuController _controller = GlassMenuController();
  BookingCalendarChoice? _result;
  bool _resolved = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.open();
    });
  }

  void _select(BookingCalendarChoice action) {
    HapticFeedback.lightImpact();
    _result = action;
  }

  void _handleClose() {
    if (_resolved) return;
    _resolved = true;
    Future.delayed(const Duration(milliseconds: 320), () {
      if (!mounted) return;
      Navigator.of(context).pop(_result);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final menuWidth = (viewportWidth - 24).clamp(220.0, 280.0).toDouble();
    final appleEnabled = _appleCalendarSupported;

    TextStyle itemStyle({Color? color}) => TextStyle(
      color: color ?? theme.textPrimary,
      fontSize: 15,
      fontWeight: FontWeight.w600,
    );

    final appleItem = GlassMenuItem(
      title: strings.bookingMenuAppleCalendar,
      subtitle: appleEnabled ? null : strings.bookingAppleCalendarUnavailable,
      icon: const _BrandSvg('assets/branding/apple_calendar.svg', size: 20),
      iconColor: theme.textPrimary,
      titleStyle: itemStyle(),
      enabled: appleEnabled,
      height: appleEnabled ? 44 : 56,
      onTap: () => _select(BookingCalendarChoice.apple),
    );
    final googleItem = GlassMenuItem(
      title: strings.bookingMenuGoogleCalendar,
      icon: const _BrandSvg('assets/branding/google_calendar.svg', size: 20),
      iconColor: theme.textPrimary,
      titleStyle: itemStyle(),
      onTap: () => _select(BookingCalendarChoice.google),
    );
    final outlookItem = GlassMenuItem(
      title: strings.bookingMenuOutlook,
      icon: const _BrandSvg('assets/branding/outlook.svg', size: 20),
      iconColor: theme.textPrimary,
      titleStyle: itemStyle(),
      onTap: () => _select(BookingCalendarChoice.outlook),
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _controller.close();
      },
      child: Stack(
        children: [
          Positioned(
            left: widget.anchor.left,
            top: widget.anchor.top,
            width: widget.anchor.width,
            height: widget.anchor.height,
            child: GlassMenu(
              controller: _controller,
              morphFromZero: true,
              trigger: const SizedBox.expand(),
              menuWidth: menuWidth,
              menuAlignment: GlassMenuAlignment.bottomCenter,
              autoAdjustToScreen: true,
              menuPadding: const EdgeInsets.all(10),
              onClose: _handleClose,
              quality: GlassQuality.standard,
              settings: LiquidGlassSettings(
                thickness: theme.isDark ? 26 : 20,
                blur: theme.isDark ? 22 : 20,
                glassColor: theme.isDark
                    ? const Color(0xE8161616)
                    : const Color(0xF0FFFFFF),
                lightIntensity: theme.glassLightIntensity,
                ambientStrength: theme.glassAmbientStrength,
                saturation: theme.isDark ? 1.1 : 1.18,
              ),
              items: [
                GlassMenuLabel(
                  title: strings.bookingChooseCalendar,
                  style: theme.text.caption.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (_preferGoogleCalendar) ...[
                  googleItem,
                  appleItem,
                  outlookItem,
                ] else ...[
                  appleItem,
                  googleItem,
                  outlookItem,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<BookingOverflowAction?> showBookingOverflowMenu(
  BuildContext context, {
  required Offset anchor,
  required bool canManage,
}) {
  HapticFeedback.selectionClick();
  return showGeneralDialog<BookingOverflowAction>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Booking actions',
    barrierColor: const Color(0x00000000),
    transitionDuration: Duration.zero,
    transitionBuilder: (context, animation, secondaryAnimation, child) => child,
    pageBuilder: (dialogContext, _, _) {
      return _BookingOverflowMenu(anchor: anchor, canManage: canManage);
    },
  );
}

class _BookingOverflowMenu extends StatefulWidget {
  final Offset anchor;
  final bool canManage;

  const _BookingOverflowMenu({required this.anchor, required this.canManage});

  @override
  State<_BookingOverflowMenu> createState() => _BookingOverflowMenuState();
}

class _BookingOverflowMenuState extends State<_BookingOverflowMenu> {
  final GlassMenuController _controller = GlassMenuController();
  BookingOverflowAction? _result;
  bool _resolved = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.open();
    });
  }

  void _select(BookingOverflowAction action) {
    HapticFeedback.lightImpact();
    _result = action;
  }

  void _handleClose() {
    if (_resolved) return;
    _resolved = true;
    Future.delayed(const Duration(milliseconds: 320), () {
      if (!mounted) return;
      Navigator.of(context).pop(_result);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final menuWidth = (viewportWidth - 24).clamp(220.0, 280.0).toDouble();

    TextStyle itemStyle({Color? color}) => TextStyle(
      color: color ?? theme.textPrimary,
      fontSize: 14,
      fontWeight: FontWeight.w600,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _controller.close();
      },
      child: Stack(
        children: [
          Positioned(
            left: widget.anchor.dx,
            top: widget.anchor.dy,
            child: GlassMenu(
              controller: _controller,
              morphFromZero: true,
              trigger: const SizedBox.shrink(),
              menuWidth: menuWidth,
              menuAlignment: GlassMenuAlignment.none,
              autoAdjustToScreen: true,
              menuPadding: const EdgeInsets.all(8),
              onClose: _handleClose,
              quality: GlassQuality.standard,
              settings: LiquidGlassSettings(
                thickness: theme.isDark ? 26 : 20,
                blur: theme.isDark ? 22 : 20,
                glassColor: theme.isDark
                    ? const Color(0xE8161616)
                    : const Color(0xF0FFFFFF),
                lightIntensity: theme.glassLightIntensity,
                ambientStrength: theme.glassAmbientStrength,
                saturation: theme.isDark ? 1.1 : 1.18,
              ),
              items: [
                GlassMenuItem(
                  title: strings.bookingRefresh,
                  icon: const HugeIcon(
                    icon: HugeIcons.strokeRoundedRefresh,
                    size: 18,
                  ),
                  iconColor: theme.textPrimary,
                  iconSize: 18,
                  height: 40,
                  titleStyle: itemStyle(),
                  onTap: () => _select(BookingOverflowAction.refresh),
                ),
                GlassMenuItem(
                  title: strings.bookingCopyBookingNumber,
                  icon: const HugeIcon(
                    icon: HugeIcons.strokeRoundedCopy01,
                    size: 18,
                  ),
                  iconColor: theme.textPrimary,
                  iconSize: 18,
                  height: 40,
                  titleStyle: itemStyle(),
                  maxLines: 2,
                  onTap: () => _select(BookingOverflowAction.copyCode),
                ),
                GlassMenuItem(
                  title: strings.bookingSaveQr,
                  icon: const HugeIcon(
                    icon: HugeIcons.strokeRoundedImage01,
                    size: 18,
                  ),
                  iconColor: theme.textPrimary,
                  iconSize: 18,
                  height: 40,
                  titleStyle: itemStyle(),
                  onTap: () => _select(BookingOverflowAction.saveQr),
                ),
                if (widget.canManage)
                  GlassMenuItem(
                    title: strings.bookingManageMenu,
                    icon: const HugeIcon(
                      icon: HugeIcons.strokeRoundedEdit02,
                      size: 18,
                    ),
                    iconColor: theme.textPrimary,
                    iconSize: 18,
                    height: 40,
                    titleStyle: itemStyle(),
                    trailing: HugeIcon(
                      icon: HugeIcons.strokeRoundedArrowRight01,
                      size: 16,
                      color: theme.textSecondary,
                    ),
                    maxLines: 2,
                    onTap: () => _select(BookingOverflowAction.manage),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<BookingManageAction?> showBookingManageSheet(BuildContext context) {
  HapticFeedback.selectionClick();
  final theme = context.appTheme;
  final strings = AppStrings.of(context);
  return showGeneralDialog<BookingManageAction>(
    context: context,
    barrierDismissible: true,
    barrierLabel: strings.bookingManageTitle,
    barrierColor: theme.shadow.withValues(alpha: 0.35),
    transitionDuration: const Duration(milliseconds: 220),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.08),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
    pageBuilder: (dialogContext, _, _) {
      return SafeArea(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: LiquidGlassBookingCard(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                    child: Text(
                      strings.bookingManageTitle,
                      style: theme.text.sectionTitle,
                    ),
                  ),
                  BookingActionRow(
                    leading: HugeIcon(
                      icon: HugeIcons.strokeRoundedCalendar03,
                      size: 20,
                      color: theme.textPrimary,
                    ),
                    title: strings.bookingReschedule,
                    subtitle: strings.bookingRescheduleSubtitle,
                    onTap: (_) => Navigator.of(
                      dialogContext,
                    ).pop(BookingManageAction.reschedule),
                    showDivider: true,
                  ),
                  BookingActionRow(
                    leading: HugeIcon(
                      icon: HugeIcons.strokeRoundedHourglass,
                      size: 20,
                      color: theme.textPrimary,
                    ),
                    title: strings.bookingWaitlist,
                    subtitle: strings.bookingWaitlistSubtitle,
                    onTap: (_) => Navigator.of(
                      dialogContext,
                    ).pop(BookingManageAction.waitlist),
                    showDivider: true,
                  ),
                  const SizedBox(height: 4),
                  BookingActionRow(
                    leading: HugeIcon(
                      icon: HugeIcons.strokeRoundedDelete02,
                      size: 20,
                      color: theme.destructive,
                    ),
                    title: strings.bookingCancel,
                    subtitle: strings.bookingCancelSubtitle,
                    onTap: (_) => Navigator.of(
                      dialogContext,
                    ).pop(BookingManageAction.cancel),
                    titleColor: theme.destructive,
                    showDivider: false,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
