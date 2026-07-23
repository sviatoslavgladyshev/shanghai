import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import '../../../core/theme/theme.dart';

/// Small inline spinner backed by [FCircularProgress].
class SmallSpinner extends StatelessWidget {
  final Color? color;
  final double size;
  final double strokeWidth;

  const SmallSpinner({
    super.key,
    this.color,
    this.size = 14.0,
    this.strokeWidth = 2.0,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedColor = color ?? context.appTheme.primary;
    return FCircularProgress(
      style: FCircularProgressStyle(
        iconStyle: IconThemeData(color: resolvedColor, size: size),
      ),
    );
  }
}
