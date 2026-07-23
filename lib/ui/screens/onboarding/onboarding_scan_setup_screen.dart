// File: lib/components/onboarding_pages/start_scan_onboarding.dart

import 'package:flutter/widgets.dart';
import 'dart:math' as math;
import 'package:hugeicons/hugeicons.dart';
import '../../widgets/buttons/liquid_glass_cta_button.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/status_bar.dart';
import 'onboarding_step_scaffold.dart';

class StartScanOnboarding extends StatefulWidget {
  final VoidCallback onOpenCamera;

  const StartScanOnboarding({super.key, required this.onOpenCamera});

  @override
  State<StartScanOnboarding> createState() => _StartScanOnboardingState();
}

class _StartScanOnboardingState extends State<StartScanOnboarding>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fade;
  late Animation<Offset> _slide;
  late Animation<double> _iconScale;
  late Animation<double> _buttonFade;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..forward(); // Play intro animations once

    _fade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
      ),
    );

    _slide = Tween<Offset>(begin: const Offset(0, 0.05), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _controller,
            curve: const Interval(0.0, 0.6, curve: Curves.easeOutQuart),
          ),
        );

    _iconScale = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.4, curve: Curves.elasticOut),
      ),
    );

    _buttonFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.5, 0.9, curve: Curves.easeIn),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final brightness = context.appTheme.isDark
        ? Brightness.dark
        : Brightness.light;
    StatusBar.set(brightness: brightness);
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
    final brightness = theme.isDark ? Brightness.dark : Brightness.light;
    return StatusBar(
      brightness: brightness,
      child: OnboardingStepScaffold(
        bodyAlignment: Alignment.center,
        contentPadding: const EdgeInsets.fromLTRB(
          AppDimens.gapXL,
          AppDimens.gapXL,
          AppDimens.gapXL,
          AppDimens.gapXL,
        ),
        footer: FadeTransition(
          opacity: _buttonFade,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LiquidGlassCtaButton(
                text: 'Start Scan',
                icon: HugeIcons.strokeRoundedCamera01,
                // Dark theme: white glass. Light theme: black glass. Both
                // at a full-pill radius, matching the welcome screen's
                // "Start Ateno" CTA.
                light: theme.isDark,
                borderRadius: 26,
                solidFill: true,
                onTap: widget.onOpenCamera,
              ),
              const SizedBox(height: AppDimens.gapM),
              Text(
                'Ensure the room is well-lit for optimal results',
                textAlign: TextAlign.center,
                style: text.caption.copyWith(
                  color: theme.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FadeTransition(
              opacity: _fade,
              child: ScaleTransition(
                scale: _iconScale,
                child: const _AnimatedAICameraIcon(),
              ),
            ),
            const SizedBox(height: 48),
            FadeTransition(
              opacity: _fade,
              child: SlideTransition(
                position: _slide,
                child: Column(
                  children: [
                    Text(
                      'Scan your\nroom',
                      textAlign: TextAlign.center,
                      style: text.display.copyWith(
                        fontSize: 30,
                        height: 1.15,
                        letterSpacing: -0.8,
                      ),
                    ),
                    const SizedBox(height: AppDimens.gapM),
                    Text(
                      'Ateno uses a spatial capture to build\na 3D reconstruction and design your layout.',
                      textAlign: TextAlign.center,
                      style: text.body.copyWith(
                        fontSize: 16,
                        color: theme.textSecondary,
                        height: 1.5,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reconstructs the Intelligence-style icon specifically for the Camera
class _AnimatedAICameraIcon extends StatefulWidget {
  const _AnimatedAICameraIcon();

  @override
  State<_AnimatedAICameraIcon> createState() => _AnimatedAICameraIconState();
}

class _AnimatedAICameraIconState extends State<_AnimatedAICameraIcon>
    with SingleTickerProviderStateMixin {
  late AnimationController _aiController;

  @override
  void initState() {
    super.initState();
    _aiController = AnimationController(
      duration: const Duration(seconds: 4),
      vsync: this,
    )..repeat();
  }

  @override
  void dispose() {
    _aiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final isDark = theme.isDark;
    final iconSurfaceColor = isDark
        ? theme.surfaceAlt.withValues(alpha: 0.94)
        : const Color(0xFFF5F5F7);
    final iconBorderColor = isDark
        ? theme.border.withValues(alpha: 0.88)
        : const Color(0xFFE8E8ED);
    final iconShadowColor = const Color(
      0xFF000000,
    ).withValues(alpha: isDark ? 0.36 : 0.04);

    const aiColors = [
      Color(0xFF33C1FF),
      Color(0xFFBF5AF2),
      Color(0xFFFF2D55),
      Color(0xFFFF9500),
      Color(0xFF33C1FF),
    ];

    return SizedBox(
      width: 96,
      height: 96,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 1. Ambient Background Glow
          AnimatedBuilder(
            animation: _aiController,
            builder: (context, child) {
              return Transform.rotate(
                angle: _aiController.value * 2 * math.pi,
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFBF5AF2).withValues(alpha: 0.2),
                        blurRadius: 24,
                        spreadRadius: 8,
                        offset: const Offset(-6, -6),
                      ),
                      BoxShadow(
                        color: const Color(0xFFFF9500).withValues(alpha: 0.2),
                        blurRadius: 24,
                        spreadRadius: 8,
                        offset: const Offset(6, 6),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),

          // 2. Main Icon Surface
          Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              color: iconSurfaceColor,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: iconBorderColor),
              boxShadow: [
                BoxShadow(
                  color: iconShadowColor,
                  blurRadius: isDark ? 22 : 16,
                  offset: Offset(0, isDark ? 8 : 4),
                ),
              ],
            ),
          ),

          // 3. Iridescent Masked Camera Icon
          AnimatedBuilder(
            animation: _aiController,
            builder: (context, child) {
              return ShaderMask(
                shaderCallback: (Rect bounds) {
                  return SweepGradient(
                    transform: GradientRotation(
                      _aiController.value * 2 * math.pi,
                    ),
                    colors: aiColors,
                  ).createShader(bounds);
                },
                blendMode: BlendMode.srcIn,
                child: const HugeIcon(
                  icon: HugeIcons.strokeRoundedCamera01,
                  size: 42,
                  color: Color(0xFFFFFFFF),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
