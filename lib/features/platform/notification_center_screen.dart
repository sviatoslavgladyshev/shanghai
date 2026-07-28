import 'package:flutter/widgets.dart';

import '../../core/theme/theme.dart';
import '../../data/platform/platform_api.dart';
import '../../data/platform/platform_models.dart';
import '../../services/push_notification_service.dart';
import 'liquid_platform_ui.dart';
import 'platform_error_widgets.dart';
import 'platform_page_shell.dart';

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
  Widget build(BuildContext context) => PlatformPageShell(
    'Уведомления',
    FutureBuilder<List<NotificationSummary>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return platformErrorWidget(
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
