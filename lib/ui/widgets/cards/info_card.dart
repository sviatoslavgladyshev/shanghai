import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';
import '../../../core/theme/theme.dart';

class InfoCard extends StatelessWidget {
  final List<InfoCardRow> rows;

  const InfoCard({super.key, required this.rows});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppDimens.radiusL),
        boxShadow: [
          BoxShadow(
            color: theme.glassShadow(),
            blurRadius: theme.isDark ? 22 : 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppDimens.radiusL),
        border: Border.all(color: theme.glassBorder, width: 0.9),
      ),
      child: LiquidGlass.withOwnLayer(
        settings: LiquidGlassSettings(
          thickness: theme.isDark ? 24 : 18,
          blur: theme.isDark ? 20 : 18,
          glassColor: theme.glassCard,
          lightIntensity: theme.glassLightIntensity,
          ambientStrength: theme.glassAmbientStrength,
          saturation: theme.isDark ? 1.1 : 1.18,
        ),
        shape: LiquidRoundedSuperellipse(borderRadius: AppDimens.radiusL),
        clipBehavior: Clip.none,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppDimens.radiusL),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                for (int i = 0; i < rows.length; i++) ...[
                  if (i > 0) ...[
                    const SizedBox(height: 12),
                    Container(height: 1, color: theme.border),
                    const SizedBox(height: 12),
                  ],
                  _buildRow(context, rows[i], theme),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRow(BuildContext context, InfoCardRow row, AppThemeData theme) {
    return Row(
      children: [
        HugeIcon(
          icon: row.icon,
          size: AppDimens.iconSizeL,
          color: theme.textSecondary,
        ),
        const SizedBox(width: 12),
        Text(
          row.label,
          style: AppTextStyles.body.copyWith(color: theme.textSecondary),
        ),
        const Spacer(),
        Text(
          row.value,
          style: AppTextStyles.body.copyWith(
            color: theme.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class InfoCardRow {
  final List<List<dynamic>> icon;
  final String label;
  final String value;

  const InfoCardRow({
    required this.icon,
    required this.label,
    required this.value,
  });
}
