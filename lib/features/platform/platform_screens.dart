import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/auth/cognito_auth_service.dart';
import '../../core/theme/theme.dart';
import '../../data/platform/platform_api.dart';
import '../../data/platform/platform_models.dart';
import '../../services/booking_calendar.dart';
import '../../services/message_draft_store.dart';
import '../../services/push_notification_service.dart';
import '../../services/wallet_pass_service.dart';
import '../../ui/widgets/add_to_apple_wallet_button.dart';
import 'liquid_platform_ui.dart';

PageRoute<T> platformRoute<T>(Widget page) => PageRouteBuilder<T>(
  opaque: true,
  barrierColor: const Color(0xFF000000),
  transitionDuration: const Duration(milliseconds: 360),
  reverseTransitionDuration: const Duration(milliseconds: 260),
  pageBuilder: (context, animation, _) {
    final background = context.appTheme.background;
    return ColoredBox(
      color: background,
      child: FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        child: page,
      ),
    );
  },
);

Future<String?> currentUserSub() async {
  final token = await CognitoAuthService.instance.accessToken();
  if (token == null) return null;
  final parts = token.split('.');
  if (parts.length < 2) return null;
  try {
    final normalized = base64Url.normalize(parts[1]);
    final payload = jsonDecode(utf8.decode(base64Url.decode(normalized)));
    if (payload is Map && payload['sub'] != null) {
      return payload['sub'].toString();
    }
  } catch (_) {}
  return null;
}

Widget _qrPanel(BuildContext context, String data, String caption) {
  return LiquidGlassCard(
    child: Column(
      children: [
        Text(caption, style: context.appTheme.text.caption),
        const SizedBox(height: 12),
        ColoredBox(
          color: const Color(0xFFFFFFFF),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: QrImageView(
              data: data,
              size: 200,
              backgroundColor: const Color(0xFFFFFFFF),
            ),
          ),
        ),
      ],
    ),
  );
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
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.maybePop(context),
                    child: HugeIcon(icon: HugeIcons.strokeRoundedArrowLeft01, color: t.textPrimary),
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: Text(title, style: t.text.screenTitle)),
                ],
              ),
            ),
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
      ('Бронирования', HugeIcons.strokeRoundedCalendar01, const MyBookingsScreen()),
      ('Купоны', HugeIcons.strokeRoundedCoupon01, const CouponWalletScreen()),
      ('Найти купоны', HugeIcons.strokeRoundedDiscoverCircle, const CouponDiscoveryScreen()),
      ('Сообщения', HugeIcons.strokeRoundedMessageMultiple01, const ConversationsScreen()),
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
                    HugeIcon(icon: HugeIcons.strokeRoundedArrowRight01, color: t.textSecondary),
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
  @override
  Widget build(BuildContext context) => _Page(
    'Бронирования',
    FutureBuilder(
      future: future,
      builder: (context, s) {
        if (s.hasError) {
          return _error(
            context,
            s.error,
            () => setState(() => future = load()),
          );
        }
        if (!s.hasData) return const Center(child: Text('Загрузка…'));
        final data = s.data!;
        return data.isEmpty
            ? _unavailableFeature(
                context,
                icon: HugeIcons.strokeRoundedCalendar01,
                title: 'Бронирований пока нет',
                body:
                    'Когда вы запишетесь в заведение, подтверждения и QR появятся здесь.',
                primaryLabel: 'Назад',
                onPrimary: () => Navigator.maybePop(context),
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: data
                    .map(
                      (b) => GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          platformRoute(BookingDetailScreen(b.id)),
                        ),
                        child: LiquidGlassBookingCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      b.confirmationCode,
                                      style: context.appTheme.text.title,
                                    ),
                                  ),
                                  LiquidGlassStatusBadge(b.status),
                                ],
                              ),
                              const SizedBox(height: 9),
                              Text(
                                '${b.startsAt.toLocal()} · ${b.partySize} гост.',
                                style: context.appTheme.text.body,
                              ),
                              Text(
                                '${b.totalMinor / 100} ${b.currency}',
                                style: context.appTheme.text.caption,
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                    .toList(),
              );
      },
    ),
  );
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
  String? calendarMessage;
  String? walletMessage;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      booking = await api.get('/bookings/${widget.id}');
      error = null;
    } catch (e) {
      error = '$e';
    }
    if (mounted) setState(() => loading = false);
  }

  BookingCalendarEvent get _calendarEvent {
    final map = Map<String, dynamic>.from(booking as Map);
    return BookingCalendarEvent.fromBooking(
      map,
      businessName: (map['business_name'] ?? 'Ateno').toString(),
    );
  }

  Future<void> _addCalendar(Future<void> Function() action) async {
    try {
      await action();
      if (mounted) {
        setState(() => calendarMessage = 'Календарь открыт — подтвердите событие.');
      }
    } catch (e) {
      if (mounted) setState(() => calendarMessage = '$e');
    }
  }

  Future<void> cancel() async {
    await api.post(
      '/bookings/${widget.id}/cancel',
      body: {'reason': 'Отменено клиентом'},
    );
    setState(() => loading = true);
    await load();
  }

  Future<void> reschedule(int days) async {
    final current = DateTime.parse(booking['starts_at']);
    final next = current.add(Duration(days: days));
    await api.post(
      '/bookings/${widget.id}/reschedule',
      body: {'startsAt': next.toUtc().toIso8601String()},
    );
    setState(() => loading = true);
    await load();
  }

  Future<void> waitlist() async {
    final preferred = DateTime.parse(
      booking['starts_at'],
    ).add(const Duration(days: 1));
    await api.post(
      '/bookings/${widget.id}/join-waitlist',
      body: {
        'preferredDate': preferred.toIso8601String().split('T').first,
        'partySize': booking['party_size'],
      },
    );
  }

  @override
  Widget build(BuildContext context) => _Page(
    widget.justCreated ? 'Бронирование создано' : 'Детали бронирования',
    loading
        ? const Center(child: Text('Загрузка…'))
        : error != null
        ? _error(context, error, () {
            setState(() => loading = true);
            load();
          })
        : ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (widget.justCreated) ...[
                LiquidGlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Готово',
                        style: context.appTheme.text.title,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Запись сохранена. Добавьте её в календарь, чтобы не забыть визит.',
                        style: context.appTheme.text.body,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              LiquidGlassBookingCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            booking['confirmation_code'],
                            style: context.appTheme.text.screenTitle,
                          ),
                        ),
                        LiquidGlassStatusBadge(booking['status']),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      DateTime.parse(booking['starts_at']).toLocal().toString(),
                      style: context.appTheme.text.title,
                    ),
                    Text(
                      '${booking['party_size']} гост. · ${booking['timezone']}',
                      style: context.appTheme.text.caption,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Итого: ${int.parse(booking['total_minor'].toString()) / 100} ${booking['currency']}',
                      style: context.appTheme.text.body,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _qrPanel(
                context,
                'ateno:booking:${booking['confirmation_code']}',
                'Покажите QR на входе для отметки',
              ),
              const SizedBox(height: 12),
              LiquidGlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Добавить в календарь',
                      style: context.appTheme.text.title,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Apple Calendar, Google Calendar или Outlook',
                      style: context.appTheme.text.caption,
                    ),
                    const SizedBox(height: 12),
                    LiquidGlassButton(
                      label: 'Apple Calendar',
                      onTap: () => _addCalendar(
                        () => BookingCalendarService.instance
                            .addToAppleCalendar(_calendarEvent),
                      ),
                    ),
                    const SizedBox(height: 8),
                    LiquidGlassButton(
                      label: 'Google Calendar',
                      onTap: () => _addCalendar(
                        () => BookingCalendarService.instance
                            .addToGoogleCalendar(_calendarEvent),
                      ),
                    ),
                    const SizedBox(height: 8),
                    LiquidGlassButton(
                      label: 'Outlook Calendar',
                      onTap: () => _addCalendar(
                        () => BookingCalendarService.instance
                            .addToOutlookCalendar(_calendarEvent),
                      ),
                    ),
                    if (calendarMessage != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        calendarMessage!,
                        style: context.appTheme.text.caption,
                      ),
                    ],
                  ],
                ),
              ),
              if (WalletPassService.isAppleWalletPlatform) ...[
                const SizedBox(height: 12),
                LiquidGlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Apple Wallet',
                        style: context.appTheme.text.title,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Добавьте пропуск с QR для входа',
                        style: context.appTheme.text.caption,
                      ),
                      const SizedBox(height: 12),
                      AddToAppleWalletButton(
                        onPressed: () async {
                          final msg = await WalletPassService.instance
                              .addBookingToAppleWallet(widget.id);
                          if (mounted) setState(() => walletMessage = msg);
                        },
                      ),
                      if (walletMessage != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          walletMessage!,
                          style: context.appTheme.text.caption,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              LiquidGlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('История статуса', style: context.appTheme.text.title),
                    const SizedBox(height: 10),
                    if (((booking['history'] as List?) ?? const []).isEmpty)
                      Text(
                        'История статусов пока пуста',
                        style: context.appTheme.text.caption,
                      )
                    else
                      ...(((booking['history'] as List?) ?? const []).map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            '• ${item['next_status']} · ${item['created_at']}',
                            style: context.appTheme.text.caption,
                          ),
                        ),
                      )),
                  ],
                ),
              ),
              if (['PENDING', 'CONFIRMED'].contains(booking['status'])) ...[
                LiquidGlassButton(
                  label: 'Перенести на следующий день',
                  onTap: () => reschedule(1),
                ),
                const SizedBox(height: 8),
                LiquidGlassButton(
                  label: 'Встать в лист ожидания',
                  onTap: waitlist,
                ),
                const SizedBox(height: 8),
                LiquidGlassButton(
                  label: 'Отменить бронирование',
                  onTap: cancel,
                ),
              ],
            ],
          ),
  );
}

class CouponWalletScreen extends StatefulWidget {
  const CouponWalletScreen({super.key});
  @override
  State<CouponWalletScreen> createState() => _CouponWalletScreenState();
}

class CouponDiscoveryScreen extends StatefulWidget {
  final String? businessId;
  const CouponDiscoveryScreen({super.key, this.businessId});
  @override
  State<CouponDiscoveryScreen> createState() => _CouponDiscoveryScreenState();
}

class _CouponDiscoveryScreenState extends State<CouponDiscoveryScreen> {
  final api = PlatformApi();
  late Future<List<CouponSummary>> future;
  @override
  void initState() {
    super.initState();
    future = load();
  }

  Future<List<CouponSummary>> load() async =>
      ((await api.get(
                '/coupons',
                query: widget.businessId == null
                    ? null
                    : {'businessId': widget.businessId!},
              ))
              as List)
          .map(
            (item) => CouponSummary.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList();

  Future<void> claim(CouponSummary coupon) async {
    await api.post('/coupons/${coupon.id}/claim');
    setState(() => future = load());
  }

  @override
  Widget build(BuildContext context) => _Page(
    widget.businessId == null ? 'Купоны' : 'Купоны заведения',
    FutureBuilder<List<CouponSummary>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _error(
            context,
            snapshot.error,
            () => setState(() => future = load()),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: Text('Загрузка…'));
        }
        if (snapshot.data!.isEmpty) {
          return _unavailableFeature(
            context,
            icon: HugeIcons.strokeRoundedCoupon01,
            title: 'Купонов пока нет',
            body: widget.businessId == null
                ? 'Сейчас нет активных предложений. Загляните позже или откройте карточку заведения.'
                : 'Это заведение ещё не опубликовало купоны. Можно написать бизнесу и спросить о специальных предложениях.',
            primaryLabel: widget.businessId == null ? 'Назад' : 'Написать бизнесу',
            onPrimary: widget.businessId == null
                ? () => Navigator.maybePop(context)
                : () => Navigator.pushReplacement(
                    context,
                    platformRoute(
                      ConversationsScreen(businessId: widget.businessId!),
                    ),
                  ),
            secondaryLabel: widget.businessId == null ? null : 'Назад',
            onSecondary: widget.businessId == null
                ? null
                : () => Navigator.maybePop(context),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: snapshot.data!
              .map(
                (coupon) => LiquidGlassCouponCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(coupon.title, style: context.appTheme.text.title),
                      const SizedBox(height: 8),
                      Text(
                        'Действует до ${coupon.expiresAt.toLocal().toString().split(' ').first}',
                        style: context.appTheme.text.caption,
                      ),
                      const SizedBox(height: 14),
                      LiquidGlassButton(
                        label: coupon.claimed
                            ? 'Уже в кошельке'
                            : 'Сохранить купон',
                        onTap: coupon.claimed ? null : () => claim(coupon),
                      ),
                    ],
                  ),
                ),
              )
              .toList(),
        );
      },
    ),
  );
}

class _CouponWalletScreenState extends State<CouponWalletScreen> {
  final api = PlatformApi();
  late Future<List<CouponSummary>> future;
  String? userSub;
  String? walletMessage;
  @override
  void initState() {
    super.initState();
    future = load();
    currentUserSub().then((sub) {
      if (mounted) setState(() => userSub = sub);
    });
  }

  Future<List<CouponSummary>> load() async =>
      ((await api.get('/coupons/me')) as List)
          .map((e) => CouponSummary.fromJson(Map<String, dynamic>.from(e)))
          .toList();
  @override
  Widget build(BuildContext context) => _Page(
    'Кошелёк купонов',
    FutureBuilder(
      future: future,
      builder: (context, s) {
        if (s.hasError) {
          return _error(
            context,
            s.error,
            () => setState(() => future = load()),
          );
        }
        if (!s.hasData) return const Center(child: Text('Загрузка…'));
        if (s.data!.isEmpty) {
          return _unavailableFeature(
            context,
            icon: HugeIcons.strokeRoundedCoupon01,
            title: 'Кошелёк пуст',
            body:
                'Сохранённых купонов пока нет. Откройте карточку заведения и заберите предложение, когда оно появится.',
            primaryLabel: 'Найти купоны',
            onPrimary: () => Navigator.pushReplacement(
              context,
              platformRoute(const CouponDiscoveryScreen()),
            ),
            secondaryLabel: 'Назад',
            onSecondary: () => Navigator.maybePop(context),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (walletMessage != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(walletMessage!, style: context.appTheme.text.caption),
              ),
            ...s.data!.map(
              (c) => LiquidGlassCouponCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.title, style: context.appTheme.text.title),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        LiquidGlassStatusBadge(c.status),
                        const Spacer(),
                        Text(
                          'до ${c.expiresAt.toLocal().toString().split(' ').first}',
                          style: context.appTheme.text.caption,
                        ),
                      ],
                    ),
                    if (userSub != null) ...[
                      const SizedBox(height: 14),
                      ColoredBox(
                        color: const Color(0xFFFFFFFF),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: QrImageView(
                            data: 'ateno:coupon-claim:${c.id}:$userSub',
                            size: 160,
                            backgroundColor: const Color(0xFFFFFFFF),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Покажите QR сотруднику для погашения',
                        style: context.appTheme.text.caption,
                      ),
                      const SizedBox(height: 10),
                      if (WalletPassService.isAppleWalletPlatform)
                        AddToAppleWalletButton(
                          onPressed: () async {
                            final msg = await WalletPassService.instance
                                .addCouponToAppleWallet(c.id);
                            if (mounted) setState(() => walletMessage = msg);
                          },
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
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
  Timer? poller;
  bool _openedForBusiness = false;
  @override
  void initState() {
    super.initState();
    future = load();
    poller = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted) return;
      setState(() => future = load());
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

  Future<List<ConversationSummary>> load() async =>
      ((await api.get('/conversations')) as List)
          .map(
            (e) => ConversationSummary.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();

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
        if (mounted) setState(() => future = load());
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
      if (mounted) setState(() => future = load());
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = FutureBuilder(
      future: future,
      builder: (context, s) {
        if (s.hasError) {
          return _error(
            context,
            s.error,
            () => setState(() => future = load()),
          );
        }
        if (!s.hasData) return const Center(child: Text('Загрузка…'));
        final items = s.data!;
        if (items.isEmpty) {
          return _unavailableFeature(
            context,
            icon: HugeIcons.strokeRoundedMessageMultiple01,
            title: 'Диалогов пока нет',
            body: widget.businessId == null
                ? 'Откройте карточку заведения и нажмите «Написать бизнесу» — переписка появится здесь.'
                : 'Начните диалог с заведением — первое сообщение создаст переписку.',
            primaryLabel: widget.businessId == null
                ? (widget.embedded ? 'Обновить' : 'Назад')
                : 'Написать бизнесу',
            onPrimary: widget.businessId == null
                ? (widget.embedded
                    ? () => setState(() => future = load())
                    : () => Navigator.maybePop(context))
                : _openCompose,
            secondaryLabel: widget.businessId == null || widget.embedded
                ? null
                : 'Назад',
            onSecondary: widget.businessId == null || widget.embedded
                ? null
                : () => Navigator.maybePop(context),
          );
        }
        return ListView(
          padding: EdgeInsets.fromLTRB(16, widget.embedded ? 8 : 16, 16, 100),
          children: [
            if (widget.embedded)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'Переписка с бизнесами зашифрована (AES-256).',
                  style: context.appTheme.text.caption,
                ),
              ),
            ...items.map(
              (c) => GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  platformRoute(ConversationScreen(c.id)),
                ).then((_) {
                  if (mounted) setState(() => future = load());
                }),
                child: LiquidGlassConversationCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.title,
                              style: context.appTheme.text.title,
                            ),
                            Text(
                              c.presenceLabel,
                              style: context.appTheme.text.caption,
                            ),
                            Text(
                              c.lastMessage,
                              maxLines: 2,
                              style: context.appTheme.text.caption,
                            ),
                          ],
                        ),
                      ),
                      if (c.peerOnline)
                        Container(
                          width: 10,
                          height: 10,
                          margin: const EdgeInsets.only(right: 8),
                          decoration: const BoxDecoration(
                            color: Color(0xFF22C55E),
                            shape: BoxShape.circle,
                          ),
                        ),
                      LiquidGlassUnreadBadge(c.unreadCount),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
    if (widget.embedded) return content;
    return _Page('Сообщения', content);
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
      MessageDraftStore.instance.saveCompose(widget.businessId, controller.text),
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
              Text(
                'Первое сообщение',
                style: context.appTheme.text.caption,
              ),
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

  @override
  void initState() {
    super.initState();
    controller.addListener(_scheduleDraftSave);
    _restoreDraft();
    load();
    poller = Timer.periodic(const Duration(seconds: 3), (_) {
      load(silent: true);
      unawaited(
        api.post('/presence/heartbeat').then((_) {}, onError: (_) {}),
      );
    });
  }

  @override
  void dispose() {
    draftSaver?.cancel();
    controller.removeListener(_scheduleDraftSave);
    unawaited(MessageDraftStore.instance.save(widget.id, controller.text));
    poller?.cancel();
    controller.dispose();
    focusNode.dispose();
    unawaited(recorder.dispose());
    super.dispose();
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
      messages = raw is List ? List<dynamic>.from(raw) : <dynamic>[];
      if (conversation is Map) {
        title = (conversation['business_name'] ??
                conversation['subject'] ??
                'Диалог')
            .toString();
        peerOnline = conversation['peer_online'] == true;
        peerLastSeenAt = conversation['peer_last_seen_at'] == null
            ? null
            : DateTime.tryParse(conversation['peer_last_seen_at'].toString());
        peerLastReadAt = conversation['business_last_read_at'] == null
            ? null
            : DateTime.tryParse(conversation['business_last_read_at'].toString());
      }
      error = null;
      if (!silent) {
        await api.post('/conversations/${widget.id}/read');
      }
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
    setState(() => sending = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw StateError('Разрешите доступ к геолокации в настройках.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      final payload = jsonEncode({
        'lat': position.latitude,
        'lng': position.longitude,
        'accuracy': position.accuracy,
        'label': 'Моя геолокация',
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
  }

  Future<void> _onMessageLongPress(Map message) async {
    if (!_isMine(message)) return;
    if (message['deleted'] == true || message['deleted_at'] != null) return;
    // Simple two-step: first long-press edits; second action via delete button in footer.
    beginEdit(message);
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

  Widget _statusChip(String label, {Color? color}) {
    final theme = context.appTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: (color ?? theme.accent).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: theme.text.caption.copyWith(
          color: color ?? theme.accent,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _Page(
    title,
    Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: peerOnline
                      ? const Color(0xFF22C55E)
                      : context.appTheme.border,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(presenceLabel, style: context.appTheme.text.caption),
              ),
              _statusChip('AES-256', color: const Color(0xFF0F766E)),
            ],
          ),
        ),
        Expanded(
          child: loading
              ? const Center(child: Text('Загрузка…'))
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
                      'Пока нет сообщений\nНапишите первое сообщение бизнесу',
                      textAlign: TextAlign.center,
                      style: context.appTheme.text.body,
                    ),
                  ),
                )
              : ListView(
                  reverse: true,
                  padding: const EdgeInsets.all(16),
                  children: messages.map((raw) {
                    final m = Map<String, dynamic>.from(raw as Map);
                    final mine = _isMine(m);
                    final deleted = _isDeleted(m);
                    final edited = m['edited_at'] != null && !deleted;
                    final location = deleted ? null : _locationPayload(m);
                    return Align(
                      alignment:
                          mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * 0.82,
                        ),
                        child: GestureDetector(
                          onLongPress: mine && !deleted
                              ? () => _onMessageLongPress(m)
                              : null,
                          child: LiquidGlassMessageBubble(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (deleted)
                                  Text(
                                    'Сообщение удалено',
                                    style: context.appTheme.text.body.copyWith(
                                      fontStyle: FontStyle.italic,
                                      color: context.appTheme.textSecondary,
                                    ),
                                  )
                                else if (location != null)
                                  GestureDetector(
                                    onTap: () => _openLocation(location),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          (location['label'] ?? 'Геолокация')
                                              .toString(),
                                          style: context.appTheme.text.body,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${location['lat']}, ${location['lng']}',
                                          style: context.appTheme.text.caption,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Открыть на карте',
                                          style: context.appTheme.text.caption
                                              .copyWith(
                                            color: context.appTheme.accent,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                else if ((m['body'] ?? '')
                                    .toString()
                                    .isNotEmpty)
                                  Text(
                                    m['body'],
                                    style: context.appTheme.text.body,
                                  ),
                                if (!deleted)
                                  ...(m['attachments'] as List? ?? [])
                                      .whereType<Map>()
                                      .map(
                                        (attachment) => _attachmentPreview(
                                          Map<String, dynamic>.from(attachment),
                                        ),
                                      ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      _formatTime(m['sent_at']),
                                      style: context.appTheme.text.caption,
                                    ),
                                    if (edited)
                                      _statusChip(
                                        'изменено',
                                        color: const Color(0xFFCA8A04),
                                      ),
                                    if (deleted)
                                      _statusChip(
                                        'удалено',
                                        color: const Color(0xFFDC2626),
                                      ),
                                    if (mine && !deleted)
                                      Text(
                                        _isReadByPeer(m)
                                            ? 'прочитано'
                                            : 'отправлено',
                                        style: context.appTheme.text.caption,
                                      ),
                                    if (mine && !deleted) ...[
                                      GestureDetector(
                                        onTap: () => beginEdit(m),
                                        child: Text(
                                          'править',
                                          style: context.appTheme.text.caption
                                              .copyWith(
                                            color: context.appTheme.accent,
                                          ),
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: () => deleteMessage(m),
                                        child: Text(
                                          'удалить',
                                          style: context.appTheme.text.caption
                                              .copyWith(
                                            color: const Color(0xFFDC2626),
                                          ),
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
                    );
                  }).toList(),
                ),
        ),
        LiquidGlassMessageComposer(
          child: Column(
            children: [
              if (editingMessageId != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Редактирование сообщения',
                          style: context.appTheme.text.caption,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => setState(() {
                          editingMessageId = null;
                          controller.clear();
                        }),
                        child: Text(
                          'Отмена',
                          style: context.appTheme.text.caption,
                        ),
                      ),
                    ],
                  ),
                ),
              if (pending.isNotEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Вложений: ${pending.length}${recording ? ' · запись…' : ''}',
                    style: context.appTheme.text.caption,
                  ),
                ),
              Row(
                children: [
                  LiquidGlassButton(label: 'Фото', onTap: attachImage),
                  const SizedBox(width: 6),
                  LiquidGlassButton(label: 'Видео', onTap: attachVideo),
                  const SizedBox(width: 6),
                  LiquidGlassButton(
                    label: recording ? 'Стоп' : 'Голос',
                    onTap: toggleVoice,
                  ),
                  const SizedBox(width: 6),
                  LiquidGlassButton(label: 'Гео', onTap: shareLocation),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: EditableText(
                      controller: controller,
                      focusNode: focusNode,
                      style: context.appTheme.text.body,
                      cursorColor: context.appTheme.accent,
                      backgroundCursorColor: context.appTheme.border,
                      maxLines: 4,
                    ),
                  ),
                  const SizedBox(width: 8),
                  LiquidGlassButton(
                    label: sending
                        ? '…'
                        : editingMessageId != null
                            ? 'Сохранить'
                            : 'Отправить',
                    onTap: send,
                  ),
                ],
              ),
              Align(
                alignment: Alignment.centerRight,
                child: GestureDetector(
                  onTap: report,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Пожаловаться',
                      style: context.appTheme.text.caption,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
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
            () => setState(() => future = load()),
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
                    setState(() => future = load());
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

class BookingFlowScreen extends StatefulWidget {
  final String businessId, businessName;
  const BookingFlowScreen({
    super.key,
    required this.businessId,
    required this.businessName,
  });
  @override
  State<BookingFlowScreen> createState() => _BookingFlowScreenState();
}

class _BookingFlowScreenState extends State<BookingFlowScreen> {
  final api = PlatformApi();
  List<dynamic> services = [],
      locations = [],
      staff = [],
      slots = [],
      coupons = [];
  dynamic service, location, teamMember, slot, coupon, preview;
  DateTime selectedDate = DateTime.now().add(const Duration(days: 1));
  int partySize = 1;
  bool loading = true;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      services = await api.get('/businesses/${widget.businessId}/services');
      locations = await api.get('/businesses/${widget.businessId}/locations');
      if (services.isNotEmpty && locations.isNotEmpty) {
        service = services.first;
        location = locations.first;
        coupons = await api.get(
          '/coupons',
          query: {'businessId': widget.businessId},
        );
        await loadStaff();
        await availability();
      }
    } catch (e) {
      error = '$e';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> availability() async {
    final date = selectedDate.toIso8601String().split('T').first;
    final result = await api.get(
      '/businesses/${widget.businessId}/availability',
      query: {
        'locationId': location['id'],
        'serviceId': service['id'],
        'date': date,
        'partySize': '$partySize',
        if (teamMember != null) 'staffId': teamMember['id'],
      },
    );
    slots = result['slots'];
    slot = slots.isEmpty ? null : slots.first;
    await pricePreview();
  }

  Future<void> loadStaff() async {
    staff = await api.get(
      '/businesses/${widget.businessId}/staff',
      query: {'locationId': location['id'], 'serviceId': service['id']},
    );
    teamMember = staff.isEmpty ? null : staff.first;
  }

  Future<void> pricePreview() async {
    if (slot == null) {
      preview = null;
      return;
    }
    preview = await api.post(
      '/bookings/price-preview',
      body: {
        'businessId': widget.businessId,
        'locationId': location['id'],
        'serviceId': service['id'],
        'startsAt': slot['startsAt'],
        'partySize': partySize,
        if (coupon != null) 'couponId': coupon['id'],
      },
    );
    if (mounted) setState(() {});
  }

  Future<void> changeSelection() async {
    setState(() => loading = true);
    try {
      await loadStaff();
      await availability();
      error = null;
    } catch (e) {
      error = '$e';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> book() async {
    if (slot == null) return;
    final created = await api.post(
      '/bookings',
      idempotencyKey: 'mobile-${DateTime.now().microsecondsSinceEpoch}',
      body: {
        'businessId': widget.businessId,
        'locationId': location['id'],
        'serviceId': service['id'],
        if (teamMember != null) 'staffId': teamMember['id'],
        'startsAt': slot['startsAt'],
        'partySize': partySize,
        'customerName': 'Путешественник',
        'languagePreference': 'ru',
        if (coupon != null) 'couponId': coupon['id'],
      },
    );
    final bookingId = created is Map ? created['id']?.toString() : null;
    if (!mounted) return;
    if (bookingId != null) {
      Navigator.pushReplacement(
        context,
        platformRoute(
          BookingDetailScreen(bookingId, justCreated: true),
        ),
      );
      return;
    }
    Navigator.pushReplacement(
      context,
      platformRoute(const MyBookingsScreen()),
    );
  }

  String _serviceLabel(dynamic item) {
    return _localizedMapText(item is Map ? item['name'] : null, 'Услуга');
  }

  String _couponLabel(dynamic item) {
    return _localizedMapText(item is Map ? item['title'] : null, 'Купон');
  }

  @override
  Widget build(BuildContext context) => _Page(
    'Бронирование',
    loading
        ? const Center(child: Text('Загрузка…'))
        : error != null
        ? _error(context, error, () {
            setState(() => loading = true);
            load();
          })
        : services.isEmpty || locations.isEmpty
        ? _unavailableFeature(
            context,
            icon: HugeIcons.strokeRoundedCalendar01,
            title: 'Бронирование ещё не настроено',
            body:
                '«${widget.businessName}» пока не добавил услуги или локации для записи. Можете написать бизнесу — или заглянуть позже.',
            primaryLabel: 'Написать бизнесу',
            onPrimary: () => Navigator.pushReplacement(
              context,
              platformRoute(
                ConversationsScreen(
                  businessId: widget.businessId,
                  businessName: widget.businessName,
                ),
              ),
            ),
            secondaryLabel: 'Назад',
            onSecondary: () => Navigator.maybePop(context),
          )
        : ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                widget.businessName,
                style: context.appTheme.text.screenTitle,
              ),
              const SizedBox(height: 16),
              Text('Услуга', style: context.appTheme.text.title),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: services
                    .map<Widget>(
                      (item) => LiquidGlassButton(
                        label: _serviceLabel(item),
                        selected: service == item,
                        onTap: () {
                          service = item;
                          changeSelection();
                        },
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 18),
              Text('Локация', style: context.appTheme.text.title),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: locations
                    .map<Widget>(
                      (item) => LiquidGlassButton(
                        label: item['name'],
                        selected: location == item,
                        onTap: () {
                          location = item;
                          changeSelection();
                        },
                      ),
                    )
                    .toList(),
              ),
              if (staff.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text('Специалист', style: context.appTheme.text.title),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: staff
                      .map<Widget>(
                        (item) => LiquidGlassButton(
                          label: item['displayName'],
                          selected: teamMember == item,
                          onTap: () {
                            teamMember = item;
                            changeSelection();
                          },
                        ),
                      )
                      .toList(),
                ),
              ],
              const SizedBox(height: 18),
              Text('Дата', style: context.appTheme.text.title),
              const SizedBox(height: 8),
              LiquidGlassDatePicker(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: List.generate(7, (index) {
                      final date = DateTime.now().add(
                        Duration(days: index + 1),
                      );
                      return Padding(
                        padding: const EdgeInsets.only(right: 7),
                        child: LiquidGlassButton(
                          label: '${date.day}.${date.month}',
                          selected:
                              date.year == selectedDate.year &&
                              date.month == selectedDate.month &&
                              date.day == selectedDate.day,
                          onTap: () {
                            selectedDate = date;
                            changeSelection();
                          },
                        ),
                      );
                    }),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text('Количество гостей', style: context.appTheme.text.title),
              const SizedBox(height: 8),
              Wrap(
                spacing: 7,
                children: List.generate(
                  6,
                  (index) => LiquidGlassButton(
                    label: '${index + 1}',
                    selected: partySize == index + 1,
                    onTap: () {
                      partySize = index + 1;
                      changeSelection();
                    },
                  ),
                ),
              ),
              const SizedBox(height: 18),
              LiquidGlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _serviceLabel(service),
                      style: context.appTheme.text.title,
                    ),
                    Text(
                      location['name']?.toString() ?? 'Локация',
                      style: context.appTheme.text.caption,
                    ),
                    const SizedBox(height: 14),
                    if (slots.isEmpty)
                      Text(
                        'На выбранную дату нет свободных слотов. Попробуйте другую дату или уменьшите число гостей.',
                        style: context.appTheme.text.body,
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: slots
                            .map<Widget>(
                              (s) => LiquidGlassTimeSlot(
                                label: DateTime.parse(
                                  s['startsAt'],
                                ).toLocal().toString().substring(11, 16),
                                selected: slot == s,
                                onTap: () {
                                  slot = s;
                                  pricePreview();
                                },
                              ),
                            )
                            .toList(),
                      ),
                  ],
                ),
              ),
              if (coupons.isNotEmpty) ...[
                Text('Купон', style: context.appTheme.text.title),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    LiquidGlassButton(
                      label: 'Без купона',
                      selected: coupon == null,
                      onTap: () {
                        coupon = null;
                        pricePreview();
                      },
                    ),
                    ...coupons.map<Widget>(
                      (item) => LiquidGlassButton(
                        label: _couponLabel(item),
                        selected: coupon == item,
                        onTap: () {
                          coupon = item;
                          pricePreview();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
              ],
              if (preview != null)
                LiquidGlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Стоимость', style: context.appTheme.text.title),
                      const SizedBox(height: 8),
                      Text(
                        'До скидки: ${preview['subtotalMinor'] / 100} ${preview['currency']}',
                        style: context.appTheme.text.body,
                      ),
                      Text(
                        'Скидка: ${preview['discountMinor'] / 100} ${preview['currency']}',
                        style: context.appTheme.text.caption,
                      ),
                      Text(
                        'Итого: ${preview['totalMinor'] / 100} ${preview['currency']}',
                        style: context.appTheme.text.title,
                      ),
                    ],
                  ),
                ),
              LiquidGlassButton(
                label: 'Подтвердить бронирование',
                onTap: slot == null ? null : book,
              ),
            ],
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

String _localizedMapText(dynamic value, String fallback) {
  if (value is Map) {
    final map = value.map((k, v) => MapEntry(k.toString(), v));
    final picked =
        map['ru'] ?? map['en'] ?? map['zh-Hans'] ??
        (map.values.isEmpty ? null : map.values.first);
    if (picked != null && picked.toString().trim().isNotEmpty) {
      return picked.toString();
    }
  } else if (value != null && value.toString().trim().isNotEmpty) {
    return value.toString();
  }
  return fallback;
}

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
