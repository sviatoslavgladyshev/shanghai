import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/config/app_environment.dart';
import '../../core/theme/theme.dart';
import '../../data/discovery/discovery_repository.dart';
import '../../data/platform/platform_api.dart';
import '../../data/platform/platform_models.dart';
import '../../l10n/app_strings.dart';
import '../../services/booking_calendar.dart';
import '../../services/wallet_pass_service.dart';
import '../../ui/widgets/misc/nav_header.dart';
import '../../ui/widgets/modals/confirm_dialog.dart';
import 'booking_detail_ui.dart';
import 'booking_ui.dart';
import 'business_navigation.dart';
import 'coupon_ui.dart';
import 'liquid_platform_ui.dart';
import 'messaging_screens.dart' show ConversationsScreen;
import 'platform_error_widgets.dart';
import 'platform_page_shell.dart';
import 'platform_route.dart';

class CouponWalletScreen extends StatefulWidget {
  const CouponWalletScreen({super.key});
  @override
  State<CouponWalletScreen> createState() => _CouponWalletScreenState();
}

class CouponDiscoveryScreen extends StatefulWidget {
  final String? businessId;
  final String? businessName;
  const CouponDiscoveryScreen({super.key, this.businessId, this.businessName});
  @override
  State<CouponDiscoveryScreen> createState() => _CouponDiscoveryScreenState();
}

class _CouponDiscoveryScreenState extends State<CouponDiscoveryScreen> {
  final api = PlatformApi();
  List<CouponSummary> _coupons = const [];
  bool _loading = true;
  String? _error;
  String? _claimingId;
  final Map<String, String> _claimErrors = {};

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw =
          (await api.get(
                '/coupons',
                query: widget.businessId == null
                    ? null
                    : {'businessId': widget.businessId!},
              ))
              as List? ??
          const [];
      final coupons = raw
          .map(
            (item) => CouponSummary.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList();
      if (!mounted) return;
      setState(() {
        _coupons = coupons;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'load_failed';
      });
    }
  }

  Future<void> _claim(CouponSummary coupon) async {
    if (_claimingId != null) return;
    if (coupon.uiState != CouponUiState.available) return;
    setState(() {
      _claimingId = coupon.id;
      _claimErrors.remove(coupon.id);
    });
    try {
      await api.post('/coupons/${coupon.id}/claim');
      if (!mounted) return;
      setState(() {
        _claimingId = null;
        _coupons = [
          for (final item in _coupons)
            if (item.id == coupon.id)
              item.copyWith(claimed: true, claimStatus: 'CLAIMED')
            else
              item,
        ];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _claimingId = null;
        _claimErrors[coupon.id] = AppStrings.of(context).couponsSaveFailed;
      });
    }
  }

  String? get _resolvedBusinessName {
    final override = widget.businessName?.trim();
    if (override != null && override.isNotEmpty) return override;
    for (final coupon in _coupons) {
      final name = coupon.businessName?.trim();
      if (name != null && name.isNotEmpty) return name;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final title = widget.businessId == null
        ? strings.couponsGlobalTitle
        : strings.couponsVenueTitle;
    return PlatformPageShell(title, _buildBody(context, strings));
  }

  Widget _buildBody(BuildContext context, AppStrings strings) {
    if (_loading && _coupons.isEmpty) {
      return const CouponsLoadingState();
    }
    if (_error != null && _coupons.isEmpty) {
      return CouponsErrorState(onRetry: _load);
    }
    if (_coupons.isEmpty) {
      return CouponsEmptyState(
        forBusiness: widget.businessId != null,
        onPrimary: widget.businessId == null
            ? () => Navigator.maybePop(context)
            : () => Navigator.pushReplacement(
                context,
                platformRoute(
                  ConversationsScreen(
                    businessId: widget.businessId!,
                    businessName: _resolvedBusinessName,
                  ),
                ),
              ),
        onSecondary: widget.businessId == null
            ? null
            : () => Navigator.maybePop(context),
      );
    }

    final businessName = _resolvedBusinessName;
    final availableCount = _coupons
        .where((c) => c.uiState == CouponUiState.available)
        .length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (businessName != null) ...[
          CouponsBusinessHeader(
            businessName: businessName,
            availableCount: availableCount > 0
                ? availableCount
                : _coupons.length,
          ),
          const SizedBox(height: 16),
        ],
        for (final coupon in _coupons)
          CouponOfferCard(
            key: ValueKey(coupon.id),
            coupon: coupon,
            businessNameOverride: businessName,
            claiming: _claimingId == coupon.id,
            actionError: _claimErrors[coupon.id],
            onSave: coupon.uiState == CouponUiState.available
                ? () => unawaited(_claim(coupon))
                : null,
            onOpenWallet: coupon.uiState == CouponUiState.saved
                ? () => Navigator.push(
                    context,
                    platformRoute(
                      CouponDetailsScreen(couponId: coupon.id, initial: coupon),
                    ),
                  )
                : null,
          ),
      ],
    );
  }
}

class _CouponWalletScreenState extends State<CouponWalletScreen> {
  final api = PlatformApi();
  late Future<List<CouponSummary>> future;
  @override
  void initState() {
    super.initState();
    future = load();
  }

  Future<List<CouponSummary>> load() async {
    final raw = (await api.get('/coupons/me')) as List? ?? const [];
    final coupons = raw
        .map((e) => CouponSummary.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return CouponSummary.sortForWallet(coupons);
  }

  Future<void> _openDetails(CouponSummary coupon) async {
    await Navigator.push(
      context,
      platformRoute(CouponDetailsScreen(couponId: coupon.id, initial: coupon)),
    );
    if (!mounted) return;
    setState(() => future = load());
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return PlatformPageShell(
      strings.couponsWalletTitle,
      FutureBuilder(
        future: future,
        builder: (context, s) {
          if (s.hasError) {
            return CouponsErrorState(
              onRetry: () => setState(() {
                future = load();
              }),
            );
          }
          if (!s.hasData) return const CouponsLoadingState();
          final coupons = s.data!;
          if (coupons.isEmpty) {
            return platformUnavailableFeature(
              context,
              icon: HugeIcons.strokeRoundedCoupon01,
              title: strings.couponsWalletEmptyTitle,
              body: strings.couponsWalletEmptyBody,
              primaryLabel: strings.couponsFindAction,
              onPrimary: () => Navigator.pushReplacement(
                context,
                platformRoute(const CouponDiscoveryScreen()),
              ),
              secondaryLabel: strings.couponsBack,
              onSecondary: () => Navigator.maybePop(context),
            );
          }
          final activeCount = coupons
              .where((c) => c.uiState == CouponUiState.saved)
              .length;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              CouponWalletHeader(activeCount: activeCount),
              for (final coupon in coupons)
                CouponWalletCard(
                  key: ValueKey(coupon.id),
                  coupon: coupon,
                  onOpen: () => unawaited(_openDetails(coupon)),
                ),
            ],
          );
        },
      ),
    );
  }
}

class CouponDetailsScreen extends StatefulWidget {
  final String couponId;
  final CouponSummary? initial;
  const CouponDetailsScreen({super.key, required this.couponId, this.initial});
  @override
  State<CouponDetailsScreen> createState() => _CouponDetailsScreenState();
}

class _CouponDetailsScreenState extends State<CouponDetailsScreen> {
  final api = PlatformApi();
  final _qrKey = GlobalKey();
  CouponSummary? coupon;
  bool loading = true;
  String? error;
  String? userSub = AppEnvironmentConfig.allowsMockData ? 'preview-user' : null;
  String? actionMessage;
  bool claiming = false;
  bool removing = false;

  @override
  void initState() {
    super.initState();
    coupon = widget.initial;
    unawaited(load());
    currentUserSub().then((sub) {
      if (mounted) setState(() => userSub = sub);
    });
  }

  Future<void> load() async {
    setState(() {
      loading = coupon == null;
      error = null;
    });
    try {
      final raw = await api.get('/coupons/${widget.couponId}');
      if (!mounted) return;
      setState(() {
        coupon = CouponSummary.fromJson(Map<String, dynamic>.from(raw as Map));
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        if (coupon == null) error = '$e';
      });
    }
  }

  Future<void> _claim() async {
    if (claiming || coupon == null) return;
    if (coupon!.uiState != CouponUiState.available) return;
    setState(() => claiming = true);
    try {
      await api.post('/coupons/${widget.couponId}/claim');
      if (!mounted) return;
      setState(() {
        claiming = false;
        coupon = coupon!.copyWith(
          claimed: true,
          claimStatus: 'CLAIMED',
          claimedAt: DateTime.now(),
        );
        actionMessage = AppStrings.of(context).couponsSavedState;
      });
      await load();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        claiming = false;
        actionMessage = AppStrings.of(context).couponsSaveFailed;
      });
    }
  }

  Future<void> _remove() async {
    if (removing || coupon == null) return;
    final strings = AppStrings.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: strings.couponsRemoveConfirmTitle,
      body: strings.couponsRemoveConfirmBody,
      confirmLabel: strings.couponsRemoveAction,
      isDestructive: true,
    );
    if (confirmed != true || !mounted) return;
    setState(() => removing = true);
    try {
      await api.delete('/coupons/${widget.couponId}/claim');
      if (!mounted) return;
      Navigator.maybePop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        removing = false;
        actionMessage = '$e';
      });
    }
  }

  Future<void> _share(Rect origin) async {
    final c = coupon;
    if (c == null) return;
    await shareCouponSummary(
      couponId: c.id,
      title: c.offerTitle,
      businessName: c.businessName,
      discountLabel: c.valueLabel,
      code: c.code,
      expiresAt: c.expiresAt,
      sharePositionOrigin: origin,
    );
  }

  Future<void> _openBusiness() async {
    final id = coupon?.businessId;
    if (id == null || id.isEmpty) return;
    try {
      final business = await DiscoveryRepositories.current.findBusinessById(id);
      if (!mounted || business == null) return;
      await Navigator.push(context, BusinessNavigation.detailRoute(business));
    } catch (e) {
      if (mounted) setState(() => actionMessage = '$e');
    }
  }

  Future<void> _showQr() async {
    final payload = coupon?.redemptionQrPayload(userSub);
    if (payload == null) return;
    if (!mounted) return;
    final strings = AppStrings.of(context);
    final name = coupon?.businessName?.trim().isNotEmpty == true
        ? coupon!.businessName!.trim()
        : strings.couponsBusinessFallback;
    await showCouponQrOverlay(
      context,
      qrPayload: payload,
      code: coupon?.code,
      businessName: name,
    );
  }

  BookingCalendarEvent _couponCalendarEvent(CouponSummary c) {
    final strings = AppStrings.of(context);
    final business = c.businessName?.trim().isNotEmpty == true
        ? c.businessName!.trim()
        : strings.couponsBusinessFallback;
    final ends = c.expiresAt.toUtc();
    final starts = ends.subtract(const Duration(hours: 1));
    return BookingCalendarEvent(
      title: 'Ateno · $business · ${c.offerTitle}',
      description:
          '${strings.couponsCodeLabel}: ${c.code ?? c.id}\n'
          '${strings.couponsValidUntil(BookingPresentation.formatDateLong(c.expiresAt))}',
      location: business,
      startsAt: starts,
      endsAt: ends,
      uid: 'ateno-coupon-${c.id}@ateno.china',
    );
  }

  Future<void> _pickCouponCalendar(Rect anchor) async {
    final c = coupon;
    if (c == null) return;
    final choice = await showBookingCalendarMenu(context, anchor: anchor);
    if (!mounted || choice == null) return;
    final strings = AppStrings.of(context);
    final event = _couponCalendarEvent(c);
    try {
      switch (choice) {
        case BookingCalendarChoice.apple:
          final saved = await BookingCalendarService.instance
              .addToAppleCalendar(event, sharePositionOrigin: anchor);
          if (!mounted || !saved) return;
          setState(() => actionMessage = strings.bookingCalendarOpened);
        case BookingCalendarChoice.google:
          await BookingCalendarService.instance.addToGoogleCalendar(event);
          if (!mounted) return;
          setState(() => actionMessage = strings.bookingCalendarOpened);
        case BookingCalendarChoice.outlook:
          await BookingCalendarService.instance.addToOutlookCalendar(event);
          if (!mounted) return;
          setState(() => actionMessage = strings.bookingCalendarOpened);
      }
    } catch (e) {
      if (mounted) setState(() => actionMessage = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final c = coupon;
    final qrPayload = c?.redemptionQrPayload(userSub);
    // Sticky only for unsaved coupons — QR is already visible when redeemable.
    final showSticky = c != null && c.uiState == CouponUiState.available;
    final stickyLabel = claiming
        ? strings.couponsSaving
        : strings.couponsSaveAction;

    return ColoredBox(
      color: theme.background,
      child: SafeArea(
        child: Column(
          children: [
            AppNavHeader(
              title: strings.couponsDetailTitle,
              trailing: [
                if (c != null && c.uiState == CouponUiState.saved)
                  Builder(
                    builder: (buttonContext) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () =>
                          unawaited(_share(shareOriginFor(buttonContext))),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: HugeIcon(
                          icon: HugeIcons.strokeRoundedShare01,
                          size: 22,
                          color: theme.textPrimary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Expanded(
              child: loading && c == null
                  ? const CouponsLoadingState()
                  : error != null && c == null
                  ? CouponsErrorState(onRetry: load)
                  : c == null
                  ? CouponsErrorState(onRetry: load)
                  : Stack(
                      children: [
                        ListView(
                          padding: EdgeInsets.fromLTRB(
                            16,
                            8,
                            16,
                            showSticky
                                ? CouponStickyAction.scrollBottomPadding(
                                    context,
                                    hasMessage:
                                        actionMessage != null &&
                                        actionMessage!.isNotEmpty,
                                  )
                                : 24,
                          ),
                          children: [
                            CouponPassCard(coupon: c),
                            const SizedBox(height: 14),
                            KeyedSubtree(
                              key: _qrKey,
                              child: CouponQrSection(
                                coupon: c,
                                qrPayload: qrPayload,
                                businessName: c.businessName,
                                onCopyCode: c.code == null
                                    ? null
                                    : () async {
                                        await Clipboard.setData(
                                          ClipboardData(text: c.code!),
                                        );
                                        if (!mounted) return;
                                        setState(
                                          () => actionMessage =
                                              strings.bookingCodeCopied,
                                        );
                                      },
                                onEnlarge: qrPayload == null
                                    ? null
                                    : () => unawaited(_showQr()),
                              ),
                            ),
                            if (c.uiState == CouponUiState.saved) ...[
                              const SizedBox(height: 14),
                              CouponActionsSection(
                                showAppleWallet:
                                    WalletPassService.isAppleWalletPlatform,
                                showGoogleWallet:
                                    WalletPassService.isGoogleWalletPlatform,
                                showCalendar: true,
                                onAppleWallet: () async {
                                  final outcome = await WalletPassService
                                      .instance
                                      .addCouponToAppleWallet(c.id);
                                  if (!mounted) return;
                                  setState(
                                    () => actionMessage = outcome.message,
                                  );
                                },
                                onGoogleWallet: () async {
                                  final outcome = await WalletPassService
                                      .instance
                                      .addCouponToGoogleWallet(c.id);
                                  if (!mounted) return;
                                  setState(
                                    () => actionMessage = outcome.message,
                                  );
                                },
                                onCalendar: (origin) =>
                                    unawaited(_pickCouponCalendar(origin)),
                              ),
                            ],
                            const SizedBox(height: 14),
                            CouponTermsSection(coupon: c),
                            const SizedBox(height: 14),
                            CouponBusinessSection(
                              coupon: c,
                              onOpen: () => unawaited(_openBusiness()),
                            ),
                            const SizedBox(height: 14),
                            CouponStatusTimeline(coupon: c),
                            if (c.uiState == CouponUiState.saved) ...[
                              const SizedBox(height: 14),
                              LiquidGlassButton(
                                label: strings.couponsRemoveAction,
                                onTap: removing
                                    ? null
                                    : () => unawaited(_remove()),
                              ),
                            ],
                            if (actionMessage != null &&
                                actionMessage!.isNotEmpty &&
                                !showSticky) ...[
                              const SizedBox(height: 12),
                              Text(actionMessage!, style: theme.text.caption),
                            ],
                          ],
                        ),
                        if (showSticky)
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: CouponStickyAction(
                              label: stickyLabel,
                              message: actionMessage,
                              onTap: () => unawaited(_claim()),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
