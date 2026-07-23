import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import '../../../core/theme/theme.dart';

/// A shadcn-style loader backed by [FCircularProgress].
///
/// - [size] controls the spinner size.
/// - [message] shows an optional label to the right of the spinner.
/// - [color] overrides the spinner color (defaults to the current theme primary).
/// - [strokeWidth] is kept for API compatibility but not used by ForUI.
/// - [surface] when true wraps the spinner in a subtle card surface.
class ShadLoader extends StatelessWidget {
  final double size;
  final String? message;
  final Color? color;
  final double strokeWidth;
  final bool surface;

  const ShadLoader({
    super.key,
    this.size = 36.0,
    this.message,
    this.color,
    this.strokeWidth = 3.0,
    this.surface = true,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedColor = color ?? context.appTheme.primary;

    final spinner = FCircularProgress(
      style: FCircularProgressStyle(
        iconStyle: IconThemeData(color: resolvedColor, size: size),
      ),
    );

    final content = message == null
        ? spinner
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              spinner,
              SizedBox(width: AppDimens.gapM),
              Flexible(
                child: Text(
                  message!,
                  style: AppTextStyles.body.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );

    if (!surface) return content;

    return FCard.raw(
      child: Padding(
        padding: message == null
            ? const EdgeInsets.all(12)
            : const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
        child: content,
      ),
    );
  }
}
