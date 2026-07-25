import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:hugeicons/hugeicons.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/auth/cognito_auth_service.dart';
import '../../core/theme/theme.dart';
import '../../data/platform/platform_api.dart';
import '../../data/platform/platform_models.dart';
import '../../services/push_notification_service.dart';
import 'liquid_platform_ui.dart';

PageRoute<T> platformRoute<T>(Widget page) => PageRouteBuilder<T>(
  transitionDuration: const Duration(milliseconds: 360),
  reverseTransitionDuration: const Duration(milliseconds: 260),
  pageBuilder: (_, a, _) => FadeTransition(
    opacity: CurvedAnimation(parent: a, curve: Curves.easeOutCubic),
    child: page,
  ),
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
            ? const Center(child: Text('У вас пока нет бронирований'))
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
  const BookingDetailScreen(this.id, {super.key});
  @override
  State<BookingDetailScreen> createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends State<BookingDetailScreen> {
  final api = PlatformApi();
  dynamic booking;
  bool loading = true;
  String? error;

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
    'Детали бронирования',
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
              LiquidGlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('История статуса', style: context.appTheme.text.title),
                    const SizedBox(height: 10),
                    ...(booking['history'] as List).map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          '• ${item['next_status']} · ${item['created_at']}',
                          style: context.appTheme.text.caption,
                        ),
                      ),
                    ),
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
    'Купоны',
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
          return const Center(child: Text('Активных купонов пока нет'));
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
        return ListView(
          padding: const EdgeInsets.all(16),
          children: s.data!
              .map(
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
                      ],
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

class ConversationsScreen extends StatefulWidget {
  final String? businessId;
  final String? businessName;
  const ConversationsScreen({super.key, this.businessId, this.businessName});
  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  final api = PlatformApi();
  late Future<List<ConversationSummary>> future;
  Timer? poller;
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
        if (mounted) _openCompose();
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
  Widget build(BuildContext context) => _Page(
    'Сообщения',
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
        final items = s.data!;
        if (items.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Пока нет диалогов'),
                if (widget.businessId != null) ...[
                  const SizedBox(height: 12),
                  LiquidGlassButton(
                    label: 'Написать бизнесу',
                    onTap: _openCompose,
                  ),
                ],
              ],
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: items
              .map(
                (c) => GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    platformRoute(ConversationScreen(c.id)),
                  ),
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
                                c.lastMessage,
                                maxLines: 2,
                                style: context.appTheme.text.caption,
                              ),
                            ],
                          ),
                        ),
                        LiquidGlassUnreadBadge(c.unreadCount),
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
  String? error;

  @override
  void dispose() {
    controller.dispose();
    focusNode.dispose();
    super.dispose();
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
  List<dynamic> messages = [];
  final List<String> attachmentIds = [];
  bool loading = true;
  Timer? poller;
  @override
  void initState() {
    super.initState();
    load();
    poller = Timer.periodic(
      const Duration(seconds: 4),
      (_) => load(silent: true),
    );
  }

  @override
  void dispose() {
    poller?.cancel();
    controller.dispose();
    focusNode.dispose();
    super.dispose();
  }

  Future<void> load({bool silent = false}) async {
    messages = await api.get('/conversations/${widget.id}/messages');
    if (mounted) setState(() => loading = false);
    await api.post('/conversations/${widget.id}/read');
  }

  Future<void> send() async {
    final text = controller.text.trim();
    if (text.isEmpty) return;
    controller.clear();
    await api.post(
      '/conversations/${widget.id}/messages',
      body: {
        'body': text,
        'clientMessageId':
            'mobile-${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(9999)}',
        'attachmentIds': attachmentIds,
      },
    );
    attachmentIds.clear();
    await load();
  }

  Future<void> attachImage() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 88,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    final mimeType = file.mimeType ?? 'image/jpeg';
    final result = await api.post(
      '/conversations/${widget.id}/attachments/presign',
      body: {
        'fileName': file.name,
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
    attachmentIds.add(result['attachmentId']);
    if (mounted) setState(() {});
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

  @override
  Widget build(BuildContext context) => _Page(
    'Диалог',
    Column(
      children: [
        Expanded(
          child: loading
              ? const Center(child: Text('Загрузка…'))
              : ListView(
                  reverse: true,
                  padding: const EdgeInsets.all(16),
                  children: messages
                      .map(
                        (m) => LiquidGlassMessageBubble(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if ((m['body'] ?? '').toString().isNotEmpty)
                                Text(
                                  m['body'],
                                  style: context.appTheme.text.body,
                                ),
                              ...(m['attachments'] as List? ?? []).map(
                                (attachment) => Padding(
                                  padding: const EdgeInsets.only(top: 7),
                                  child: Text(
                                    '📎 ${attachment['file_name']}',
                                    style: context.appTheme.text.caption,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${m['sender_role']} · ${m['sent_at']}',
                                style: context.appTheme.text.caption,
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                ),
        ),
        LiquidGlassMessageComposer(
          child: Column(
            children: [
              if (attachmentIds.isNotEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Вложений: ${attachmentIds.length}',
                    style: context.appTheme.text.caption,
                  ),
                ),
              Row(
                children: [
                  LiquidGlassButton(label: 'Фото', onTap: attachImage),
                  const SizedBox(width: 8),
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
                  LiquidGlassButton(label: 'Отправить', onTap: send),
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
            ...snapshot.data!.map(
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
    await api.post(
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
    if (mounted) {
      Navigator.pushReplacement(
        context,
        platformRoute(const MyBookingsScreen()),
      );
    }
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
                        label:
                            item['name']['ru'] ??
                            item['name']['en'] ??
                            'Услуга',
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
                      service['name']['ru'] ?? service['name']['en'],
                      style: context.appTheme.text.title,
                    ),
                    Text(
                      location['name'],
                      style: context.appTheme.text.caption,
                    ),
                    const SizedBox(height: 14),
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
                        label:
                            item['title']['ru'] ??
                            item['title']['en'] ??
                            'Купон',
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
