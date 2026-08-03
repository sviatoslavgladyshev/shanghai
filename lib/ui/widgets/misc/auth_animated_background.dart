import 'dart:async';

import 'package:flutter/foundation.dart';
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
    this.forceDark,
  });

  static const lightAsset = 'assets/backgorund/ai background.json';
  static const darkAsset = 'assets/backgorund/ai background dark.json';

  final bool showLottie;
  final Duration lottieFadeDuration;
  final double bottomScrimOpacity;

  /// When set, ignores [AppTheme.isDark] and picks the light/dark Lottie.
  /// Auth intro is always dark-styled, so pass `true` there.
  final bool? forceDark;

  /// Whether the Lottie animation loops forever or plays once and holds on
  /// its last frame. The source files are raster-image-backed (embedded
  /// PNGs), so every repaint while looping recomposites large bitmaps
  /// underneath this screen's liquid-glass blur surfaces, which must then
  /// re-sample that backdrop every frame too — set to false on screens with
  /// heavy glass/blur content to stop that ongoing cost once the intro has
  /// played.
  final bool repeat;

  /// Warm the shared Lottie cache off the UI isolate. Safe to call during
  /// bootstrap / session check so the auth screen can paint immediately.
  static Future<void> precache({bool dark = true, AssetBundle? bundle}) {
    final assetName = dark ? darkAsset : lightAsset;
    return AssetLottie(
      assetName,
      bundle: bundle,
      backgroundLoading: true,
    ).load();
  }

  @override
  State<AtenoAuthAnimatedBackground> createState() =>
      _AtenoAuthAnimatedBackgroundState();
}

class _AtenoAuthAnimatedBackgroundState
    extends State<AtenoAuthAnimatedBackground> {
  bool _showLottie = false;
  Object? _loadError;

  String _assetFor(BuildContext context) {
    final forceDark = widget.forceDark;
    final isDark = forceDark ?? context.appTheme.isDark;
    return isDark
        ? AtenoAuthAnimatedBackground.darkAsset
        : AtenoAuthAnimatedBackground.lightAsset;
  }

  Color _fallbackFor(BuildContext context) {
    final forceDark = widget.forceDark;
    final isDark = forceDark ?? context.appTheme.isDark;
    return isDark ? const Color(0xFF101010) : const Color(0xFFF7F7F4);
  }

  void _onLoaded(LottieComposition composition) {
    if (!mounted || _showLottie) return;
    setState(() {
      _showLottie = true;
      _loadError = null;
    });
  }

  void _onError(Object error, StackTrace? stackTrace) {
    if (kDebugMode) {
      debugPrint('Auth Lottie background failed: $error');
    }
    if (!mounted) return;
    setState(() => _loadError = error);
  }

  @override
  Widget build(BuildContext context) {
    final lottieAsset = _assetFor(context);
    final fallbackColor = _fallbackFor(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: fallbackColor),
        if (widget.showLottie && _loadError == null)
          AnimatedOpacity(
            opacity: _showLottie ? 1 : 0,
            duration: widget.lottieFadeDuration,
            curve: AppMotion.standard,
            child: Lottie.asset(
              lottieAsset,
              fit: BoxFit.cover,
              repeat: widget.repeat,
              // 4.6MB JSON + embedded ~1600px PNGs — parse off the UI isolate.
              backgroundLoading: true,
              // Composition is 24fps; cap so decode/paint stays affordable.
              frameRate: const FrameRate(12),
              filterQuality: FilterQuality.low,
              addRepaintBoundary: true,
              onLoaded: _onLoaded,
              errorBuilder: (context, error, stackTrace) {
                // Schedule so we don't call setState during build.
                scheduleMicrotask(() => _onError(error, stackTrace));
                return const SizedBox.expand();
              },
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
