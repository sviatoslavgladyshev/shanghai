import 'dart:ui' show ImageFilter;

import 'package:flutter/widgets.dart';

/// A thin frosted strip pinned over the top of scrollable content.
///
/// The blur is strongest near the top chrome and fades out toward the bottom
/// edge, so scrolling content does not look washed out below the status area.
class ScrollBlurOverlay extends StatelessWidget {
  final double height;
  final Color tintColor;
  final double sigma;
  final double maxTintOpacity;

  const ScrollBlurOverlay({
    super.key,
    required this.height,
    required this.tintColor,
    this.sigma = 8,
    this.maxTintOpacity = 0.75,
  });

  @override
  Widget build(BuildContext context) {
    if (height <= 0) return const SizedBox.shrink();

    return IgnorePointer(
      child: ClipRect(
        child: SizedBox(
          height: height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Single backdrop blur pass, faded out top-to-bottom via a
              // shader mask. This gives the same progressive frosted-glass
              // look as stacking multiple BackdropFilters, but at the cost
              // of one blur + one mask layer instead of N blur layers.
              ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (bounds) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFFFFF), Color(0x00FFFFFF)],
                ).createShader(bounds),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                  child: const SizedBox.expand(),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      tintColor.withValues(alpha: maxTintOpacity),
                      tintColor.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
