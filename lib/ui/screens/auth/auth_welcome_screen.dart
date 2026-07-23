// File: lib/components/onboarding_pages/welcome_onboarding.dart

import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import '../../widgets/buttons/liquid_glass_cta_button.dart';
import '../../widgets/misc/logo_ateno.dart';
import '../../widgets/misc/ateno_circle_icon.dart';
import '../../../core/theme/theme.dart';

class WelcomeOnboarding extends StatefulWidget {
  final VoidCallback onComplete;

  const WelcomeOnboarding({super.key, required this.onComplete});

  @override
  State<WelcomeOnboarding> createState() => _WelcomeOnboardingState();
}

class _WelcomeOnboardingState extends State<WelcomeOnboarding>
    with TickerProviderStateMixin {
  late AnimationController _entranceController;
  late AnimationController _fadeOutController;

  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  // Built once and reused as the literal same widget instance across every
  // rebuild (see _buttonSection below) — this screen is reached through
  // PostSignupOnboardingFlowScreen's AnimatedSwitcher, whose ancestor
  // setState calls can force a rebuild here mid-entrance-animation. Handing
  // the glass button a fresh widget instance in that window has been
  // observed to corrupt its cached layer into a persistent screen-wide blur.
  late Widget _buttonSection;
  bool _buttonSectionBuilt = false;

  @override
  void initState() {
    super.initState();

    // Entrance animation for a premium feel
    _entranceController = AnimationController(
      vsync: this,
      duration: AppMotion.hero,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.14, 1.0, curve: AppMotion.standard),
      ),
    );

    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.045), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _entranceController,
            curve: const Interval(0.14, 1.0, curve: AppMotion.standard),
          ),
        );

    _entranceController.forward();

    _fadeOutController = AnimationController(
      vsync: this,
      duration: AppMotion.slow,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Built exactly once, on first dependency resolution (theme requires an
    // inherited lookup, unavailable in initState) — then reused as the
    // literal same widget instance across every later rebuild. This screen
    // is reached through PostSignupOnboardingFlowScreen's AnimatedSwitcher,
    // whose ancestor setState calls can force a rebuild here mid-entrance-
    // animation. Handing the glass button a fresh widget instance in that
    // window has been observed to corrupt its cached layer into a
    // persistent screen-wide blur.
    if (_buttonSectionBuilt) return;
    _buttonSectionBuilt = true;
    final isDark = context.appTheme.isDark;
    _buttonSection = FadeTransition(
      opacity: Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(
          parent: _entranceController,
          curve: const Interval(0.52, 1.0, curve: AppMotion.emphasize),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: LiquidGlassCtaButton(
          text: 'Start Ateno',
          icon: HugeIcons.strokeRoundedArrowRight01,
          // Dark theme: white glass. Light theme: black glass. Both at a
          // full-pill radius (half the 52 button height) per design.
          light: isDark,
          borderRadius: 26,
          solidFill: true,
          onTap: _handleComplete,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _fadeOutController.dispose();
    super.dispose();
  }

  Future<void> _handleComplete() async {
    await _fadeOutController.forward();
    widget.onComplete();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    // Isolated in its own compositing layer: this screen is reached via
    // PostSignupOnboardingFlowScreen's AnimatedSwitcher, whose ancestor
    // setState calls (async auth/profile work still completing) can land
    // mid-entrance-animation. Without this boundary, that churn has been
    // observed to corrupt the glass button's cached layer into a persistent
    // blur over the rest of this screen.
    return RepaintBoundary(
      child: Stack(
        children: [
          ColoredBox(color: theme.background),
          _buildContent(theme),
          AnimatedBuilder(
            animation: _fadeOutController,
            builder: (context, _) {
              if (_fadeOutController.value == 0) {
                return const SizedBox.shrink();
              }
              return Opacity(
                opacity: _fadeOutController.value,
                child: Container(color: theme.background),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildContent(AppThemeData theme) {
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: SlideTransition(
              position: _slideAnimation,
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Encased Premium Gradient Logo
                    AtenoCircleIcon(
                      colors: const [Color(0xFF764BA2), Color(0xFF764BA2)],
                      glowColors: const [Color(0xFF764BA2), Color(0xFF764BA2)],
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: AtenoLogo(
                          size: 46,
                          color: const Color(0xFFFFFFFF),
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                    const Text(
                      'Welcome to Ateno',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.display,
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 40),
                      child: Text(
                        'Your personalized home is waiting.\nLet\'s bring your vision to life.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.subheading.copyWith(
                          color: theme.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Button fades in slightly later. Reuses the same widget instance
          // built once in initState (see _buttonSection) instead of being
          // reconstructed on every rebuild of this method.
          _buttonSection,
        ],
      ),
    );
  }
}
