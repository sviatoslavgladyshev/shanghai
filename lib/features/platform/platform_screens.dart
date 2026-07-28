import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/auth/cognito_auth_service.dart';
import '../../core/config/app_environment.dart';
import '../../core/theme/theme.dart';
import '../../data/discovery/discovery_repository.dart';
import '../../data/platform/platform_api.dart';
import '../../data/platform/platform_models.dart';
import '../../features/discovery/discovery_screens.dart'
    show BusinessDetailScreen, BusinessMapScreen;
import '../../features/discovery/user_location.dart';
import '../../l10n/app_strings.dart';
import '../../services/booking_calendar.dart';
import '../../services/conversation_unread_service.dart';
import '../../services/message_draft_store.dart';
import '../../services/push_notification_service.dart';
import '../../services/wallet_pass_service.dart';
import '../../ui/screens/shared/main_tab_controller.dart';
import '../../ui/widgets/buttons/back_button.dart';
import '../../ui/widgets/misc/nav_header.dart';
import '../../ui/widgets/misc/slide_route.dart';
import '../../ui/widgets/modals/confirm_dialog.dart';
import 'booking_detail_ui.dart';
import 'booking_manage_screens.dart';
import 'booking_ui.dart';
import 'coupon_ui.dart';
import 'liquid_platform_ui.dart';
import 'messaging_sheets.dart';
import 'messaging_ui.dart';

PageRoute<T> platformRoute<T>(Widget page) => SlideRoute<T>(page: page);

Future<String?> currentUserSub() async {
  final token = await CognitoAuthService.instance.accessToken();
  if (token != null) {
    final parts = token.split('.');
    if (parts.length >= 2) {
      try {
        final normalized = base64Url.normalize(parts[1]);
        final payload = jsonDecode(utf8.decode(base64Url.decode(normalized)));
        if (payload is Map && payload['sub'] != null) {
          return payload['sub'].toString();
        }
      } catch (_) {}
    }
  }
  return AppEnvironmentConfig.allowsMockData ? 'preview-user' : null;
}

class _Page extends StatelessWidget {
  final String title;
  final Widget child;
  const _Page(this.title, this.child);
  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    return ColoredBox(
      color: t.background,
      child: SafeArea(
        child: Column(
          children: [
            AppNavHeader(title: title),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

class PlatformHubScreen extends StatefulWidget {
  const PlatformHubScreen({super.key});

  @override
  State<PlatformHubScreen> createState() => _PlatformHubScreenState();
}

class _PlatformHubScreenState extends State<PlatformHubScreen> {
  bool _authInProgress = false;
  String? _authError;

  Future<void> _checkSession() async {
    if (_authInProgress) return;
    setState(() {
      _authInProgress = true;
      _authError = null;
    });

    try {
      await CognitoAuthService.instance.verifyCurrentUser();
      await PushNotificationService.instance.registerCurrentToken();
      if (!mounted) return;
      setState(() => _authInProgress = false);
    } on PlatformApiException catch (error) {
      if (error.status == 401 || error.status == 403) {
        await CognitoAuthService.instance.signOut();
      }
      if (!mounted) return;
      setState(() {
        _authInProgress = false;
        _authError = _mapPlatformAuthError(error);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _authInProgress = false;
        _authError =
            'Не удалось завершить вход через Cognito. Проверьте настройки и повторите попытку.\n\n$error';
      });
    }
  }

  String _mapPlatformAuthError(PlatformApiException error) {
    switch (error.code) {
      case 'AUTH_REQUIRED':
      case 'INVALID_ACCESS_TOKEN':
        return 'Токен Cognito недействителен. Войдите снова.';
      case 'COGNITO_NOT_CONFIGURED':
        return 'Cognito не настроен на сервере для mobile flow.';
      case 'COGNITO_USER_NOT_FOUND':
        return 'Аккаунт Cognito не найден. Создайте его через Hosted UI.';
      default:
        return 'Вход выполнен, но профиль не подтвердился: ${error.message}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final items = [
      (
        'Бронирования',
        HugeIcons.strokeRoundedCalendar01,
        const MyBookingsScreen(),
      ),
      ('Купоны', HugeIcons.strokeRoundedCoupon01, const CouponWalletScreen()),
      (
        'Найти купоны',
        HugeIcons.strokeRoundedDiscoverCircle,
        const CouponDiscoveryScreen(),
      ),
      (
        'Сообщения',
        HugeIcons.strokeRoundedMessageMultiple01,
        const ConversationsScreen(),
      ),
      (
        'Уведомления',
        HugeIcons.strokeRoundedNotification01,
        const NotificationCenterScreen(),
      ),
    ];
    return _Page(
      'Мой Ateno',
      ListView(
        padding: const EdgeInsets.all(16),
        children: [
          LiquidGlassPermissionPrompt(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('AWS Cognito', style: t.text.title),
                const SizedBox(height: 6),
                Text(
                  'Безопасный вход для бронирований, купонов и сообщений.',
                  style: t.text.caption,
                ),
                const SizedBox(height: 12),
                LiquidGlassButton(
                  label: _authInProgress
                      ? 'Проверяем сессию Cognito...'
                      : 'Проверить текущую сессию',
                  onTap: _authInProgress ? null : _checkSession,
                ),
                const SizedBox(height: 10),
                LiquidGlassButton(
                  label: 'Выйти из аккаунта',
                  onTap: _authInProgress
                      ? null
                      : () => CognitoAuthService.instance.signOut(),
                ),
                if (_authError != null) ...[
                  const SizedBox(height: 10),
                  Text(_authError!, style: t.text.caption),
                ],
                if (_authError == null) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Авторизация выполняется через форму внутри приложения.',
                    style: t.text.caption,
                  ),
                ],
              ],
            ),
          ),
          ...items.map(
            (x) => GestureDetector(
              onTap: () => Navigator.push(context, platformRoute(x.$3)),
              child: LiquidGlassCard(
                child: Row(
                  children: [
                    HugeIcon(icon: x.$2, color: t.accent),
                    const SizedBox(width: 14),
                    Expanded(child: Text(x.$1, style: t.text.title)),
                    HugeIcon(
                      icon: HugeIcons.strokeRoundedArrowRight01,
                      color: t.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key});
  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  final api = PlatformApi();
  late Future<List<BookingSummary>> future;
  @override
  void initState() {
    super.initState();
    future = load();
  }

  Future<List<BookingSummary>> load() async =>
      ((await api.get('/bookings/me')) as List)
          .map((e) => BookingSummary.fromJson(Map<String, dynamic>.from(e)))
          .toList();

  Future<void> _openDetail(String id) async {
    await Navigator.push(context, platformRoute(BookingDetailScreen(id)));
  }

  Future<void> _openDirections(BookingSummary booking) async {
    final businessId = booking.businessId;
    if (businessId == null || businessId.isEmpty) return;
    final business = await DiscoveryRepositories.current.findBusinessById(
      businessId,
    );
    if (!mounted || business == null) return;
    await Navigator.push(
      context,
      platformRoute(BusinessMapScreen(business: business)),
    );
  }

  Future<void> _openMessage(BookingSummary booking) async {
    final businessId = booking.businessId;
    if (businessId == null || businessId.isEmpty) return;
    await Navigator.push(
      context,
      platformRoute(
        StartConversationScreen(
          businessId: businessId,
          businessName: booking.businessName,
        ),
      ),
    );
  }

  void _explorePlaces() {
    Navigator.maybePop(context);
    MainTabController.selectTab(MainTabController.places);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return ColoredBox(
      color: theme.background,
      child: SafeArea(
        child: Column(
          children: [
            AppNavHeader(title: 'Бронирования'),
            Expanded(
              child: FutureBuilder(
                future: future,
                builder: (context, s) {
                  if (s.hasError) {
                    return _error(
                      context,
                      'Не удалось загрузить бронирования',
                      () => setState(() {
                        future = load();
                      }),
                    );
                  }
                  if (!s.hasData) return const BookingSkeletonList();
                  final data = s.data!;
                  if (data.isEmpty) {
                    return _unavailableFeature(
                      context,
                      icon: HugeIcons.strokeRoundedCalendar01,
                      title: 'Бронирований пока нет',
                      body:
                          'Когда вы запишетесь в заведение, подтверждения и QR появятся здесь.',
                      primaryLabel: 'Смотреть места',
                      onPrimary: _explorePlaces,
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                    itemCount: data.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 14),
                    itemBuilder: (context, index) {
                      final b = data[index];
                      return BookingPassCard(
                        key: ValueKey('booking-card-${b.id}'),
                        booking: b,
                        onOpen: () => _openDetail(b.id),
                        onShowQr: () => _openDetail(b.id),
                        onDirections: b.businessId == null
                            ? null
                            : () => _openDirections(b),
                        onMessage: b.businessId == null
                            ? null
                            : () => _openMessage(b),
                      );
                    },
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
                      ? _error(context, strings.bookingLoadError, () {
                          setState(() => loading = true);
                          load();
                        })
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
    return _Page(title, _buildBody(context, strings));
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
    return _Page(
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
            return _unavailableFeature(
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
      await Navigator.push(
        context,
        platformRoute(BusinessDetailScreen(business: business)),
      );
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

class ConversationsScreen extends StatefulWidget {
  final String? businessId;
  final String? businessName;
  final bool embedded;
  const ConversationsScreen({
    super.key,
    this.businessId,
    this.businessName,
    this.embedded = false,
  });
  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  final api = PlatformApi();
  late Future<List<ConversationSummary>> future;
  List<ConversationSummary>? _cached;
  Timer? poller;
  bool _openedForBusiness = false;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    future = load();
    poller = Timer.periodic(const Duration(seconds: 8), (_) {
      if (!mounted || _refreshing) return;
      unawaited(_softRefresh());
    });
    if (widget.businessId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openExistingOrCompose();
      });
    }
  }

  @override
  void dispose() {
    poller?.cancel();
    super.dispose();
  }

  Future<List<ConversationSummary>> load() async {
    final items = ((await api.get('/conversations')) as List)
        .map((e) => ConversationSummary.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    items.sort((a, b) {
      final aAt = a.lastMessageAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bAt = b.lastMessageAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bAt.compareTo(aAt);
    });
    _cached = items;
    ConversationUnreadService.instance.applyConversations(items);
    return items;
  }

  Future<void> _softRefresh() async {
    try {
      final items = await load();
      if (!mounted) return;
      setState(() {
        future = Future.value(items);
      });
    } catch (_) {
      // Keep cached list visible during transient poll failures.
    }
  }

  Future<void> _pullRefresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      final items = await load();
      if (!mounted) return;
      setState(() {
        future = Future.value(items);
      });
    } catch (e) {
      if (!mounted) return;
      // Keep an empty cache from masking the error on retry.
      if (_cached == null || _cached!.isEmpty) {
        _cached = null;
      }
      setState(() {
        future = Future.error(e);
      });
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  void _explorePlaces() {
    MainTabController.selectTab(MainTabController.places);
  }

  Future<void> _openExistingOrCompose() async {
    if (_openedForBusiness) return;
    _openedForBusiness = true;
    final businessId = widget.businessId;
    if (businessId == null) return;
    try {
      final items = await load();
      ConversationSummary? existing;
      for (final c in items) {
        if (c.businessId == businessId) {
          existing = c;
          break;
        }
      }
      if (!mounted) return;
      if (existing != null) {
        await Navigator.push(
          context,
          platformRoute(ConversationScreen(existing.id)),
        );
        if (mounted) await _softRefresh();
        return;
      }
    } catch (_) {
      // Fall through to compose when listing fails.
    }
    await _openCompose();
  }

  Future<void> _openCompose() async {
    final businessId = widget.businessId;
    if (businessId == null) return;
    final createdId = await Navigator.push<String>(
      context,
      platformRoute(
        StartConversationScreen(
          businessId: businessId,
          businessName: widget.businessName,
        ),
      ),
    );
    if (createdId != null && mounted) {
      await Navigator.push(
        context,
        platformRoute(ConversationScreen(createdId)),
      );
      if (mounted) await _softRefresh();
    }
  }

  Future<void> _openConversation(String id) async {
    await Navigator.push(context, platformRoute(ConversationScreen(id)));
    if (mounted) await _softRefresh();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final content = FutureBuilder<List<ConversationSummary>>(
      future: future,
      builder: (context, s) {
        final hasCached = _cached != null;
        final cachedEmpty = _cached != null && _cached!.isEmpty;

        if (s.hasError && (!hasCached || cachedEmpty)) {
          return _error(context, s.error, () => unawaited(_pullRefresh()));
        }

        if (_refreshing && (!hasCached || cachedEmpty)) {
          return const ConversationsSkeletonList();
        }

        if (!s.hasData && !hasCached) {
          return const ConversationsSkeletonList();
        }

        final items = s.hasData ? s.data! : _cached!;
        if (items.isEmpty) {
          return CustomScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              CupertinoSliverRefreshControl(onRefresh: _pullRefresh),
              SliverFillRemaining(
                hasScrollBody: false,
                child: ConversationsEmptyState(
                  title: strings.messagesEmptyTitle,
                  body: widget.businessId == null
                      ? strings.messagesEmptyBody
                      : strings.messagesEmptyCompose,
                  primaryLabel: widget.businessId == null
                      ? strings.messagesExplorePlaces
                      : 'Написать бизнесу',
                  onPrimary: widget.businessId == null
                      ? _explorePlaces
                      : _openCompose,
                  secondaryLabel: widget.businessId == null
                      ? strings.messagesRefresh
                      : null,
                  onSecondary: widget.businessId == null
                      ? () => unawaited(_pullRefresh())
                      : null,
                  refreshing: _refreshing,
                ),
              ),
            ],
          );
        }
        return CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            CupertinoSliverRefreshControl(onRefresh: _pullRefresh),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                16,
                widget.embedded ? 4 : 12,
                16,
                120,
              ),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  if (widget.embedded && index == 0) {
                    return const EncryptionInfoRow();
                  }
                  final c = items[widget.embedded ? index - 1 : index];
                  return ConversationListCard(
                    key: ValueKey(c.id),
                    conversation: c,
                    onTap: () => _openConversation(c.id),
                  );
                }, childCount: items.length + (widget.embedded ? 1 : 0)),
              ),
            ),
          ],
        );
      },
    );
    if (widget.embedded) return content;
    return _Page(strings.messages, content);
  }
}

class StartConversationScreen extends StatefulWidget {
  final String businessId;
  final String? businessName;
  const StartConversationScreen({
    super.key,
    required this.businessId,
    this.businessName,
  });
  @override
  State<StartConversationScreen> createState() =>
      _StartConversationScreenState();
}

class _StartConversationScreenState extends State<StartConversationScreen> {
  final api = PlatformApi();
  final controller = TextEditingController();
  final focusNode = FocusNode();
  bool sending = false;
  bool _draftLoaded = false;
  String? error;
  Timer? draftSaver;

  @override
  void initState() {
    super.initState();
    controller.addListener(_scheduleDraftSave);
    _restoreDraft();
  }

  @override
  void dispose() {
    draftSaver?.cancel();
    controller.removeListener(_scheduleDraftSave);
    unawaited(
      MessageDraftStore.instance.saveCompose(
        widget.businessId,
        controller.text,
      ),
    );
    controller.dispose();
    focusNode.dispose();
    super.dispose();
  }

  void _scheduleDraftSave() {
    if (!_draftLoaded) return;
    draftSaver?.cancel();
    draftSaver = Timer(const Duration(milliseconds: 350), () {
      unawaited(
        MessageDraftStore.instance.saveCompose(
          widget.businessId,
          controller.text,
        ),
      );
    });
  }

  Future<void> _restoreDraft() async {
    final draft = await MessageDraftStore.instance.loadCompose(
      widget.businessId,
    );
    if (!mounted) return;
    if (draft.isNotEmpty && controller.text.isEmpty) {
      controller.text = draft;
      controller.selection = TextSelection.collapsed(offset: draft.length);
    }
    _draftLoaded = true;
  }

  Future<void> send() async {
    final message = controller.text.trim();
    if (message.isEmpty || sending) return;
    setState(() {
      sending = true;
      error = null;
    });
    try {
      final created = await api.post(
        '/conversations',
        body: {
          'businessId': widget.businessId,
          'message': message,
          'clientMessageId':
              'c-${DateTime.now().millisecondsSinceEpoch}-${Random().nextInt(999999)}',
          'category': 'GENERAL_INQUIRY',
          if (widget.businessName != null) 'subject': widget.businessName,
        },
      );
      final id = created is Map ? created['id']?.toString() : null;
      if (id == null) throw Exception('Conversation was not created.');
      await MessageDraftStore.instance.clearCompose(widget.businessId);
      if (mounted) Navigator.pop(context, id);
    } catch (e) {
      if (mounted) {
        setState(() {
          sending = false;
          error = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => _Page(
    widget.businessName == null
        ? 'Написать бизнесу'
        : 'Написать бизнесу: ${widget.businessName}',
    ListView(
      padding: const EdgeInsets.all(16),
      children: [
        LiquidGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Первое сообщение', style: context.appTheme.text.caption),
              const SizedBox(height: 10),
              EditableText(
                controller: controller,
                focusNode: focusNode,
                style: context.appTheme.text.body,
                cursorColor: context.appTheme.accent,
                backgroundCursorColor: context.appTheme.border,
                maxLines: 6,
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(error!, style: context.appTheme.text.caption),
              ],
              const SizedBox(height: 14),
              LiquidGlassButton(
                label: sending ? 'Отправка…' : 'Отправить',
                onTap: sending ? null : send,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class ConversationScreen extends StatefulWidget {
  final String id;
  const ConversationScreen(this.id, {super.key});
  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  final api = PlatformApi(), controller = TextEditingController();
  final focusNode = FocusNode();
  final recorder = AudioRecorder();
  List<dynamic> messages = [];
  final List<_PendingAttachment> pending = [];
  bool loading = true;
  bool sending = false;
  bool recording = false;
  bool _draftLoaded = false;
  String? error;
  String? editingMessageId;
  bool peerOnline = false;
  DateTime? peerLastSeenAt;
  DateTime? peerLastReadAt;
  Timer? poller;
  Timer? draftSaver;
  String title = 'Диалог';
  String? businessId;
  bool showAttachTray = false;
  bool openingBusiness = false;
  bool sharingLocation = false;

  @override
  void initState() {
    super.initState();
    controller.addListener(_onComposerChanged);
    controller.addListener(_scheduleDraftSave);
    _restoreDraft();
    load();
    poller = Timer.periodic(const Duration(seconds: 3), (_) {
      load(silent: true);
      unawaited(api.post('/presence/heartbeat').then((_) {}, onError: (_) {}));
    });
  }

  @override
  void dispose() {
    draftSaver?.cancel();
    controller.removeListener(_onComposerChanged);
    controller.removeListener(_scheduleDraftSave);
    unawaited(MessageDraftStore.instance.save(widget.id, controller.text));
    poller?.cancel();
    controller.dispose();
    focusNode.dispose();
    unawaited(recorder.dispose());
    super.dispose();
  }

  void _onComposerChanged() {
    if (mounted) setState(() {});
  }

  void _scheduleDraftSave() {
    if (!_draftLoaded || editingMessageId != null) return;
    draftSaver?.cancel();
    draftSaver = Timer(const Duration(milliseconds: 350), () {
      unawaited(MessageDraftStore.instance.save(widget.id, controller.text));
    });
  }

  Future<void> _restoreDraft() async {
    final draft = await MessageDraftStore.instance.load(widget.id);
    if (!mounted) return;
    if (draft.isNotEmpty && controller.text.isEmpty) {
      controller.text = draft;
      controller.selection = TextSelection.collapsed(offset: draft.length);
    }
    _draftLoaded = true;
  }

  Future<void> load({bool silent = false}) async {
    try {
      final results = await Future.wait([
        api.get('/conversations/${widget.id}/messages'),
        api.get('/conversations/${widget.id}'),
      ]);
      final raw = results[0];
      final conversation = results[1];
      final nextMessages = raw is List ? List<dynamic>.from(raw) : <dynamic>[];
      messages = nextMessages;
      if (conversation is Map) {
        title =
            (conversation['business_name'] ??
                    conversation['subject'] ??
                    'Диалог')
                .toString();
        businessId = (conversation['business_id'] ?? conversation['businessId'])
            ?.toString();
        peerOnline = conversation['peer_online'] == true;
        peerLastSeenAt = conversation['peer_last_seen_at'] == null
            ? null
            : DateTime.tryParse(conversation['peer_last_seen_at'].toString());
        peerLastReadAt = conversation['business_last_read_at'] == null
            ? null
            : DateTime.tryParse(
                conversation['business_last_read_at'].toString(),
              );
      }
      error = null;
      // Conversation is actively viewed — mark received messages read.
      await api.post('/conversations/${widget.id}/read');
      unawaited(ConversationUnreadService.instance.refresh());
    } catch (e) {
      if (!silent) error = '$e';
    }
    if (mounted) setState(() => loading = false);
  }

  String get presenceLabel {
    if (peerOnline) return 'в сети';
    if (peerLastSeenAt == null) return 'не в сети';
    final local = peerLastSeenAt!.toLocal();
    return 'был(а) в ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  Future<void> send() async {
    final text = controller.text.trim();
    if ((text.isEmpty && pending.isEmpty) || sending) return;
    setState(() => sending = true);
    try {
      if (editingMessageId != null) {
        await api.patch(
          '/conversations/${widget.id}/messages/$editingMessageId',
          body: {'body': text},
        );
        editingMessageId = null;
        controller.clear();
      } else {
        final attachmentIds = <String>[];
        String? messageType;
        for (final item in List<_PendingAttachment>.from(pending)) {
          final id = await _uploadBytes(
            bytes: item.bytes,
            fileName: item.fileName,
            mimeType: item.mimeType,
          );
          attachmentIds.add(id);
          messageType ??= item.messageType;
        }
        await api.post(
          '/conversations/${widget.id}/messages',
          body: {
            'body': text,
            'clientMessageId':
                'mobile-${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(9999)}',
            'attachmentIds': attachmentIds,
            'messageType': ?messageType,
          },
        );
        pending.clear();
        controller.clear();
        await MessageDraftStore.instance.clear(widget.id);
      }
      await load();
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<String> _uploadBytes({
    required List<int> bytes,
    required String fileName,
    required String mimeType,
  }) async {
    final result = await api.post(
      '/conversations/${widget.id}/attachments/presign',
      body: {
        'fileName': fileName,
        'mimeType': mimeType,
        'sizeBytes': bytes.length,
      },
    );
    final response = await http.put(
      Uri.parse(result['uploadUrl']),
      headers: {'content-type': mimeType},
      body: bytes,
    );
    if (response.statusCode >= 300) {
      throw StateError('Не удалось загрузить вложение.');
    }
    return result['attachmentId'].toString();
  }

  Future<void> attachImage() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 88,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    final mimeType = file.mimeType ?? 'image/jpeg';
    setState(() {
      pending.add(
        _PendingAttachment(
          bytes: bytes,
          fileName: file.name,
          mimeType: mimeType,
          messageType: 'IMAGE',
        ),
      );
    });
  }

  Future<void> attachVideo() async {
    final file = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    final mimeType = file.mimeType ?? 'video/mp4';
    setState(() {
      pending.add(
        _PendingAttachment(
          bytes: bytes,
          fileName: file.name,
          mimeType: mimeType,
          messageType: 'VIDEO',
        ),
      );
    });
  }

  Future<void> toggleVoice() async {
    if (recording) {
      final path = await recorder.stop();
      setState(() => recording = false);
      if (path == null) return;
      final bytes = await XFile(path).readAsBytes();
      setState(() {
        pending.add(
          _PendingAttachment(
            bytes: bytes,
            fileName: 'voice-${DateTime.now().millisecondsSinceEpoch}.m4a',
            mimeType: 'audio/mp4',
            messageType: 'VOICE',
          ),
        );
      });
      return;
    }
    if (!await recorder.hasPermission()) return;
    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/voice-${DateTime.now().millisecondsSinceEpoch}.m4a';
    await recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc),
      path: path,
    );
    setState(() => recording = true);
  }

  Future<void> report() async {
    await api.post(
      '/conversations/${widget.id}/report',
      body: {
        'reason': 'CUSTOMER_REPORT',
        'details': 'Отправлено пользователем из мобильного приложения',
      },
    );
  }

  void beginEdit(Map message) {
    if (message['deleted'] == true || message['deleted_at'] != null) return;
    setState(() {
      editingMessageId = message['id']?.toString();
      controller.text = (message['body'] ?? '').toString();
      focusNode.requestFocus();
    });
  }

  Future<void> deleteMessage(Map message) async {
    final id = message['id']?.toString();
    if (id == null) return;
    try {
      await api.delete('/conversations/${widget.id}/messages/$id');
      if (editingMessageId == id) {
        editingMessageId = null;
        controller.clear();
      }
      await load();
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  Future<void> shareLocation() async {
    if (sharingLocation || sending) return;
    setState(() => sharingLocation = true);
    final strings = AppStrings.of(context);
    try {
      final cached = UserLocation.instance.hasFix
          ? ManualLocationPick(
              lat: UserLocation.instance.latitude!,
              lng: UserLocation.instance.longitude!,
              label: strings.chatLocationMyLabel,
            )
          : null;
      // Open picker immediately — GPS runs inside the sheet (no silent wait).
      final pick = await showLocationPickerSheet(context, initial: cached);
      if (pick == null || !mounted) return;

      setState(() {
        sending = true;
        error = null;
      });
      try {
        final payload = jsonEncode({
          'lat': pick.lat,
          'lng': pick.lng,
          'accuracy': 0,
          'label': pick.label,
        });
        await api.post(
          '/conversations/${widget.id}/messages',
          body: {
            'body': payload,
            'clientMessageId':
                'mobile-loc-${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(9999)}',
            'attachmentIds': <String>[],
            'messageType': 'LOCATION',
          },
        );
        await load();
      } catch (e) {
        if (mounted) setState(() => error = '$e');
      } finally {
        if (mounted) setState(() => sending = false);
      }
    } finally {
      if (mounted) setState(() => sharingLocation = false);
    }
  }

  Future<void> _onMessageLongPress(
    Map message, {
    required Offset anchor,
  }) async {
    if (_isDeleted(message)) return;
    final mine = _isMine(message);
    final action = await showMessageContextMenu(
      context,
      anchor: anchor,
      canEditDelete: mine,
    );
    if (!mounted || action == null) return;
    switch (action) {
      case MessageContextAction.copy:
        final body = (message['body'] ?? '').toString();
        if (body.isNotEmpty) {
          await Clipboard.setData(ClipboardData(text: body));
        }
      case MessageContextAction.edit:
        beginEdit(message);
      case MessageContextAction.delete:
        await deleteMessage(message);
      case MessageContextAction.report:
        break;
      case MessageContextAction.businessInfo:
        break;
    }
  }

  bool _isMine(Map message) =>
      (message['sender_role']?.toString() ?? '') == 'CUSTOMER';

  bool _isDeleted(Map message) =>
      message['deleted'] == true || message['deleted_at'] != null;

  bool _isReadByPeer(Map message) {
    if (!_isMine(message) || peerLastReadAt == null) return false;
    final sent = DateTime.tryParse(message['sent_at']?.toString() ?? '');
    if (sent == null) return false;
    return !sent.isAfter(peerLastReadAt!);
  }

  String _formatTime(dynamic value) {
    final dt = DateTime.tryParse(value?.toString() ?? '');
    if (dt == null) return '';
    final local = dt.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  String _dateSeparatorLabel(DateTime local, AppStrings strings) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(local.year, local.month, local.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return strings.chatToday;
    if (diff == 1) return strings.chatYesterday;
    final dd = local.day.toString().padLeft(2, '0');
    final mm = local.month.toString().padLeft(2, '0');
    return '$dd.$mm.${local.year}';
  }

  DateTime? _messageDay(Map message) {
    final dt = DateTime.tryParse(message['sent_at']?.toString() ?? '');
    if (dt == null) return null;
    final local = dt.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  bool _sameSender(Map a, Map b) =>
      (a['sender_role']?.toString() ?? '') ==
      (b['sender_role']?.toString() ?? '');

  Map<String, dynamic>? _locationPayload(Map message) {
    if ((message['message_type']?.toString() ?? '') != 'LOCATION') return null;
    try {
      final parsed = jsonDecode((message['body'] ?? '').toString());
      if (parsed is Map) return Map<String, dynamic>.from(parsed);
    } catch (_) {}
    return null;
  }

  Future<void> _openLocation(Map<String, dynamic> location) async {
    final lat = location['lat'];
    final lng = location['lng'];
    if (lat == null || lng == null) return;
    final uri = Uri.parse(
      'https://uri.amap.com/marker?position=$lng,$lat&name=${Uri.encodeComponent((location['label'] ?? 'Геолокация').toString())}',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _showOverflowMenu(Offset anchor) async {
    final action = await showMessageContextMenu(
      context,
      anchor: anchor,
      canEditDelete: false,
      showReport: true,
      showBusinessInfo: businessId != null && businessId!.isNotEmpty,
    );
    if (!mounted || action == null) return;
    switch (action) {
      case MessageContextAction.report:
        await report();
      case MessageContextAction.businessInfo:
        await _openBusinessInfo();
      default:
        break;
    }
  }

  Future<void> _openBusinessInfo() async {
    final id = businessId;
    if (id == null || id.isEmpty || openingBusiness) return;
    setState(() => openingBusiness = true);
    try {
      final business = await DiscoveryRepositories.current.findBusinessById(id);
      if (!mounted) return;
      if (business == null) {
        setState(() => error = AppStrings.of(context).chatBusinessUnavailable);
        return;
      }
      final strings = AppStrings.of(context);
      await showBusinessInfoSheet(
        context,
        business: business,
        presenceLabel: peerOnline ? strings.chatOnline : presenceLabel,
        online: peerOnline,
        onOpenFullCard: (sheetContext) {
          Navigator.of(
            sheetContext,
          ).push(platformRoute(BusinessDetailScreen(business: business)));
        },
        onOpenRoute: (sheetContext) {
          Navigator.of(
            sheetContext,
          ).push(platformRoute(BusinessMapScreen(business: business)));
        },
        onOpenReviews: (sheetContext) {
          Navigator.of(
            sheetContext,
          ).push(platformRoute(BusinessDetailScreen(business: business)));
        },
        onSecurity: (sheetContext) {
          showEncryptionInfoSheet(sheetContext);
        },
        onReport: () {
          if (!mounted) return;
          report();
        },
      );
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => openingBusiness = false);
    }
  }

  Widget _attachmentPreview(Map attachment) {
    final mime = (attachment['mime_type'] ?? '').toString();
    final url = attachment['download_url']?.toString();
    final name = (attachment['file_name'] ?? 'файл').toString();
    if (mime.startsWith('image/') && url != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: CachedNetworkImage(
            imageUrl: url,
            width: 220,
            fit: BoxFit.cover,
          ),
        ),
      );
    }
    final label = mime.startsWith('video/')
        ? 'Видео'
        : mime.startsWith('audio/')
        ? 'Голосовое сообщение'
        : name;
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: GestureDetector(
        onTap: url == null ? null : () => launchUrl(Uri.parse(url)),
        child: Text(label, style: context.appTheme.text.caption),
      ),
    );
  }

  Widget _buildMessageItem({
    required Map<String, dynamic> message,
    required bool showDate,
    required bool groupedWithPrevious,
    required AppStrings strings,
  }) {
    final t = context.appTheme;
    final mine = _isMine(message);
    final deleted = _isDeleted(message);
    final edited = message['edited_at'] != null && !deleted;
    final location = deleted ? null : _locationPayload(message);
    final sentAt = DateTime.tryParse(message['sent_at']?.toString() ?? '');

    return Column(
      key: ValueKey(message['id']?.toString() ?? message.hashCode),
      children: [
        if (showDate && sentAt != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              _dateSeparatorLabel(sentAt.toLocal(), strings),
              style: t.text.caption.copyWith(
                color: t.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        Align(
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
          child: Padding(
            padding: EdgeInsets.only(
              top: groupedWithPrevious ? 3 : 10,
              bottom: 2,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.76,
              ),
              child: GestureDetector(
                onLongPressStart: deleted
                    ? null
                    : (details) => _onMessageLongPress(
                        message,
                        anchor: details.globalPosition,
                      ),
                child: ChatMessageBubbleStyle(
                  mine: mine,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (deleted)
                        Text(
                          strings.chatDeleted,
                          style: t.text.body.copyWith(
                            fontStyle: FontStyle.italic,
                            color: t.textSecondary,
                          ),
                        )
                      else if (location != null)
                        GestureDetector(
                          onTap: () => _openLocation(location),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (location['label'] ?? strings.chatLocation)
                                    .toString(),
                                style: t.text.body,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${location['lat']}, ${location['lng']}',
                                style: t.text.caption,
                              ),
                            ],
                          ),
                        )
                      else if ((message['body'] ?? '').toString().isNotEmpty)
                        Text(
                          message['body'].toString(),
                          softWrap: true,
                          style: t.text.body.copyWith(height: 1.35),
                        ),
                      if (!deleted)
                        ...(message['attachments'] as List? ?? [])
                            .whereType<Map>()
                            .map(
                              (attachment) => _attachmentPreview(
                                Map<String, dynamic>.from(attachment),
                              ),
                            ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _formatTime(message['sent_at']),
                            style: t.text.caption.copyWith(
                              color: t.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                          if (edited) ...[
                            const SizedBox(width: 6),
                            Text(
                              strings.chatEdited,
                              style: t.text.caption.copyWith(
                                color: t.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                          if (mine && !deleted) ...[
                            const SizedBox(width: 6),
                            Text(
                              _isReadByPeer(message)
                                  ? strings.chatRead
                                  : strings.chatSent,
                              style: t.text.caption.copyWith(
                                color: t.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final strings = AppStrings.of(context);
    final canSend = controller.text.trim().isNotEmpty || pending.isNotEmpty;

    // Chronological for separators; reverse ListView for bottom anchoring.
    final chronological = messages
        .map((raw) => Map<String, dynamic>.from(raw as Map))
        .toList();
    final reversed = chronological.reversed.toList();

    return ColoredBox(
      color: t.background,
      child: SafeArea(
        bottom: false,
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: showAttachTray
                      ? () => setState(() => showAttachTray = false)
                      : null,
                  child: Row(
                    children: [
                      AppBackButton(onTap: () => Navigator.maybePop(context)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: BusinessChatTitlePill(
                          title: title,
                          initials: () {
                            final source = title.trim();
                            if (source.isEmpty) return '?';
                            final parts = source
                                .split(RegExp(r'\s+'))
                                .where((p) => p.isNotEmpty)
                                .toList();
                            if (parts.length == 1) {
                              final s = parts.first;
                              return s
                                  .substring(0, s.length >= 2 ? 2 : 1)
                                  .toUpperCase();
                            }
                            return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
                          }(),
                          presenceLabel: peerOnline
                              ? strings.chatOnline
                              : presenceLabel,
                          online: peerOnline,
                          onSecurityTap: () => showEncryptionInfoSheet(context),
                          onTitleTap:
                              businessId != null && businessId!.isNotEmpty
                              ? _openBusinessInfo
                              : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      AppGlassMoreButton(
                        semanticLabel: strings.chatReport,
                        onTapAt: _showOverflowMenu,
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: showAttachTray
                      ? () => setState(() => showAttachTray = false)
                      : null,
                  child: loading
                      ? Center(
                          child: Text(
                            strings.messagesLoading,
                            style: t.text.caption,
                          ),
                        )
                      : error != null
                      ? _error(context, error, () {
                          setState(() {
                            loading = true;
                            error = null;
                          });
                          load();
                        })
                      : messages.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              strings.chatEmpty,
                              textAlign: TextAlign.center,
                              style: t.text.body.copyWith(
                                color: t.textSecondary,
                                height: 1.4,
                              ),
                            ),
                          ),
                        )
                      : ListView.builder(
                          reverse: true,
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                          itemCount: reversed.length,
                          itemBuilder: (context, index) {
                            final message = reversed[index];
                            // Next item in reverse list is older.
                            final older = index + 1 < reversed.length
                                ? reversed[index + 1]
                                : null;
                            final day = _messageDay(message);
                            final olderDay = older == null
                                ? null
                                : _messageDay(older);
                            final showDate = day != null && day != olderDay;
                            final groupedWithPrevious =
                                older != null &&
                                _sameSender(message, older) &&
                                !showDate;
                            // For reverse list, "previous" visually above
                            // is the newer message — spacing uses older.
                            return _buildMessageItem(
                              message: message,
                              showDate: showDate,
                              groupedWithPrevious: groupedWithPrevious,
                              strings: strings,
                            );
                          },
                        ),
                ),
              ),
              CompactChatComposer(
                controller: controller,
                focusNode: focusNode,
                sending: sending,
                canSend: canSend,
                editing: editingMessageId != null,
                showAttachTray: showAttachTray,
                editingLabel: strings.chatEditing,
                onCancelEdit: () => setState(() {
                  editingMessageId = null;
                  controller.clear();
                }),
                onToggleAttach: () =>
                    setState(() => showAttachTray = !showAttachTray),
                onDismissAttach: () => setState(() => showAttachTray = false),
                onSend: send,
                pendingPreview: pending.isEmpty
                    ? null
                    : Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Вложений: ${pending.length}${recording ? ' · запись…' : ''}',
                          style: t.text.caption,
                        ),
                      ),
                attachTray: AttachmentTray(
                  onPhoto: () {
                    setState(() => showAttachTray = false);
                    attachImage();
                  },
                  onVideo: () {
                    setState(() => showAttachTray = false);
                    attachVideo();
                  },
                  onVoice: toggleVoice,
                  onLocation: () {
                    setState(() => showAttachTray = false);
                    shareLocation();
                  },
                  recording: recording,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PendingAttachment {
  final List<int> bytes;
  final String fileName;
  final String mimeType;
  final String messageType;
  const _PendingAttachment({
    required this.bytes,
    required this.fileName,
    required this.mimeType,
    required this.messageType,
  });
}

class NotificationCenterScreen extends StatefulWidget {
  const NotificationCenterScreen({super.key});

  @override
  State<NotificationCenterScreen> createState() =>
      _NotificationCenterScreenState();
}

class _NotificationCenterScreenState extends State<NotificationCenterScreen> {
  final api = PlatformApi();
  late Future<List<NotificationSummary>> future;

  @override
  void initState() {
    super.initState();
    future = load();
  }

  Future<List<NotificationSummary>> load() async =>
      ((await api.get('/notifications')) as List)
          .map(
            (item) =>
                NotificationSummary.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList();

  @override
  Widget build(BuildContext context) => _Page(
    'Уведомления',
    FutureBuilder<List<NotificationSummary>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _error(
            context,
            snapshot.error,
            () => setState(() {
              future = load();
            }),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: Text('Загрузка…'));
        }

        final items = snapshot.data!;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            LiquidGlassButton(
              label: 'Разрешить push-уведомления',
              onTap: () async {
                await PushNotificationService.instance.requestPermission();
                await PushNotificationService.instance.registerCurrentToken();
              },
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 48),
                child: Column(
                  children: [
                    Text(
                      'Уведомлений пока нет',
                      textAlign: TextAlign.center,
                      style: context.appTheme.text.title,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Здесь появятся новости о бронированиях, купонах и сообщениях',
                      textAlign: TextAlign.center,
                      style: context.appTheme.text.body,
                    ),
                  ],
                ),
              )
            else
              ...items.map(
                (notification) => GestureDetector(
                  onTap: () async {
                    await api.post('/notifications/${notification.id}/read');
                    setState(() {
                      future = load();
                    });
                  },
                  child: LiquidGlassNotificationCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!notification.read)
                          const Padding(
                            padding: EdgeInsets.only(right: 9, top: 5),
                            child: LiquidGlassUnreadBadge(1),
                          ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                notification.title,
                                style: context.appTheme.text.title,
                              ),
                              const SizedBox(height: 5),
                              Text(
                                notification.body,
                                style: context.appTheme.text.body,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

Widget _error(BuildContext context, Object? error, VoidCallback retry) =>
    Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: LiquidGlassCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$error',
                textAlign: TextAlign.center,
                style: context.appTheme.text.body,
              ),
              const SizedBox(height: 14),
              LiquidGlassButton(label: 'Повторить', onTap: retry),
            ],
          ),
        ),
      ),
    );

Widget _unavailableFeature(
  BuildContext context, {
  required List<List<dynamic>> icon,
  required String title,
  required String body,
  required String primaryLabel,
  required VoidCallback onPrimary,
  String? secondaryLabel,
  VoidCallback? onSecondary,
}) {
  final theme = context.appTheme;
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
                color: theme.accent.withValues(alpha: .14),
              ),
              child: Center(
                child: HugeIcon(icon: icon, size: 30, color: theme.accent),
              ),
            ),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: theme.text.title),
            const SizedBox(height: 10),
            Text(body, textAlign: TextAlign.center, style: theme.text.body),
            const SizedBox(height: 18),
            LiquidGlassButton(label: primaryLabel, onTap: onPrimary),
            if (secondaryLabel != null && onSecondary != null) ...[
              const SizedBox(height: 10),
              LiquidGlassButton(label: secondaryLabel, onTap: onSecondary),
            ],
          ],
        ),
      ),
    ),
  );
}
