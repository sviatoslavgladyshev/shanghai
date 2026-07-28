import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/auth/cognito_auth_service.dart';
import '../../core/theme/theme.dart';
import '../../data/platform/platform_api.dart';
import '../../services/push_notification_service.dart';
import 'coupon_screens.dart';
import 'liquid_platform_ui.dart';
import 'messaging_screens.dart';
import 'my_bookings_screen.dart';
import 'notification_center_screen.dart';
import 'platform_page_shell.dart';
import 'platform_route.dart';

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
    return PlatformPageShell(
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
