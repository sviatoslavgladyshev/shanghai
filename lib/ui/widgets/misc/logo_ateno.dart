import 'dart:ui' as ui;
import 'package:flutter/widgets.dart';

/// The Ateno brand logo — two rounded gradient bars.
///
/// Based on the brand SVG (viewBox 0 0 200 200):
///   rect 1: x=70 y=70  w=60 h=25 rx=12 opacity=0.7
///   rect 2: x=60 y=105 w=80 h=25 rx=12
///
/// Gradient: black → near-black (matches app primary).
class AtenoLogo extends StatelessWidget {
  /// Logical size of the widget (both width & height).
  final double size;

  /// When provided, the logo bars are drawn in this solid colour instead of
  /// the default black gradient. Pass [Colors.white] for light-on-dark
  /// surfaces such as the onboarding screen header.
  final Color? color;

  const AtenoLogo({super.key, this.size = 32, this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _AtenoLogoPainter(color: color)),
    );
  }
}

class _AtenoLogoPainter extends CustomPainter {
  // Original SVG viewBox dimension.
  static const double _vb = 200;

  final Color? color;
  const _AtenoLogoPainter({this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.width / _vb; // scale factor

    final Paint topPaint;
    final Paint bottomPaint;

    if (color != null) {
      // Solid-colour mode — both bars full opacity, no variation.
      topPaint = Paint()..color = color!;
      bottomPaint = Paint()..color = color!;
    } else {
      // Default gradient mode.
      final gradient = ui.Gradient.linear(
        Offset.zero,
        Offset(size.width, size.height),
        const [Color(0xFF000000), Color(0xFF1C1C1E)],
      );
      topPaint = Paint()..shader = gradient;
      bottomPaint = Paint()..shader = gradient;

      // Top bar uses 0.7 opacity via saveLayer.
      canvas.saveLayer(
        Rect.fromLTWH(0, 0, size.width, size.height),
        Paint()..color = const Color(0xB3FFFFFF),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(50 * s, 46 * s, 100 * s, 36 * s),
          Radius.circular(18 * s),
        ),
        topPaint,
      );
      canvas.restore();

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(38 * s, 102 * s, 124 * s, 36 * s),
          Radius.circular(18 * s),
        ),
        bottomPaint,
      );
      return;
    }

    // ── Top bar ────────────────────────────────────────────
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(50 * s, 46 * s, 100 * s, 36 * s),
        Radius.circular(18 * s),
      ),
      topPaint,
    );

    // ── Bottom bar ─────────────────────────────────────────────────────────
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(38 * s, 102 * s, 124 * s, 36 * s),
        Radius.circular(18 * s),
      ),
      bottomPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _AtenoLogoPainter oldDelegate) =>
      oldDelegate.color != color;
}
