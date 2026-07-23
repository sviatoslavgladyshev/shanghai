import 'dart:math';
import 'package:flutter/widgets.dart';

class ProBadge extends StatefulWidget {
  final double fontSize;

  const ProBadge({super.key, this.fontSize = 12});

  @override
  State<ProBadge> createState() => _ProBadgeState();
}

class _ProBadgeState extends State<ProBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final angle = _controller.value * 2 * pi;
        final bx = cos(angle);
        final by = sin(angle);
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(bx, by),
              end: Alignment(-bx, -by),
              colors: const [
                Color(0xFFFFD60A),
                Color(0xFFFF9F0A),
                Color(0xFFBF5AF2),
                Color(0xFFFFD60A),
              ],
              stops: const [0.0, 0.35, 0.7, 1.0],
            ),
            borderRadius: BorderRadius.circular(6),
            boxShadow: const [
              BoxShadow(
                color: Color(0x50FFD60A),
                blurRadius: 8,
                spreadRadius: 0,
              ),
            ],
          ),
          child: Text(
            'Pro',
            style: TextStyle(
              fontSize: widget.fontSize,
              fontWeight: FontWeight.w800,
              color: const Color(0xFFFFFFFF),
              letterSpacing: 0.3,
              height: 1.1,
            ),
          ),
        );
      },
    );
  }
}
