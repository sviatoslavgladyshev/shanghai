import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../core/auth/cognito_auth_service.dart';
import '../../../core/theme/theme.dart';
import '../../widgets/misc/button_custom.dart';
import '../../widgets/misc/slide_route.dart';

Future<void> showAuthRequiredPrompt(
  BuildContext context, {
  required String title,
  required String message,
}) {
  return Navigator.of(context).push(
    FadeOverlayRoute<void>(
      builder: (_) => AuthRequiredPrompt(title: title, message: message),
    ),
  );
}

class AuthRequiredPrompt extends StatelessWidget {
  final String title;
  final String message;

  const AuthRequiredPrompt({
    super.key,
    required this.title,
    required this.message,
  });

  Future<void> _handleSignIn(BuildContext context) async {
    await CognitoAuthService.instance.exitGuestMode();
    if (!context.mounted) return;
    Navigator.of(context).pop();
    Navigator.of(
      context,
      rootNavigator: true,
    ).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final text = context.appText;

    return GestureDetector(
      onTap: () => Navigator.of(context).pop(),
      child: ColoredBox(
        color: const Color(0x99000000),
        child: Center(
          child: GestureDetector(
            onTap: () {},
            child: Container(
              width: 340,
              margin: const EdgeInsets.all(AppDimens.gapL),
              padding: const EdgeInsets.all(AppDimens.gapL),
              decoration: AppDecorations.card(
                theme: theme,
                radius: AppDimens.radiusXL,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: theme.primary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: HugeIcon(
                      icon: HugeIcons.strokeRoundedUserAdd01,
                      size: 24,
                      color: theme.primary,
                    ),
                  ),
                  const SizedBox(height: AppDimens.gapM),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: text.title.copyWith(
                      color: theme.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppDimens.gapS),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: text.body.copyWith(
                      color: theme.textSecondary,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: AppDimens.gapL),
                  AtenoButton(
                    label: 'Войти',
                    icon: HugeIcons.strokeRoundedArrowRight01,
                    onTap: () => _handleSignIn(context),
                  ),
                  const SizedBox(height: AppDimens.gapS),
                  AtenoButton(
                    label: 'Не сейчас',
                    variant: ButtonVariant.secondary,
                    onTap: () => Navigator.of(context).pop(),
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
