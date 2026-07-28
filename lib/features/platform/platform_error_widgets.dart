import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/theme/theme.dart';
import 'liquid_platform_ui.dart';

Widget platformErrorWidget(
  BuildContext context,
  Object? error,
  VoidCallback retry,
) => Center(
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

Widget platformUnavailableFeature(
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
