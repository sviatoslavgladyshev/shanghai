import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';
import '../../../core/theme/theme.dart';

class ImageCard extends StatefulWidget {
  final String imageAssetPath;
  final String? label;
  final bool isSelected;
  final VoidCallback? onTap;
  final bool liquidGlass;
  final bool sharedGlassLayer;
  final BoxFit imageFit;
  final double imageScale;
  final Alignment imageAlignment;
  final double aspectRatio;

  const ImageCard({
    super.key,
    required this.imageAssetPath,
    this.label,
    this.isSelected = false,
    this.onTap,
    this.liquidGlass = false,
    this.sharedGlassLayer = false,
    this.imageFit = BoxFit.cover,
    this.imageScale = 1.0,
    this.imageAlignment = Alignment.center,
    this.aspectRatio = 1.0,
  });

  @override
  State<ImageCard> createState() => _ImageCardState();
}

class _ImageCardState extends State<ImageCard> {
  bool _pressed = false;

  bool get liquidGlass => widget.liquidGlass;
  bool get isSelected => widget.isSelected;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final radius = BorderRadius.circular(AppDimens.imageRadius);
    final imageAssetPath = widget.imageAssetPath;
    final label = widget.label;
    final imageFit = widget.imageFit;
    final imageScale = widget.imageScale;
    final imageAlignment = widget.imageAlignment;
    final aspectRatio = widget.aspectRatio;
    final card = AspectRatio(
      aspectRatio: aspectRatio,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: theme.card, borderRadius: radius),
        foregroundDecoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(
            color: isSelected ? theme.primary : theme.border,
            width: isSelected ? 2.0 : 1.0,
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
              child: Transform.scale(
                scale: imageScale,
                alignment: imageAlignment,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final dpr = MediaQuery.devicePixelRatioOf(context);

                    return Image.asset(
                      imageAssetPath,
                      fit: imageFit,
                      alignment: imageAlignment,
                      cacheWidth: _cacheExtent(
                        _longestExtent(constraints),
                        dpr,
                        imageScale,
                      ),
                      filterQuality: FilterQuality.medium,
                      gaplessPlayback: true,
                      frameBuilder:
                          (context, child, frame, wasSynchronouslyLoaded) {
                            if (wasSynchronouslyLoaded || frame != null) {
                              return child;
                            }
                            return ColoredBox(color: theme.card);
                          },
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: theme.card,
                        child: Center(
                          child: HugeIcon(
                            icon: HugeIcons.strokeRoundedImageNotFound01,
                            color: theme.textSecondary,
                            size: 20,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            if (liquidGlass)
              Positioned.fill(
                child: LiquidGlass.withOwnLayer(
                  settings: LiquidGlassSettings(
                    thickness: isSelected ? 14 : 6,
                    blur: 0,
                    glassColor: isSelected
                        ? theme.primary.withValues(alpha: 0.24)
                        : const Color(0x1F000000),
                    lightIntensity: theme.isDark ? 1.04 : 1.2,
                    ambientStrength: theme.isDark ? 0.36 : 0.24,
                    saturation: 1.05,
                  ),
                  shape: const LiquidRoundedSuperellipse(borderRadius: 0),
                  child: const SizedBox.expand(),
                ),
              ),
            if (label != null)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 28, 12, 12),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x00000000),
                        Color(0xB8000000),
                        Color(0xF2000000),
                      ],
                    ),
                  ),
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: Color(0xFFFFFFFF),
                      fontSize: 16,
                      height: 1.05,
                      fontWeight: FontWeight.w800,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            if (isSelected)
              Positioned(
                top: 10,
                right: 10,
                child: Container(
                  width: 34,
                  height: 34,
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
                      color: Color(0xFFFFFFFF),
                      size: 22,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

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
        scale: _pressed ? 0.96 : 1.0,
        duration: AppMotion.tap,
        curve: AppMotion.emphasize,
        child: _wrapInGlass(context, card),
      ),
    );
  }

  Widget _wrapInGlass(BuildContext context, Widget child) {
    if (!liquidGlass) return child;

    final theme = context.appTheme;
    const radius = 16.0;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: theme.glassShadow(),
            blurRadius: theme.isDark ? 18 : 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: isSelected
              ? theme.primary
              : theme.isDark
              ? const Color(0x48FFFFFF)
              : theme.glassBorder,
          width: isSelected ? 1.6 : 0.9,
        ),
      ),
      child: IntrinsicHeight(
        child: widget.sharedGlassLayer
            ? LiquidGlass(
                shape: const LiquidRoundedSuperellipse(borderRadius: radius),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: child,
                ),
              )
            : LiquidGlass.withOwnLayer(
                settings: LiquidGlassSettings(
                  thickness: 20,
                  blur: 16,
                  glassColor: isSelected
                      ? theme.primary.withValues(alpha: 0.22)
                      : theme.isDark
                      ? const Color(0x22000000)
                      : theme.glassCard,
                  lightIntensity: theme.isDark
                      ? 1.06
                      : theme.glassLightIntensity,
                  ambientStrength: theme.isDark
                      ? 0.46
                      : theme.glassAmbientStrength,
                  saturation: theme.isDark ? 1.08 : 1.18,
                ),
                shape: const LiquidRoundedSuperellipse(borderRadius: radius),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: child,
                ),
              ),
      ),
    );
  }

  static int? _cacheExtent(double logicalExtent, double dpr, double scale) {
    if (!logicalExtent.isFinite || logicalExtent <= 0) return null;
    final physicalExtent = (logicalExtent * dpr * scale).ceil();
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
