import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/utils/status_bar.dart';
import '../../widgets/misc/auth_animated_background.dart';
import '../../widgets/misc/logo_ateno_full.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassButton;
import '../../widgets/misc/slide_route.dart';
import '../../../services/auth_service.dart';
import '../../../core/theme/theme.dart';
import '../shared/privacy_policy_screen.dart';
import '../shared/terms_of_service_screen.dart';

enum _SignInProvider { google, apple }

class AuthIntroScreen extends StatefulWidget {
  const AuthIntroScreen({super.key});

  @override
  State<AuthIntroScreen> createState() => _AuthIntroScreenState();
}

class _AuthIntroScreenState extends State<AuthIntroScreen>
    with SingleTickerProviderStateMixin {
  _SignInProvider? _loadingProvider;
  String? _error;
  late final TapGestureRecognizer _termsTap;
  late final TapGestureRecognizer _privacyTap;
  late final AnimationController _introController;

  bool get _showAppleSignIn =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  bool get _isLoading => _loadingProvider != null;
  bool get _isGoogleLoading => _loadingProvider == _SignInProvider.google;
  bool get _isAppleLoading => _loadingProvider == _SignInProvider.apple;

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: AppMotion.heroSlow,
    )..forward();
    _termsTap = TapGestureRecognizer()
      ..onTap = () => _openLegalDocument('terms');
    _privacyTap = TapGestureRecognizer()
      ..onTap = () => _openLegalDocument('privacy');
  }

  @override
  void dispose() {
    _introController.dispose();
    _termsTap.dispose();
    _privacyTap.dispose();
    super.dispose();
  }

  Future<void> _handleGoogleSignIn() async {
    if (_isLoading) return;

    setState(() {
      _loadingProvider = _SignInProvider.google;
      _error = null;
    });

    try {
      final result = await AuthService.signInWithGoogle();

      if (result == null && mounted) {
        setState(() => _loadingProvider = null);
      }
      // On success AuthGate handles navigation
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Sign in failed. Please try again.';
          _loadingProvider = null;
        });
      }
    }
  }

  Future<void> _handleAppleSignIn() async {
    if (_isLoading) return;

    setState(() {
      _loadingProvider = _SignInProvider.apple;
      _error = null;
    });

    try {
      final result = await AuthService.signInWithApple();

      if (result == null && mounted) {
        setState(() => _loadingProvider = null);
      }
      // On success AuthGate handles navigation
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Apple sign in failed. Please try again.';
          _loadingProvider = null;
        });
      }
    }
  }

  Future<void> _handleContinueAsGuest() async {
    if (_isLoading) return;

    setState(() {
      _error = null;
    });

    try {
      await AuthService.continueAsGuest();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not start guest mode. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final text = context.appText;
    const footerOverflow = 56.0;
    const footerVisibleBottomPadding = 8.0;

    return StatusBar(
      brightness: Brightness.dark,
      child: Container(
        color: theme.background,
        child: Stack(
          children: [
            const AtenoAuthAnimatedBackground(repeat: false),

            Positioned(
              top: MediaQuery.of(context).padding.top,
              left: 0,
              right: 0,
              child: _buildIntroReveal(
                delay: 0.0,
                begin: const Offset(0, -3.0),
                child: const Center(
                  child: AtenoInAppLogo(
                    size: 28,
                    contentColor: Color(0xFFFFFFFF),
                    pillColor: Color(0x33FFFFFF),
                    borderColor: Color(0x33FFFFFF),
                    blurSigma: 12.0,
                    showLogo: true,
                    showText: true,
                    usePill: true,
                  ),
                ),
              ),
            ),

            Align(
              alignment: const Alignment(-1, -0.35),
              child: _buildIntroReveal(
                delay: 0.14,
                begin: const Offset(0, 0.04),
                child: Padding(
                  padding: const EdgeInsets.only(left: 24),
                  child: SizedBox(
                    width: MediaQuery.sizeOf(context).width - 48,
                    child: _TypewriterText(
                      phrases: const [
                        'AI Redesign.',
                        'Smart Spaces.',
                        'Instant Style.',
                        'New Room. Now.',
                      ],
                    ),
                  ),
                ),
              ),
            ),

            Positioned(
              bottom: -footerOverflow,
              left: 0,
              right: 0,
              // Slide-only reveal (no FadeTransition): Opacity stacked on a
              // BackdropFilter-based glass surface forces an extra save-layer
              // + blend on top of the blur every frame, which is what made
              // this panel's entrance noticeably laggy. A pure transform
              // slide is far cheaper and still reads as an "appear" motion.
              child: _buildSlideReveal(
                delay: 0.28,
                begin: const Offset(0, 0.45),
                child: LiquidGlassLayer(
                  settings: const LiquidGlassSettings(
                    thickness: 30,
                    blur: 24,
                    glassColor: Color(0x40FFFFFF),
                    lightIntensity: 1.2,
                    ambientStrength: 0.18,
                    saturation: 1.25,
                  ),
                  child: LiquidGlass(
                    shape: LiquidRoundedSuperellipse(borderRadius: 40),
                    child: Container(
                      padding: EdgeInsets.fromLTRB(
                        24,
                        24,
                        24,
                        footerVisibleBottomPadding +
                            MediaQuery.of(context).padding.bottom +
                            footerOverflow,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x1AFFFFFF),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(40),
                        ),
                        border: Border.all(color: const Color(0x66FFFFFF)),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x26000000),
                            blurRadius: 24,
                            spreadRadius: 0,
                            offset: Offset(0, -8),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Sign in or create an account',
                            style: text.body.copyWith(
                              fontSize: 15,
                              color: AppColors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 16),

                          Row(
                            children: [
                              Expanded(
                                child: _buildLiquidGlassAuthButton(
                                  label: 'Google',
                                  icon: SvgPicture.asset(
                                    'assets/Google_logo.svg',
                                    width: 20,
                                    height: 20,
                                  ),
                                  onTap: _isLoading
                                      ? null
                                      : _handleGoogleSignIn,
                                  isLoading: _isGoogleLoading,
                                  width: null,
                                ),
                              ),
                              if (_showAppleSignIn) ...[
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _buildLiquidGlassAuthButton(
                                    label: 'Apple',
                                    icon: const Text(
                                      '',
                                      style: TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF1A1A1A),
                                      ),
                                    ),
                                    onTap: _isLoading
                                        ? null
                                        : _handleAppleSignIn,
                                    isLoading: _isAppleLoading,
                                    width: null,
                                  ),
                                ),
                              ],
                            ],
                          ),

                          const SizedBox(height: 8),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _isLoading ? null : _handleContinueAsGuest,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              child: Text(
                                'Continue as guest',
                                style: text.body.copyWith(
                                  fontSize: 14,
                                  color: _isLoading
                                      ? AppColors.white.withValues(alpha: 0.42)
                                      : AppColors.white.withValues(alpha: 0.68),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),

                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _error!,
                              style: text.caption.copyWith(
                                color: theme.destructive,
                                fontSize: 13,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],

                          // const SizedBox(height: 14),
                          // Text(
                          //   'You can create an account later when you want to save designs and sync across devices.',
                          //   textAlign: TextAlign.center,
                          //   style: text.caption.copyWith(
                          //     fontSize: 12,
                          //     color: theme.textMuted,
                          //     height: 1.45,
                          //   ),
                          // ),
                          const SizedBox(height: 14),
                          RichText(
                            textAlign: TextAlign.center,
                            text: TextSpan(
                              style: text.caption.copyWith(
                                fontSize: 12,
                                color: AppColors.white.withValues(alpha: 0.72),
                                height: 1.5,
                                fontWeight: FontWeight.w500,
                              ),
                              children: [
                                const TextSpan(
                                  text: 'By continuing you agree to our ',
                                ),
                                TextSpan(
                                  text: 'Terms of Service',
                                  recognizer: _termsTap,
                                  style: const TextStyle(
                                    color: AppColors.white,
                                    decoration: TextDecoration.underline,
                                    decorationColor: AppColors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const TextSpan(text: ' and '),
                                TextSpan(
                                  text: 'Privacy Policy',
                                  recognizer: _privacyTap,
                                  style: const TextStyle(
                                    color: AppColors.white,
                                    decoration: TextDecoration.underline,
                                    decorationColor: AppColors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const TextSpan(text: '.'),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLiquidGlassAuthButton({
    String? label,
    required Widget icon,
    required VoidCallback? onTap,
    required bool isLoading,
    double? width = double.infinity,
    double height = 52,
  }) {
    return _LiquidGlassAuthButton(
      label: label,
      icon: icon,
      onTap: onTap,
      isLoading: isLoading,
      width: width,
      height: height,
    );
  }

  Widget _buildIntroReveal({
    required double delay,
    required Offset begin,
    required Widget child,
  }) {
    final curved = CurvedAnimation(
      parent: _introController,
      curve: Interval(delay, 1.0, curve: AppMotion.standard),
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: begin, end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  }

  Widget _buildSlideReveal({
    required double delay,
    required Offset begin,
    required Widget child,
  }) {
    final curved = CurvedAnimation(
      parent: _introController,
      curve: Interval(delay, 1.0, curve: AppMotion.standard),
    );
    return SlideTransition(
      position: Tween<Offset>(begin: begin, end: Offset.zero).animate(curved),
      child: child,
    );
  }

  void _openLegalDocument(String type) {
    Navigator.of(context).push(
      SlideRoute(
        page: type == 'terms'
            ? const TermsOfServiceScreen()
            : const PrivacyPolicyScreen(),
      ),
    );
  }
}

class _LiquidGlassAuthButton extends StatelessWidget {
  const _LiquidGlassAuthButton({
    this.label,
    required this.icon,
    required this.onTap,
    required this.isLoading,
    this.width = double.infinity,
    this.height = 52,
  });

  /// When null, only [icon] is shown (no text label) — used for the
  /// side-by-side icon-only Google/Apple row.
  final String? label;
  final Widget icon;
  final VoidCallback? onTap;
  final bool isLoading;
  final double? width;
  final double height;

  bool get _isEnabled => onTap != null && !isLoading;

  @override
  Widget build(BuildContext context) {
    return GlassButton.custom(
      width: width,
      height: height,
      label: label ?? 'Sign in',
      enabled: _isEnabled,
      useOwnLayer: true,
      shape: const LiquidRoundedSuperellipse(borderRadius: 24),
      settings: LiquidGlassSettings(
        thickness: 22,
        blur: 20,
        glassColor: _isEnabled
            ? const Color(0x40FFFFFF)
            : const Color(0x22FFFFFF),
        lightIntensity: 1.3,
        ambientStrength: 0.2,
        saturation: 1.3,
      ),
      interactionScale: 0.94,
      stretch: 0.3,
      resistance: 0.005,
      glowColor: const Color(0x66FFFFFF),
      onTap: onTap ?? () {},
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: _isEnabled ? const Color(0x1AFFFFFF) : const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0x80FFFFFF), width: 1),
        ),
        child: Center(
          child: isLoading
              ? const _GlassLoader(size: 22, color: Color(0xFF1A1A1A))
              : label == null
              ? icon
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    icon,
                    const SizedBox(width: 10),
                    Text(
                      label!,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1A1A1A),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Decorative italic tagline that cycles through [phrases], typing each one
/// out, pausing, then erasing it before moving to the next.
class _TypewriterText extends StatefulWidget {
  const _TypewriterText({required this.phrases});

  final List<String> phrases;

  @override
  State<_TypewriterText> createState() => _TypewriterTextState();
}

class _TypewriterTextState extends State<_TypewriterText> {
  String _visible = '';
  int _phraseIndex = 0;
  bool _disposed = false;

  static const _typeSpeed = Duration(milliseconds: 60);
  static const _eraseSpeed = Duration(milliseconds: 30);
  static const _holdDuration = Duration(milliseconds: 1800);
  static const _gapDuration = Duration(milliseconds: 400);

  // Resolved once, not on every keystroke-paced rebuild: GoogleFonts does a
  // dictionary lookup each call, and this style never changes.
  late final TextStyle _resolvedStyle = GoogleFonts.urbanist(textStyle: _style);

  // The tallest-phrase layout only depends on [constraints.maxWidth], which
  // is effectively constant between rebuilds — measuring it with a
  // TextPainter on every character tick is wasted layout work.
  double? _cachedMaxWidth;
  double _cachedMaxHeight = 0;

  @override
  void initState() {
    super.initState();
    _runLoop();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> _runLoop() async {
    while (!_disposed) {
      final phrase = widget.phrases[_phraseIndex % widget.phrases.length];
      for (var i = 1; i <= phrase.length; i++) {
        if (_disposed) return;
        setState(() => _visible = phrase.substring(0, i));
        await Future.delayed(_typeSpeed);
      }
      await Future.delayed(_holdDuration);
      for (var i = phrase.length; i >= 0; i--) {
        if (_disposed) return;
        setState(() => _visible = phrase.substring(0, i));
        await Future.delayed(_eraseSpeed);
      }
      await Future.delayed(_gapDuration);
      _phraseIndex++;
    }
  }

  static const _style = TextStyle(
    fontSize: 58,
    color: Color(0xFFFFFFFF),
    letterSpacing: 0.2,
    height: 1.15,
    shadows: [
      Shadow(offset: Offset(0, 2), blurRadius: 10, color: Color(0x66000000)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Reserve the tallest layout among all known phrases up front, so
        // the block doesn't shift vertically as lines appear/disappear
        // while typing or erasing. Cached per maxWidth since this rebuilds
        // on every character tick but the constraints rarely change.
        if (_cachedMaxWidth != constraints.maxWidth) {
          var maxHeight = 0.0;
          for (final phrase in widget.phrases) {
            final painter = TextPainter(
              text: TextSpan(text: phrase, style: _resolvedStyle),
              textDirection: TextDirection.ltr,
            )..layout(maxWidth: constraints.maxWidth);
            if (painter.height > maxHeight) maxHeight = painter.height;
          }
          _cachedMaxWidth = constraints.maxWidth;
          _cachedMaxHeight = maxHeight;
        }
        // Small buffer so the shadow below the last line isn't clipped.
        return SizedBox(
          height: _cachedMaxHeight + 16,
          width: constraints.maxWidth,
          child: Align(
            alignment: Alignment.topLeft,
            child: Text(
              '$_visible|',
              textAlign: TextAlign.left,
              style: _resolvedStyle,
            ),
          ),
        );
      },
    );
  }
}

/// A genuine liquid-glass loading indicator — a small frosted glass disc
/// with a rotating arc — used in place of a flat spinner while sign-in is
/// in progress.
class _GlassLoader extends StatefulWidget {
  const _GlassLoader({this.size = 22, required this.color});

  final double size;
  final Color color;

  @override
  State<_GlassLoader> createState() => _GlassLoaderState();
}

class _GlassLoaderState extends State<_GlassLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _controller,
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _GlassLoaderArcPainter(color: widget.color),
      ),
    );
  }
}

class _GlassLoaderArcPainter extends CustomPainter {
  const _GlassLoaderArcPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(2.5, 2.5, size.width - 5, size.height - 5);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, -1.2, 3.6, false, paint);
  }

  @override
  bool shouldRepaint(covariant _GlassLoaderArcPainter oldDelegate) =>
      oldDelegate.color != color;
}
