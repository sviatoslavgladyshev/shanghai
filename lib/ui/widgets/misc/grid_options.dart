import 'package:flutter/widgets.dart';
import '../../../core/theme/theme.dart';
import '../../../core/theme/dimens.dart';

// SELF-IMPORT REMOVED: import '../ui/widgets/misc/grid_options.dart';
class OptionGrid extends StatelessWidget {
  final List<Widget> children;
  final int crossAxisCount;
  final double spacing;
  final double childAspectRatio;

  const OptionGrid({
    super.key,
    required this.children,
    this.crossAxisCount = 2,
    this.spacing = AppDimens.gapM,
    this.childAspectRatio = 1.2,
  });

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += crossAxisCount) {
      final rowChildren = <Widget>[];
      for (var j = 0; j < crossAxisCount; j++) {
        if (i + j < children.length) {
          rowChildren.add(Expanded(child: children[i + j]));
        } else {
          rowChildren.add(const Expanded(child: SizedBox()));
        }
        if (j < crossAxisCount - 1) {
          rowChildren.add(SizedBox(width: spacing));
        }
      }
      if (i > 0) rows.add(SizedBox(height: spacing));
      rows.add(Row(children: rowChildren));
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppDimens.gapM),
      child: Column(mainAxisSize: MainAxisSize.min, children: rows),
    );
  }
}
