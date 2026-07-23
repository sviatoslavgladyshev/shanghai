import 'package:flutter/widgets.dart';

import '../../../core/theme/theme.dart';

class DynamicGrid<T> extends StatelessWidget {
  final List<T> options;
  final int crossAxisCount;
  final double spacing;
  final double? childAspectRatio;
  final EdgeInsetsGeometry padding;
  final bool scrollable;
  final Widget Function(T item) itemBuilder;

  const DynamicGrid({
    super.key,
    required this.options,
    required this.itemBuilder,
    this.crossAxisCount = 2,
    this.spacing = 10.0,
    this.childAspectRatio,
    this.padding = const EdgeInsets.fromLTRB(16, 0, 16, 40),
    this.scrollable = true,
  });

  @override
  Widget build(BuildContext context) {
    final rowCount = (options.length / crossAxisCount).ceil();

    final grid = Padding(
      padding: padding,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int rowIndex = 0; rowIndex < rowCount; rowIndex++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (
                  int colIndex = 0;
                  colIndex < crossAxisCount;
                  colIndex++
                ) ...[
                  _buildCell(rowIndex * crossAxisCount + colIndex),
                  if (colIndex < crossAxisCount - 1) SizedBox(width: spacing),
                ],
              ],
            ),
            if (rowIndex < rowCount - 1) SizedBox(height: spacing),
          ],
        ],
      ),
    );

    if (!scrollable) return grid;

    return SingleChildScrollView(
      physics: AppScrollBehavior.physics,
      child: grid,
    );
  }

  Widget _buildCell(int index) {
    if (index >= options.length) {
      return const Expanded(child: SizedBox.shrink());
    }

    Widget cell = itemBuilder(options[index]);

    if (childAspectRatio != null) {
      cell = AspectRatio(aspectRatio: childAspectRatio!, child: cell);
    }

    return Expanded(child: cell);
  }
}
