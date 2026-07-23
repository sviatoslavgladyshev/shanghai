import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../core/theme/theme.dart';

class ScaleImageCard extends StatefulWidget {
  final String imageAssetPath;
  final String label;
  final String subtitle;
  final bool isSelected;
  final VoidCallback? onTap;

  const ScaleImageCard({
    super.key,
    required this.imageAssetPath,
    required this.label,
    required this.subtitle,
    this.isSelected = false,
    this.onTap,
  });

  @override
  State<ScaleImageCard> createState() => _ScaleImageCardState();
}

class _ScaleImageCardState extends State<ScaleImageCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final imageAssetPath = widget.imageAssetPath;
    final label = widget.label;
    final subtitle = widget.subtitle;
    final isSelected = widget.isSelected;
    return GestureDetector(
      onTapDown: (_) {
        HapticFeedback.lightImpact();
        setState(() => _pressed = true);
      },
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap?.call();
      },
      onTapCancel: () => setState(() => _pressed = false),
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _pressed ? 0.96 : (isSelected ? 0.98 : 1),
        duration: AppMotion.tap,
        curve: AppMotion.emphasize,
        child: AspectRatio(
          aspectRatio: 2.35,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppDimens.radiusM),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppDimens.radiusM),
                border: Border.all(
                  color: isSelected ? theme.primary : theme.border,
                  width: isSelected ? 2 : 1,
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: isSelected ? 1.0 : 0.0),
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOut,
                    builder: (context, t, child) {
                      if (t >= 1.0) return child!;
                      final s = 1.0 - t;
                      return ColorFiltered(
                        colorFilter: ColorFilter.matrix([
                          0.2126 + 0.7874 * t,
                          0.7152 * s,
                          0.0722 * s,
                          0,
                          0,
                          0.2126 * s,
                          0.7152 + 0.2848 * t,
                          0.0722 * s,
                          0,
                          0,
                          0.2126 * s,
                          0.7152 * s,
                          0.0722 + 0.9278 * t,
                          0,
                          0,
                          0,
                          0,
                          0,
                          1,
                          0,
                        ]),
                        child: child!,
                      );
                    },
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final dpr = MediaQuery.devicePixelRatioOf(context);

                        return Image.asset(
                          imageAssetPath,
                          fit: BoxFit.cover,
                          alignment: Alignment.centerRight,
                          cacheWidth: _cacheExtent(
                            _longestExtent(constraints),
                            dpr,
                          ),
                          filterQuality: FilterQuality.medium,
                          gaplessPlayback: true,
                        );
                      },
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          Color(0xE6000000),
                          Color(0xB0000000),
                          Color(0x30000000),
                          Color(0x00000000),
                        ],
                        stops: [0, 0.42, 0.68, 1],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 132, 14),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.sectionTitle.copyWith(
                              color: const Color(0xFFFFFFFF),
                              fontSize: 16,
                              height: 1.05,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption.copyWith(
                              color: const Color(0xE6FFFFFF),
                              fontSize: 12,
                              height: 1.12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (isSelected)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: const BoxDecoration(
                          color: Color(0xFF111111),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Color(0xAA000000),
                              blurRadius: 10,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Center(
                          child: HugeIcon(
                            icon: HugeIcons.strokeRoundedTick02,
                            color: const Color(0xFFFFFFFF),
                            size: 21,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static int? _cacheExtent(double logicalExtent, double dpr) {
    if (!logicalExtent.isFinite || logicalExtent <= 0) return null;
    final physicalExtent = (logicalExtent * dpr).ceil();
    return physicalExtent.clamp(64, 1200).toInt();
  }

  static double _longestExtent(BoxConstraints constraints) {
    final width = constraints.maxWidth;
    final height = constraints.maxHeight;
    if (!width.isFinite) return height;
    if (!height.isFinite) return width;
    return width > height ? width : height;
  }
}
