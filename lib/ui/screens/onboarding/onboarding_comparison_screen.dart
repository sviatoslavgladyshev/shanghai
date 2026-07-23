// File: lib/components/onboarding_pages/comparison_onboarding.dart

import 'dart:ui' as ui;
import 'package:flutter/widgets.dart';
import '../../widgets/buttons/liquid_glass_cta_button.dart';
import '../../widgets/misc/logo_ateno.dart';
import '../../../core/theme/theme.dart';
import 'onboarding_step_scaffold.dart';

class ComparisonOnboarding extends StatefulWidget {
  final VoidCallback onContinue;
  final String? noticeMessage;

  const ComparisonOnboarding({
    super.key,
    required this.onContinue,
    this.noticeMessage,
  });

  @override
  State<ComparisonOnboarding> createState() => _ComparisonOnboardingState();
}

class _ComparisonOnboardingState extends State<ComparisonOnboarding>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  // The signature Apple Intelligence iridescent color palette
  final List<Color> aiColors = const [
    Color(0xFF33C1FF), // Cyan
    Color(0xFFBF5AF2), // Purple
    Color(0xFFFF2D55), // Pink
    Color(0xFFFF9500), // Orange
  ];

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    );

    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutQuart,
    );

    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) {
        _controller.forward();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final text = context.appText;
    final graphHeight = (MediaQuery.sizeOf(context).height * 0.42)
        .clamp(280.0, 360.0)
        .toDouble();

    return OnboardingStepScaffold(
      contentPadding: const EdgeInsets.fromLTRB(
        AppDimens.gapL,
        48,
        AppDimens.gapL,
        AppDimens.gapXL,
      ),
      footer: LiquidGlassCtaButton(
        text: 'Get Started',
        light: theme.isDark,
        borderRadius: 26,
        solidFill: true,
        onTap: widget.onContinue,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.noticeMessage != null &&
              widget.noticeMessage!.trim().isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppDimens.gapM),
              decoration: BoxDecoration(
                color: theme.accent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppDimens.radiusL),
                border: Border.all(color: theme.accent.withValues(alpha: 0.22)),
              ),
              child: Text(
                widget.noticeMessage!,
                style: text.body.copyWith(
                  color: theme.textPrimary,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
            ),
            const SizedBox(height: AppDimens.gapL),
          ],
          Text(
            'Ateno vs. Others',
            style: text.display.copyWith(
              fontSize: 28,
              letterSpacing: -0.6,
              height: 1.2,
            ),
          ),
          const SizedBox(height: AppDimens.gapS + 4),
          Text(
            'Ateno delivers 95%+ geometric accuracy in milliseconds, leaving standard 3D architectures in the dust.',
            style: text.body.copyWith(
              fontSize: 16,
              color: theme.textSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 64),
          _buildGraphCard(theme, graphHeight),
        ],
      ),
    );
  }

  Widget _buildGraphCard(AppThemeData theme, double graphHeight) {
    return SizedBox(
      height: graphHeight,
      width: double.infinity,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RotatedBox(
            quarterTurns: 3,
            child: Center(
              child: Text(
                'GEOMETRY ACCURACY (HIGHER IS BETTER)',
                style: TextStyle(
                  fontSize: 10,
                  color: theme.textSecondary.withValues(alpha: 0.85),
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return Stack(
                        children: [
                          AnimatedBuilder(
                            animation: _animation,
                            builder: (context, child) {
                              return CustomPaint(
                                size: Size.infinite,
                                painter: _AccuracyGraphPainter(
                                  progress: _animation.value,
                                  atenoColors: aiColors,
                                  axisColor: theme.border,
                                  accentLabelColor: theme.textPrimary,
                                  mutedLabelColor: theme.textSecondary,
                                ),
                              );
                            },
                          ),
                          // Ateno label overlay with logo
                          AnimatedBuilder(
                            animation: _animation,
                            builder: (context, child) {
                              final opacity = _animation.value > 0.8
                                  ? ((_animation.value - 0.8) * 5).clamp(
                                      0.0,
                                      1.0,
                                    )
                                  : 0.0;
                              return Positioned(
                                left: constraints.maxWidth * 0.57,
                                top: constraints.maxHeight * 0.03 - 1,
                                child: Opacity(
                                  opacity: opacity,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      AtenoLogo(
                                        size: 13,
                                        color: theme.textPrimary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Ateno 1.0',
                                        style: TextStyle(
                                          color: theme.textPrimary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          height: 1.2,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'RESPONSE TIME IN MS (LOWER IS BETTER)',
                  style: TextStyle(
                    fontSize: 10,
                    color: theme.textSecondary.withValues(alpha: 0.85),
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AccuracyGraphPainter extends CustomPainter {
  final double progress;
  final List<Color> atenoColors;
  final Color axisColor;
  final Color accentLabelColor;
  final Color mutedLabelColor;

  _AccuracyGraphPainter({
    required this.progress,
    required this.atenoColors,
    required this.axisColor,
    required this.accentLabelColor,
    required this.mutedLabelColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    _drawAxes(canvas, size);

    // 1. Ateno Model
    final pathAteno = Path();
    pathAteno.moveTo(size.width * 0.05, size.height * 0.95);
    pathAteno.quadraticBezierTo(
      size.width * 0.30,
      size.height * 0.15,
      size.width * 0.55,
      size.height * 0.05,
    );

    // 2. Others (standard models)
    final pathStandardPro = Path();
    pathStandardPro.moveTo(size.width * 0.15, size.height * 0.95);
    pathStandardPro.quadraticBezierTo(
      size.width * 0.45,
      size.height * 0.40,
      size.width * 0.80,
      size.height * 0.40,
    );

    // Draw Others path (stroke only)
    _drawAnimatedPath(canvas, pathStandardPro, mutedLabelColor, size, 3.0);

    // Draw Ateno path with Apple Intelligence Gradient stroke
    _drawAnimatedPath(
      canvas,
      pathAteno,
      const Color(0xFF000000),
      size,
      4.0,
      gradientColors: atenoColors,
    );

    // Draw Labels if animation is near complete
    if (progress > 0.8) {
      final opacity = ((progress - 0.8) * 5).clamp(0.0, 1.0);
      _drawLabel(
        canvas,
        'Others',
        Offset(size.width * 0.65, size.height * 0.33),
        opacity,
        false,
      );
    }
  }

  void _drawAxes(Canvas canvas, Size size) {
    final axisPaint = Paint()
      ..color = axisColor
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    canvas.drawLine(const Offset(0, 0), Offset(0, size.height), axisPaint);
    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width, size.height),
      axisPaint,
    );

    for (int i = 0; i <= 10; i++) {
      double x = (size.width / 10) * i;
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x, size.height + 4),
        axisPaint,
      );
    }

    for (int i = 0; i <= 8; i++) {
      double y = (size.height / 8) * i;
      canvas.drawLine(Offset(0, y), Offset(-4, y), axisPaint);
    }
  }

  void _drawAnimatedPath(
    Canvas canvas,
    Path path,
    Color defaultColor,
    Size size,
    double strokeWidth, {
    List<Color>? gradientColors,
  }) {
    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return;

    final metric = metrics.first;
    final extractPath = metric.extractPath(0.0, metric.length * progress);

    final paint = Paint()
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    if (gradientColors != null && gradientColors.isNotEmpty) {
      // FIX: Use the FULL path bounds, not the extracted path bounds.
      // This ensures the gradient has a stable coordinate space from frame 1
      // and won't collapse into an invalid shader when width/height are 0.
      final fullBounds = path.getBounds();

      final stops = List.generate(
        gradientColors.length,
        (i) => i / (gradientColors.length - 1),
      );
      paint.shader = ui.Gradient.linear(
        fullBounds.bottomLeft,
        fullBounds.topRight,
        gradientColors,
        stops,
      );
    } else {
      paint.color = defaultColor;
    }

    canvas.drawPath(extractPath, paint);
  }

  void _drawLabel(
    Canvas canvas,
    String text,
    Offset position,
    double opacity,
    bool isTitle,
  ) {
    final textStyle = TextStyle(
      color: (isTitle ? accentLabelColor : mutedLabelColor).withValues(
        alpha: opacity,
      ),
      fontSize: isTitle ? 12 : 10,
      fontWeight: isTitle ? FontWeight.w700 : FontWeight.w600,
      height: 1.2,
    );

    final textSpan = TextSpan(text: text, style: textStyle);
    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.left,
    );

    textPainter.layout();
    textPainter.paint(canvas, position);
  }

  @override
  bool shouldRepaint(covariant _AccuracyGraphPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
