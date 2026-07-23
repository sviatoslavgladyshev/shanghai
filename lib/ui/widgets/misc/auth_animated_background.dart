import 'package:flutter/widgets.dart';
import 'package:lottie/lottie.dart';

import '../../../core/theme/theme.dart';

class AtenoAuthAnimatedBackground extends StatefulWidget {
  const AtenoAuthAnimatedBackground({
    super.key,
    this.showLottie = true,
    this.lottieFadeDuration = AppMotion.hero,
    this.bottomScrimOpacity = 0.35,
    this.repeat = true,
  });

  final bool showLottie;
  final Duration lottieFadeDuration;
  final double bottomScrimOpacity;

  /// Whether the Lottie animation loops forever or plays once and holds on
  /// its last frame. The source files are raster-image-backed (embedded
  /// PNGs), so every repaint while looping recomposites large bitmaps
  /// underneath this screen's liquid-glass blur surfaces, which must then
  /// re-sample that backdrop every frame too — set to false on screens with
  /// heavy glass/blur content to stop that ongoing cost once the intro has
  /// played.
  final bool repeat;

  @override
  State<AtenoAuthAnimatedBackground> createState() =>
      _AtenoAuthAnimatedBackgroundState();
}

class _AtenoAuthAnimatedBackgroundState
    extends State<AtenoAuthAnimatedBackground> {
  bool _showLottie = false;

  @override
  void initState() {
    super.initState();
    if (!widget.showLottie) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _showLottie = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.appTheme.isDark;
    final lottieAsset = isDark
        ? 'assets/backgorund/ai background dark.json'
        : 'assets/backgorund/ai background.json';
    final fallbackColor = isDark
        ? const Color(0xFF101010)
        : const Color(0xFFF7F7F4);

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: fallbackColor),
        if (widget.showLottie)
          AnimatedOpacity(
            opacity: _showLottie ? 1 : 0,
            duration: widget.lottieFadeDuration,
            curve: AppMotion.standard,
            child: RepaintBoundary(
              child: Lottie.asset(
                lottieAsset,
                fit: BoxFit.cover,
                repeat: widget.repeat,
              ),
            ),
          ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0.0, 0.72, 1.0],
              colors: [
                const Color(0x1A000000),
                const Color(0x00000000),
                const Color(
                  0xFF000000,
                ).withValues(alpha: widget.bottomScrimOpacity),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
