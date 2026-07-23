import 'dart:math' as math;

import 'package:flutter/widgets.dart';

class PlyViewerLoadingSpinner extends StatelessWidget {
  final Animation<double> animation;

  const PlyViewerLoadingSpinner({super.key, required this.animation});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: 44,
        height: 44,
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, child) {
            return ShaderMask(
              shaderCallback: (bounds) => const SweepGradient(
                colors: [
                  Color(0xFF33C1FF),
                  Color(0xFFBF5AF2),
                  Color(0xFFFF2D55),
                  Color(0xFFFF9500),
                  Color(0xFF33C1FF),
                ],
                transform: GradientRotation(0),
              ).createShader(bounds),
              child: Transform.rotate(
                angle: animation.value * 2 * math.pi,
                child: const CustomPaint(painter: _PureCirclePainter()),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PureCirclePainter extends CustomPainter {
  const _PureCirclePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final inset = paint.strokeWidth / 2;
    final rect = Rect.fromLTRB(
      inset,
      inset,
      size.width - inset,
      size.height - inset,
    );

    canvas.drawArc(rect, 0, 4.8, false, paint);
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}
