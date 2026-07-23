import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import '../../../core/theme/theme.dart';

/// A circular spinner widget backed by [FCircularProgress].
///
/// [size] and [color] are supported for explicit overrides (e.g. inside buttons).
/// When [color] is null the spinner inherits its color from the nearest [FTheme].
class CustomLoader extends StatelessWidget {
  final double size;
  final Color? color;
  final double strokeWidth;
  final String? message;

  const CustomLoader({
    super.key,
    this.size = 48.0,
    this.color,
    this.strokeWidth = 4.0,
    this.message,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final resolvedColor = color ?? theme.textPrimary;

    final spinner = FCircularProgress(
      style: FCircularProgressStyle(
        iconStyle: IconThemeData(color: resolvedColor, size: size),
      ),
    );

    if (message == null) return SizedBox.square(dimension: size, child: spinner);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(dimension: size, child: spinner),
        SizedBox(height: AppDimens.gapM),
        Text(
          message!,
          style: AppTextStyles.body.copyWith(color: theme.textSecondary),
        ),
      ],
    );
  }
}
