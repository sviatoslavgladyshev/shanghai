import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../core/config/app_environment.dart';
import '../../core/theme/theme.dart';
import '../../data/platform/platform_api.dart';
import '../../l10n/app_strings.dart';
import '../../services/booking_calendar.dart';
import '../../services/wallet_pass_service.dart';
import '../../ui/widgets/misc/nav_header.dart';
import '../../ui/widgets/modals/confirm_dialog.dart';
import 'booking_detail_ui.dart';
import 'booking_manage_screens.dart';
import 'booking_ui.dart';
import 'liquid_platform_ui.dart';
import 'messaging_ui.dart' show AppGlassMoreButton;
import 'platform_error_widgets.dart';
import 'platform_route.dart';

class BookingDetailScreen extends StatefulWidget {
  final String id;
  final bool justCreated;
  const BookingDetailScreen(this.id, {super.key, this.justCreated = false});
  @override
  State<BookingDetailScreen> createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends State<BookingDetailScreen> {
  final api = PlatformApi();
  dynamic booking;
  bool loading = true;
  String? error;
  String? actionMessage;
  bool walletBusy = false;
  bool walletAdded = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({bool quiet = false}) async {
    if (!quiet && mounted) setState(() => loading = true);
    try {
      booking = await api.get('/bookings/${widget.id}');
      error = null;
    } catch (e) {
      error = '$e';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _forceRefresh() async {
    await load(quiet: true);
  }

  Widget _buildPullToRefreshIndicator(
    BuildContext context,
    RefreshIndicatorMode refreshState,
    double pulledExtent,
    double refreshTriggerPullDistance,
    double refreshIndicatorExtent,
  ) {
    final theme = context.appTheme;
    final isSpinning =
        refreshState == RefreshIndicatorMode.armed ||
        refreshState == RefreshIndicatorMode.refresh;
    final dragProgress = (pulledExtent / refreshTriggerPullDistance).clamp(
      0.0,
      1.0,
    );
    return SizedBox(
      height: pulledExtent,
      child: Center(
        child: Opacity(
          opacity: dragProgress,
          child: GlassProgressIndicator.circular(
            useOwnLayer: true,
            size: 26,
            strokeWidth: 2.2,
            value: isSpinning ? null : dragProgress,
            color: theme.primary,
          ),
        ),
      ),
    );
  }

  BookingCalendarEvent get _calendarEvent {
    final map = Map<String, dynamic>.from(booking as Map);
    return BookingCalendarEvent.fromBooking(
      map,
      businessName: (map['business_name'] ?? 'Ateno').toString(),
    );
  }

  Future<String?> _serverIcs() async {
    try {
      final bytes = await api.getBytes('/bookings/${widget.id}/calendar.ics');
      if (bytes.isEmpty) return null;
      return utf8.decode(bytes);
    } catch (_) {
      return null;
    }
  }

  Future<void> _pickCalendar(Rect anchor) async {
    final choice = await showBookingCalendarMenu(context, anchor: anchor);
    if (!mounted || choice == null || booking is! Map) return;
    final origin = anchor;
    final strings = AppStrings.of(context);
    try {
      switch (choice) {
        case BookingCalendarChoice.apple:
          final ics = await _serverIcs();
          final saved = await BookingCalendarService.instance
              .addToAppleCalendar(
                _calendarEvent,
                sharePositionOrigin: origin,
                serverIcs: ics,
              );
          if (!mounted || !saved) return;
          setState(() => actionMessage = strings.bookingCalendarOpened);
        case BookingCalendarChoice.google:
          await BookingCalendarService.instance.addToGoogleCalendar(
            _calendarEvent,
          );
          if (!mounted) return;
          setState(() => actionMessage = strings.bookingCalendarOpened);
        case BookingCalendarChoice.outlook:
          await BookingCalendarService.instance.addToOutlookCalendar(
            _calendarEvent,
          );
          if (!mounted) return;
          setState(() => actionMessage = strings.bookingCalendarOpened);
      }
    } catch (e) {
      if (mounted) setState(() => actionMessage = '$e');
    }
  }

  Future<void> _addWallet() async {
    setState(() => walletBusy = true);
    try {
      final outcome = WalletPassService.isGoogleWalletPlatform
          ? await WalletPassService.instance.addBookingToGoogleWallet(widget.id)
          : await WalletPassService.instance.addBookingToAppleWallet(widget.id);
      if (!mounted) return;
      setState(() {
        walletBusy = false;
        walletAdded = outcome.isConfirmedInWallet;
        actionMessage = outcome.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        walletBusy = false;
        actionMessage = '$e';
      });
    }
  }

  Future<void> cancel() async {
    final strings = AppStrings.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: strings.bookingCancelTitle,
      body: strings.bookingCancelBody,
      confirmLabel: strings.bookingCancelConfirm,
      isDestructive: true,
    );
    if (confirmed != true || !mounted) return;
    try {
      await api.post(
        '/bookings/${widget.id}/cancel',
        body: {'reason': 'Отменено клиентом'},
      );
      if (!mounted) return;
      setState(() {
        actionMessage = strings.bookingCancelled;
      });
      await load(quiet: true);
    } catch (e) {
      if (mounted) setState(() => actionMessage = '$e');
    }
  }

  Future<void> reschedule() async {
    if (booking is! Map) return;
    final map = Map<String, dynamic>.from(booking as Map);
    final changed = await Navigator.of(context).push<bool>(
      platformRoute(
        BookingRescheduleScreen(bookingId: widget.id, booking: map),
      ),
    );
    if (!mounted || changed != true) return;
    final strings = AppStrings.of(context);
    setState(() => actionMessage = strings.bookingRescheduled);
    await load(quiet: true);
  }

  Future<void> waitlist() async {
    if (booking is! Map) return;
    final map = Map<String, dynamic>.from(booking as Map);
    final joined = await Navigator.of(context).push<bool>(
      platformRoute(BookingWaitlistScreen(bookingId: widget.id, booking: map)),
    );
    if (!mounted || joined != true) return;
    final strings = AppStrings.of(context);
    setState(() => actionMessage = strings.bookingWaitlistJoined);
  }

  Future<void> _onOverflow(Offset anchor, {required bool canManage}) async {
    final action = await showBookingOverflowMenu(
      context,
      anchor: anchor,
      canManage: canManage,
    );
    if (!mounted || action == null || booking is! Map) return;
    final map = Map<String, dynamic>.from(booking as Map);
    final code = map['confirmation_code']?.toString() ?? '';
    final qrPayload = 'ateno:booking:$code';
    final origin = Rect.fromCenter(center: anchor, width: 44, height: 44);
    final strings = AppStrings.of(context);

    switch (action) {
      case BookingOverflowAction.refresh:
        await _forceRefresh();
      case BookingOverflowAction.copyCode:
        await copyBookingCode(code);
        if (!mounted) return;
        setState(() => actionMessage = strings.bookingCodeCopied);
      case BookingOverflowAction.saveQr:
        await saveBookingQrImage(
          qrPayload: qrPayload,
          fileStem: code.isEmpty ? 'booking' : code,
          sharePositionOrigin: origin,
        );
        if (!mounted) return;
        setState(() => actionMessage = strings.bookingQrSaved);
      case BookingOverflowAction.manage:
        final manage = await showBookingManageSheet(context);
        if (!mounted || manage == null) return;
        switch (manage) {
          case BookingManageAction.reschedule:
            await reschedule();
          case BookingManageAction.waitlist:
            await waitlist();
          case BookingManageAction.cancel:
            await cancel();
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final map = booking is Map
        ? Map<String, dynamic>.from(booking as Map)
        : <String, dynamic>{};
    final startsAt = map['starts_at'] == null
        ? null
        : DateTime.tryParse(map['starts_at'].toString());
    final endsAt = map['ends_at'] == null
        ? null
        : DateTime.tryParse(map['ends_at'].toString());
    final createdAt = map['created_at'] == null
        ? null
        : DateTime.tryParse(map['created_at'].toString());
    final status = map['status']?.toString() ?? '';
    final code = map['confirmation_code']?.toString() ?? '';
    final businessName = BookingPresentation.businessTitle(
      businessName: map['business_name']?.toString(),
      confirmationCode: code,
    );
    final chinese = BookingPresentation.chineseName(map);
    final partySize = int.tryParse(map['party_size']?.toString() ?? '') ?? 0;
    final qrPayload = 'ateno:booking:$code';
    final history = (map['history'] as List?) ?? const [];
    final timeline = buildBookingTimeline(
      status: status,
      history: history,
      strings: strings,
      createdAt: createdAt,
      startsAt: startsAt,
    );
    final walletAvailable =
        WalletPassService.isWalletPlatform ||
        AppEnvironmentConfig.allowsMockData;
    final canManage = ['PENDING', 'CONFIRMED'].contains(status.toUpperCase());

    return ColoredBox(
      color: theme.background,
      child: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                AppNavHeader(
                  title: widget.justCreated
                      ? strings.bookingCreatedTitle
                      : strings.bookingDetailTitle,
                  trailing: [
                    if (!loading && error == null) ...[
                      const SizedBox(width: 8),
                      AppGlassMoreButton(
                        semanticLabel: strings.bookingMoreMenu,
                        onTapAt: (anchor) =>
                            _onOverflow(anchor, canManage: canManage),
                      ),
                    ],
                  ],
                ),
                Expanded(
                  child: loading
                      ? const BookingSkeletonList()
                      : error != null
                      ? platformErrorWidget(
                          context,
                          strings.bookingLoadError,
                          () {
                            setState(() => loading = true);
                            load();
                          },
                        )
                      : CustomScrollView(
                          physics: const BouncingScrollPhysics(
                            parent: AlwaysScrollableScrollPhysics(),
                          ),
                          slivers: [
                            CupertinoSliverRefreshControl(
                              onRefresh: _forceRefresh,
                              builder: _buildPullToRefreshIndicator,
                            ),
                            SliverPadding(
                              padding: EdgeInsets.fromLTRB(
                                16,
                                10,
                                16,
                                BookingStickyFooter.scrollBottomPadding(
                                  context,
                                  hasMessage:
                                      actionMessage != null &&
                                      actionMessage!.isNotEmpty,
                                ),
                              ),
                              sliver: SliverList(
                                delegate: SliverChildListDelegate([
                                  if (widget.justCreated) ...[
                                    LiquidGlassCard(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            strings.bookingCreatedBannerTitle,
                                            style: theme.text.title,
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            strings.bookingCreatedBannerBody,
                                            style: theme.text.body,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                  ],
                                  BookingHeroCard(
                                    businessName: businessName,
                                    chineseName: chinese,
                                    status: status,
                                    startsAt: startsAt,
                                    partySize: partySize,
                                    confirmationCode: code,
                                  ),
                                  const SizedBox(height: 14),
                                  BookingQRCard(
                                    qrPayload: qrPayload,
                                    confirmationCode: code,
                                    expiresLabel: endsAt == null
                                        ? null
                                        : strings.bookingQrExpires(
                                            BookingPresentation.formatDateLong(
                                              endsAt,
                                            ),
                                          ),
                                    onCopy: () async {
                                      await copyBookingCode(code);
                                      if (!mounted) return;
                                      setState(
                                        () => actionMessage =
                                            strings.bookingCodeCopied,
                                      );
                                    },
                                    onSaveImage: (origin) async {
                                      await saveBookingQrImage(
                                        qrPayload: qrPayload,
                                        fileStem: code.isEmpty
                                            ? 'booking'
                                            : code,
                                        sharePositionOrigin: origin,
                                      );
                                      if (!mounted) return;
                                      setState(
                                        () => actionMessage =
                                            strings.bookingQrSaved,
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 18),
                                  BookingTimeline(entries: timeline),
                                ]),
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
          if (!loading && error == null)
            Align(
              alignment: Alignment.bottomCenter,
              child: BookingStickyFooter(
                walletAvailable: walletAvailable,
                walletBusy: walletBusy,
                walletAdded: walletAdded,
                onWallet: _addWallet,
                onCalendar: _pickCalendar,
                onShare: (origin) => shareBookingSummary(
                  bookingId: widget.id,
                  businessName: businessName,
                  code: code,
                  startsAt: startsAt,
                  partySize: partySize,
                  sharePositionOrigin: origin,
                ),
                message: actionMessage,
              ),
            ),
        ],
      ),
    );
  }
}
