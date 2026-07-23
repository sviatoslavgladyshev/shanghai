import 'package:flutter/widgets.dart';
import '../../../core/theme/theme.dart';
import 'package:hugeicons/hugeicons.dart';
import '../buttons/liquid_glass_cta_button.dart';

/// A mock camera view for the simulator.
/// Shows a simulated camera viewfinder with a capture button.
class MockCameraView extends StatefulWidget {
  final Future<void> Function() onCapture;

  const MockCameraView({super.key, required this.onCapture});

  @override
  State<MockCameraView> createState() => _MockCameraViewState();
}

class _MockCameraViewState extends State<MockCameraView>
    with SingleTickerProviderStateMixin {
  late AnimationController _scanAnimation;
  bool _captured = false;
  bool _isConfirming = false;

  @override
  void initState() {
    super.initState();
    _scanAnimation = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _scanAnimation.dispose();
    super.dispose();
  }

  void _handleCapture() {
    setState(() => _captured = true);
  }

  Future<void> _confirmCapture() async {
    setState(() => _isConfirming = true);
    try {
      await widget.onCapture();
    } catch (e) {
      debugPrint('[MockCamera] onCapture error: $e');
      if (!mounted) return;
      setState(() => _isConfirming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Full-screen dark camera background
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF2D2D44), Color(0xFF1A1A2E), Color(0xFF16213E)],
            ),
          ),
        ),
        // Furniture silhouettes
        Positioned(
          bottom: 140,
          left: 30,
          child: Container(
            width: 120,
            height: 60,
            decoration: BoxDecoration(
              color: const Color(0xFF2D2D44),
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
        Positioned(
          bottom: 140,
          right: 40,
          child: Container(
            width: 70,
            height: 90,
            decoration: BoxDecoration(
              color: const Color(0xFF2D2D44),
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ),
        // Window silhouette
        Positioned(
          top: 120,
          right: 50,
          child: Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFF3A3A5C), width: 2),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        // Corner brackets
        ..._buildCornerBrackets(),
        // Scanning line
        AnimatedBuilder(
          animation: _scanAnimation,
          builder: (context, child) {
            return Positioned(
              left: 20,
              right: 20,
              top: 80 + (_scanAnimation.value * 300),
              child: Container(
                height: 2,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppColors.accent.withValues(alpha: 0.0),
                      AppColors.accent.withValues(alpha: 0.8),
                      AppColors.accent.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        // Center crosshair
        Center(
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.white.withValues(alpha: 0.5),
                width: 1,
              ),
            ),
            child: Center(
              child: Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
        // "SIMULATOR CAMERA" label
        Positioned(
          top: 60,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.black.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'SIMULATOR CAMERA',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.white.withValues(alpha: 0.7),
                  fontSize: 10,
                  letterSpacing: 1.2,
                ),
              ),
            ),
          ),
        ),
        // Flash effect on capture
        if (_captured)
          Positioned.fill(
            child: Container(color: AppColors.white.withValues(alpha: 0.6)),
          ),
        // Floating capture button at bottom
        Positioned(
          left: 0,
          right: 0,
          bottom: 48,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: AppMotion.medium,
                switchInCurve: AppMotion.emphasize,
                switchOutCurve: AppMotion.exit,
                transitionBuilder: AppTransitions.fadeSwitcher(),
                child: Text(
                  _captured
                      ? (_isConfirming ? 'Processing...' : 'Use this photo?')
                      : 'Align room and tap shutter',
                  key: ValueKey(
                    _captured
                        ? (_isConfirming ? 'processing' : 'captured')
                        : 'aligning',
                  ),
                  style: TextStyle(
                    color: AppColors.white.withValues(alpha: 0.8),
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              AnimatedSwitcher(
                duration: AppMotion.medium,
                switchInCurve: AppMotion.emphasize,
                switchOutCurve: AppMotion.exit,
                transitionBuilder: (child, animation) {
                  final curved = CurvedAnimation(
                    parent: animation,
                    curve: AppMotion.emphasize,
                    reverseCurve: AppMotion.exit,
                  );
                  return FadeTransition(
                    opacity: curved,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.08),
                        end: Offset.zero,
                      ).animate(curved),
                      child: child,
                    ),
                  );
                },
                child: _captured
                    ? Padding(
                        key: const ValueKey('captured_actions'),
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Row(
                          children: [
                            Expanded(
                              child: LiquidGlassCtaButton(
                                text: 'Redo',
                                onTap: _isConfirming
                                    ? null
                                    : () => setState(() => _captured = false),
                                height: 48,
                                borderRadius: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: LiquidGlassCtaButton(
                                text: 'OK',
                                icon: HugeIcons.strokeRoundedTick02,
                                isLoading: _isConfirming,
                                onTap: _isConfirming ? null : _confirmCapture,
                                light: true,
                                height: 48,
                                borderRadius: 24,
                              ),
                            ),
                          ],
                        ),
                      )
                    : GestureDetector(
                        key: const ValueKey('capture_button'),
                        onTap: _handleCapture,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              width: 92,
                              height: 92,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.white.withValues(alpha: 0.06),
                                border: Border.all(
                                  color: AppColors.white.withValues(
                                    alpha: 0.24,
                                  ),
                                  width: 1.2,
                                ),
                              ),
                            ),
                            Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.white,
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.black.withValues(
                                      alpha: 0.3,
                                    ),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: HugeIcon(
                                  icon: HugeIcons.strokeRoundedCamera01,
                                  size: 28,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _buildCornerBrackets() {
    const bracketSize = 24.0;
    const bracketThickness = 3.0;
    const offset = 16.0;
    final color = AppColors.accent.withValues(alpha: 0.8);

    return [
      // Top-left
      Positioned(
        top: offset,
        left: offset,
        child: _CornerBracket(
          size: bracketSize,
          thickness: bracketThickness,
          color: color,
          corner: _Corner.topLeft,
        ),
      ),
      // Top-right
      Positioned(
        top: offset,
        right: offset,
        child: _CornerBracket(
          size: bracketSize,
          thickness: bracketThickness,
          color: color,
          corner: _Corner.topRight,
        ),
      ),
      // Bottom-left
      Positioned(
        bottom: offset,
        left: offset,
        child: _CornerBracket(
          size: bracketSize,
          thickness: bracketThickness,
          color: color,
          corner: _Corner.bottomLeft,
        ),
      ),
      // Bottom-right
      Positioned(
        bottom: offset,
        right: offset,
        child: _CornerBracket(
          size: bracketSize,
          thickness: bracketThickness,
          color: color,
          corner: _Corner.bottomRight,
        ),
      ),
    ];
  }
}

enum _Corner { topLeft, topRight, bottomLeft, bottomRight }

class _CornerBracket extends StatelessWidget {
  final double size;
  final double thickness;
  final Color color;
  final _Corner corner;

  const _CornerBracket({
    required this.size,
    required this.thickness,
    required this.color,
    required this.corner,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _CornerPainter(
          thickness: thickness,
          color: color,
          corner: corner,
        ),
      ),
    );
  }
}

class _CornerPainter extends CustomPainter {
  final double thickness;
  final Color color;
  final _Corner corner;

  _CornerPainter({
    required this.thickness,
    required this.color,
    required this.corner,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = thickness
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();
    switch (corner) {
      case _Corner.topLeft:
        path.moveTo(0, size.height);
        path.lineTo(0, 0);
        path.lineTo(size.width, 0);
        break;
      case _Corner.topRight:
        path.moveTo(0, 0);
        path.lineTo(size.width, 0);
        path.lineTo(size.width, size.height);
        break;
      case _Corner.bottomLeft:
        path.moveTo(0, 0);
        path.lineTo(0, size.height);
        path.lineTo(size.width, size.height);
        break;
      case _Corner.bottomRight:
        path.moveTo(size.width, 0);
        path.lineTo(size.width, size.height);
        path.lineTo(0, size.height);
        break;
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CornerPainter oldDelegate) =>
      color != oldDelegate.color || thickness != oldDelegate.thickness;
}
