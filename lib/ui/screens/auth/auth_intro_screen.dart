import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, debugPrint, kDebugMode, kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassButton;

import '../../../core/auth/cognito_auth_service.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/status_bar.dart';
import '../../../services/push_notification_service.dart';
import '../../widgets/misc/logo_ateno_full.dart';
import '../../widgets/misc/slide_route.dart';
import '../shared/privacy_policy_screen.dart';
import '../shared/terms_of_service_screen.dart';

enum _AuthSurface {
  social,
  emailSignIn,
  emailSignUp,
  emailConfirm,
  emailForgot,
  emailReset,
}

enum _LoadingAction { google, apple, email, guest, resend }

class AuthIntroScreen extends StatefulWidget {
  const AuthIntroScreen({super.key});

  @override
  State<AuthIntroScreen> createState() => _AuthIntroScreenState();
}

class _AuthIntroScreenState extends State<AuthIntroScreen>
    with SingleTickerProviderStateMixin {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _codeController = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _codeFocus = FocusNode();

  _AuthSurface _surface = _AuthSurface.social;
  _LoadingAction? _loadingAction;
  String? _error;
  late final TapGestureRecognizer _termsTap;
  late final TapGestureRecognizer _privacyTap;
  late final AnimationController _introController;
  late final Animation<double> _logoReveal;
  late final Animation<Offset> _logoSlide;
  late final Animation<Offset> _headlineSlide;
  late final Animation<double> _headlineFade;
  late final Animation<Offset> _sheetSlide;

  bool get _showAppleSignIn =>
      CognitoAuthService.isAppleSignInAvailable &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  bool get _showGoogleSignIn => CognitoAuthService.isGoogleSignInAvailable;
  bool get _isLoading => _loadingAction != null;

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: AppMotion.heroSlow,
    )..forward();
    _logoReveal = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.0, 1.0, curve: AppMotion.standard),
    );
    _logoSlide = Tween<Offset>(
      begin: const Offset(0, -3.0),
      end: Offset.zero,
    ).animate(_logoReveal);
    final headlineCurve = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.14, 1.0, curve: AppMotion.standard),
    );
    _headlineFade = headlineCurve;
    _headlineSlide = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(headlineCurve);
    _sheetSlide = Tween<Offset>(begin: const Offset(0, 0.28), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _introController,
            curve: const Interval(0.28, 1.0, curve: AppMotion.standard),
          ),
        );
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
    _emailController.dispose();
    _passwordController.dispose();
    _codeController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  Future<void> _handleGoogleSignIn() async {
    if (_isLoading) return;
    setState(() {
      _loadingAction = _LoadingAction.google;
      _error = null;
    });

    try {
      final completed = await CognitoAuthService.instance.signInWithGoogle();
      if (!completed && mounted) {
        setState(() => _loadingAction = null);
        return;
      }
      unawaited(PushNotificationService.instance.registerCurrentToken());
      // Keep the loading state while AuthGate crossfades into home.
    } catch (error) {
      if (!mounted) return;
      final code = error is CognitoAuthException ? error.code : null;
      final detail = error is CognitoAuthException
          ? error.message
          : error.toString();
      debugPrint('AuthIntro: Google sign-in failed: $detail');
      setState(() {
        _error = _googleSignInErrorMessage(code: code, detail: detail);
        _loadingAction = null;
      });
      return;
    }
  }

  Future<void> _handleAppleSignIn() async {
    if (_isLoading) return;
    setState(() {
      _loadingAction = _LoadingAction.apple;
      _error = null;
    });

    try {
      final completed = await CognitoAuthService.instance.signInWithApple();
      if (!completed && mounted) {
        setState(() => _loadingAction = null);
        return;
      }
      unawaited(PushNotificationService.instance.registerCurrentToken());
      // Keep the loading state while AuthGate crossfades into home.
    } catch (error) {
      if (!mounted) return;
      final code = error is CognitoAuthException ? error.code : null;
      final detail = error is CognitoAuthException
          ? error.message
          : error.toString();
      debugPrint('AuthIntro: Apple sign-in failed: $detail');
      setState(() {
        _error = _appleSignInErrorMessage(code: code, detail: detail);
        _loadingAction = null;
      });
      return;
    }
  }

  Future<void> _handleContinueAsGuest() async {
    if (_isLoading) return;
    setState(() {
      _loadingAction = _LoadingAction.guest;
      _error = null;
    });

    try {
      await CognitoAuthService.instance.continueAsGuest();
      // Keep loading while AuthGate crossfades into home.
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Не удалось продолжить без входа. Попробуйте еще раз.';
        _loadingAction = null;
      });
      return;
    }
  }

  Future<void> _handleEmailPrimary() async {
    if (_isLoading) return;
    setState(() {
      _loadingAction = _LoadingAction.email;
      _error = null;
    });

    try {
      switch (_surface) {
        case _AuthSurface.emailSignIn:
          await CognitoAuthService.instance.signInWithEmailPassword(
            _emailController.text,
            _passwordController.text,
          );
          await PushNotificationService.instance.registerCurrentToken();
        case _AuthSurface.emailSignUp:
          final confirmed = await CognitoAuthService.instance
              .signUpWithEmailPassword(
                email: _emailController.text,
                password: _passwordController.text,
              );
          if (!mounted) return;
          if (confirmed) {
            await CognitoAuthService.instance.signInWithEmailPassword(
              _emailController.text,
              _passwordController.text,
            );
            await PushNotificationService.instance.registerCurrentToken();
          } else {
            setState(() {
              _surface = _AuthSurface.emailConfirm;
              _codeController.clear();
              _loadingAction = null;
            });
            _scheduleEmailKeyboard();
            return;
          }
        case _AuthSurface.emailConfirm:
          await CognitoAuthService.instance.confirmSignUpCode(
            email: _emailController.text,
            confirmationCode: _codeController.text,
          );
          await CognitoAuthService.instance.signInWithEmailPassword(
            _emailController.text,
            _passwordController.text,
          );
          await PushNotificationService.instance.registerCurrentToken();
        case _AuthSurface.emailForgot:
          await CognitoAuthService.instance.forgotPassword(
            email: _emailController.text,
          );
          if (!mounted) return;
          setState(() {
            _surface = _AuthSurface.emailReset;
            _codeController.clear();
            _passwordController.clear();
            _loadingAction = null;
          });
          _scheduleEmailKeyboard();
          return;
        case _AuthSurface.emailReset:
          await CognitoAuthService.instance.confirmForgotPassword(
            email: _emailController.text,
            confirmationCode: _codeController.text,
            newPassword: _passwordController.text,
          );
          await CognitoAuthService.instance.signInWithEmailPassword(
            _emailController.text,
            _passwordController.text,
          );
          await PushNotificationService.instance.registerCurrentToken();
        case _AuthSurface.social:
          break;
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = switch (_surface) {
          _AuthSurface.emailSignIn =>
            'Не удалось войти. Проверьте email и пароль.',
          _AuthSurface.emailSignUp =>
            'Не удалось создать аккаунт. Попробуйте еще раз.',
          _AuthSurface.emailConfirm =>
            'Код не подошел. Проверьте его и попробуйте снова.',
          _AuthSurface.emailForgot =>
            'Не удалось отправить код. Проверьте email.',
          _AuthSurface.emailReset =>
            'Не удалось сменить пароль. Проверьте код и новый пароль.',
          _AuthSurface.social => 'Что-то пошло не так. Попробуйте еще раз.',
        };
        _loadingAction = null;
      });
      return;
    }

    // Keep loading while AuthGate crossfades into home after a successful auth.
  }

  Future<void> _handleResendCode() async {
    if (_isLoading) return;
    setState(() {
      _loadingAction = _LoadingAction.resend;
      _error = null;
    });

    try {
      if (_surface == _AuthSurface.emailForgot ||
          _surface == _AuthSurface.emailReset) {
        await CognitoAuthService.instance.forgotPassword(
          email: _emailController.text,
        );
      } else {
        await CognitoAuthService.instance.resendSignUpCode(
          email: _emailController.text,
        );
      }
      if (!mounted) return;
      setState(() => _loadingAction = null);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Не удалось отправить код повторно. Попробуйте еще раз.';
        _loadingAction = null;
      });
    }
  }

  void _showEmailSignIn() {
    setState(() {
      _error = null;
      _surface = _AuthSurface.emailSignIn;
    });
    _scheduleEmailKeyboard();
  }

  void _showForgotPassword() {
    setState(() {
      _error = null;
      _surface = _AuthSurface.emailForgot;
      _codeController.clear();
    });
    _scheduleEmailKeyboard();
  }

  void _toggleEmailMode() {
    setState(() {
      _error = null;
      _surface = switch (_surface) {
        _AuthSurface.emailSignIn => _AuthSurface.emailSignUp,
        _AuthSurface.emailSignUp => _AuthSurface.emailSignIn,
        _AuthSurface.emailConfirm => _AuthSurface.emailSignIn,
        _AuthSurface.emailForgot => _AuthSurface.emailSignIn,
        _AuthSurface.emailReset => _AuthSurface.emailSignIn,
        _AuthSurface.social => _AuthSurface.emailSignIn,
      };
    });
    _scheduleEmailKeyboard();
  }

  void _backFromEmail() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _error = null;
      _surface = switch (_surface) {
        _AuthSurface.emailForgot ||
        _AuthSurface.emailReset ||
        _AuthSurface.emailConfirm => _AuthSurface.emailSignIn,
        _ => _AuthSurface.social,
      };
    });
    if (_surface != _AuthSurface.social) {
      _scheduleEmailKeyboard();
    }
  }

  void _dismissKeyboard() {
    FocusManager.instance.primaryFocus?.unfocus();
  }

  /// Focus after the social↔email fade so the keyboard doesn't fight it.
  void _scheduleEmailKeyboard() {
    Future<void>.delayed(const Duration(milliseconds: 240), () {
      if (!mounted || _surface == _AuthSurface.social) return;
      final node = switch (_surface) {
        _AuthSurface.emailConfirm || _AuthSurface.emailReset => _codeFocus,
        _ => _emailFocus,
      };
      node.requestFocus();
    });
  }

  String get _footerTitle => switch (_surface) {
    _AuthSurface.social => 'Войти или создать аккаунт',
    _AuthSurface.emailSignIn => 'Вход по email',
    _AuthSurface.emailSignUp => 'Создание аккаунта',
    _AuthSurface.emailConfirm => 'Подтвердите email',
    _AuthSurface.emailForgot => 'Сброс пароля',
    _AuthSurface.emailReset => 'Новый пароль',
  };

  String get _emailPrimaryLabel => switch (_surface) {
    _AuthSurface.emailSignIn => 'Войти',
    _AuthSurface.emailSignUp => 'Создать аккаунт',
    _AuthSurface.emailConfirm => 'Подтвердить',
    _AuthSurface.emailForgot => 'Отправить код',
    _AuthSurface.emailReset => 'Сохранить пароль',
    _AuthSurface.social => 'Войти',
  };

  String get _emailSecondaryLabel => switch (_surface) {
    _AuthSurface.emailSignIn => 'Создать аккаунт',
    _AuthSurface.emailSignUp => 'есть аккаунт?',
    _AuthSurface.emailConfirm => 'есть аккаунт?',
    _AuthSurface.emailForgot => 'есть аккаунт?',
    _AuthSurface.emailReset => 'есть аккаунт?',
    _AuthSurface.social => '',
  };

  String _googleSignInErrorMessage({String? code, required String detail}) {
    if (code == 'EMAIL_IN_USE') {
      return 'Этот email уже занят другим способом входа. '
          'Войдите по email и паролю или выберите другой Google-аккаунт.';
    }
    if (kDebugMode) return 'Google: $detail';
    return 'Не удалось войти через Google. Попробуйте другой аккаунт или войдите по email.';
  }

  String _appleSignInErrorMessage({String? code, required String detail}) {
    if (code == 'EMAIL_IN_USE') {
      return 'Этот email уже занят другим способом входа. '
          'Войдите через Google или по email и паролю.';
    }
    if (code == 'EMAIL_REQUIRED') {
      return 'Apple не передал email. Сбросьте доступ для Ateno China '
          'в Настройки → Apple ID → Вход с Apple и попробуйте снова.';
    }
    if (code == 'APPLE_NATIVE_FAILED' || code == 'unknown') {
      return kDebugMode
          ? 'Apple: $detail'
          : 'Не удалось войти через Apple на этом устройстве. '
                'На симуляторе войдите в Apple ID в Настройках или проверьте на iPhone.';
    }
    if (kDebugMode) return 'Apple: $detail';
    return 'Не удалось войти через Apple. Попробуйте еще раз.';
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final text = context.appText;
    const footerOverflow = 56.0;
    const footerVisibleBottomPadding = 8.0;
    const sheetBorder = Color(0x66FFFFFF);
    final media = MediaQuery.of(context);
    final keyboardInset = media.viewInsets.bottom;
    final keyboardOpen = keyboardInset > 0;
    // viewPadding.bottom stays stable while the keyboard animates; padding.bottom
    // often drops to 0 as soon as viewInsets > 0. Using max() avoids a one-frame
    // squeeze when the keyboard is just opening or almost closed.
    final clearBottom = media.viewPadding.bottom > keyboardInset
        ? media.viewPadding.bottom
        : keyboardInset;
    final availableHeight = media.size.height;
    // One sheet, bottom-anchored. Bottom padding includes the keyboard inset so
    // the *same* painted surface continues behind the keyboard — content stays
    // above it, the container never lifts.
    final sheetBottomPadding =
        footerOverflow + footerVisibleBottomPadding + clearBottom;
    final sheetMaxHeight =
        (availableHeight - media.padding.top - 72 + footerOverflow).clamp(
          240.0,
          availableHeight + footerOverflow,
        );

    void dismissKeyboard() => _dismissKeyboard();

    final legalText = RichText(
      textAlign: TextAlign.center,
      text: TextSpan(
        style: text.caption.copyWith(
          fontSize: 12,
          color: AppColors.white.withValues(alpha: 0.72),
          height: 1.5,
          fontWeight: FontWeight.w500,
        ),
        children: [
          const TextSpan(text: 'Продолжая, вы соглашаетесь с '),
          TextSpan(
            text: 'условиями',
            recognizer: _termsTap,
            style: const TextStyle(
              color: AppColors.white,
              decoration: TextDecoration.underline,
              decorationColor: AppColors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          const TextSpan(text: ' и '),
          TextSpan(
            text: 'политикой конфиденциальности',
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
    );

    final isSocial = _surface == _AuthSurface.social;
    final formBody = Column(
      key: ValueKey(isSocial ? 'social' : 'email'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isSocial)
          Text(
            _footerTitle,
            textAlign: TextAlign.center,
            style: text.body.copyWith(
              fontSize: 15,
              color: AppColors.white,
              fontWeight: FontWeight.w600,
            ),
          )
        else
          Row(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _isLoading ? null : _backFromEmail,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      HugeIcon(
                        icon: HugeIcons.strokeRoundedArrowLeft01,
                        size: 16,
                        color: _isLoading
                            ? AppColors.white.withValues(alpha: 0.42)
                            : AppColors.white.withValues(alpha: 0.68),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Назад',
                        style: text.body.copyWith(
                          fontSize: 14,
                          color: _isLoading
                              ? AppColors.white.withValues(alpha: 0.42)
                              : AppColors.white.withValues(alpha: 0.68),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  _footerTitle,
                  textAlign: TextAlign.center,
                  style: text.body.copyWith(
                    fontSize: 15,
                    color: AppColors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 64),
            ],
          ),
        const SizedBox(height: 16),
        if (isSocial) _buildSocialActions() else _buildEmailActions(),
        if (_error != null) ...[
          const SizedBox(height: 14),
          _AuthErrorBanner(message: _error!),
        ],
      ],
    );

    return StatusBar(
      brightness: Brightness.dark,
      child: Container(
        color: theme.background,
        child: Stack(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: dismissKeyboard,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    stops: [0.0, 0.45, 1.0],
                    colors: [
                      Color(0xFF111111),
                      Color(0xFF000000),
                      Color(0xFF1C1C1E),
                    ],
                  ),
                ),
                child: SizedBox.expand(),
              ),
            ),
            Positioned(
              top: media.padding.top,
              left: 0,
              right: 0,
              child: FadeTransition(
                opacity: _logoReveal,
                child: SlideTransition(
                  position: _logoSlide,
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
            ),
            if (!keyboardOpen)
              Align(
                alignment: const Alignment(-1, -0.35),
                child: FadeTransition(
                  opacity: _headlineFade,
                  child: SlideTransition(
                    position: _headlineSlide,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 24),
                      child: SizedBox(
                        width: media.size.width - 48,
                        child: const _TypewriterText(
                          phrases: [
                            'Места рядом.',
                            'Твои поездки.',
                            'Гайды Китая.',
                            'Шанхай сейчас.',
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            // Single bottom sheet: one DecoratedBox from the top radius through
            // the keyboard zone. The trailing SizedBox is empty padding *inside*
            // that same paint — so the surface continues behind the keyboard.
            Positioned(
              bottom: -footerOverflow,
              left: 0,
              right: 0,
              child: SlideTransition(
                position: _sheetSlide,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onVerticalDragEnd: (details) {
                    final velocity = details.primaryVelocity ?? 0;
                    if (velocity > 280) _dismissKeyboard();
                  },
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: sheetMaxHeight),
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        color: Color(0x66FFFFFF),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(40),
                        ),
                        border: Border(
                          top: BorderSide(color: sheetBorder),
                          left: BorderSide(color: sheetBorder),
                          right: BorderSide(color: sheetBorder),
                        ),
                        boxShadow: [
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
                          Padding(
                            padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 200),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeOutCubic,
                              layoutBuilder: (currentChild, previousChildren) =>
                                  currentChild ?? const SizedBox.shrink(),
                              transitionBuilder: (child, animation) {
                                return FadeTransition(
                                  opacity: animation,
                                  child: child,
                                );
                              },
                              child: formBody,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: legalText,
                          ),
                          SizedBox(height: sheetBottomPadding),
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

  Widget _buildSocialActions() {
    final text = context.appText;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (_showGoogleSignIn)
              Expanded(
                child: _LiquidGlassAuthButton(
                  label: 'Google',
                  icon: SvgPicture.asset(
                    'assets/Google_logo.svg',
                    width: 20,
                    height: 20,
                  ),
                  onTap: _isLoading ? null : _handleGoogleSignIn,
                  isLoading: _loadingAction == _LoadingAction.google,
                  width: null,
                ),
              ),
            if (_showGoogleSignIn && _showAppleSignIn)
              const SizedBox(width: 10),
            if (_showAppleSignIn)
              Expanded(
                child: _LiquidGlassAuthButton(
                  label: 'Apple',
                  icon: SvgPicture.asset(
                    'assets/Apple_logo_black.svg',
                    width: 16,
                    height: 20,
                  ),
                  onTap: _isLoading ? null : _handleAppleSignIn,
                  isLoading: _loadingAction == _LoadingAction.apple,
                  width: null,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        _LiquidGlassAuthButton(
          label: 'Email (coming soon)',
          icon: const HugeIcon(
            icon: HugeIcons.strokeRoundedMail01,
            size: 20,
            color: Color(0xFF1A1A1A),
          ),
          onTap: _isLoading ? null : _showEmailSignIn,
          isLoading: false,
        ),
        const SizedBox(height: 8),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _isLoading ? null : _handleContinueAsGuest,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Text(
              _loadingAction == _LoadingAction.guest
                  ? 'Открываем…'
                  : 'Смотреть как гость',
              textAlign: TextAlign.center,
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
      ],
    );
  }

  Widget _buildEmailActions() {
    final text = context.appText;
    final showEmail =
        _surface != _AuthSurface.emailConfirm &&
        _surface != _AuthSurface.emailReset;
    final showPassword =
        _surface == _AuthSurface.emailSignIn ||
        _surface == _AuthSurface.emailSignUp ||
        _surface == _AuthSurface.emailReset;
    final showCode =
        _surface == _AuthSurface.emailConfirm ||
        _surface == _AuthSurface.emailReset;
    final showForgotLink = _surface == _AuthSurface.emailSignIn;
    final leftIsResend =
        _surface == _AuthSurface.emailConfirm ||
        _surface == _AuthSurface.emailReset;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showEmail) ...[
          _AuthTextField(
            controller: _emailController,
            focusNode: _emailFocus,
            placeholder: 'Email',
            keyboardType: TextInputType.emailAddress,
            textInputAction: showPassword || showCode
                ? TextInputAction.next
                : TextInputAction.done,
            onSubmitted: (_) {
              if (showPassword) {
                _passwordFocus.requestFocus();
              } else if (showCode) {
                _codeFocus.requestFocus();
              } else {
                _handleEmailPrimary();
              }
            },
          ),
          const SizedBox(height: 10),
        ],
        if (showCode) ...[
          if (_surface == _AuthSurface.emailConfirm ||
              _surface == _AuthSurface.emailReset)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                'Мы отправили код на ${_emailController.text.trim()}',
                textAlign: TextAlign.center,
                style: text.caption.copyWith(
                  color: AppColors.white.withValues(alpha: 0.78),
                  fontSize: 13,
                ),
              ),
            ),
          _AuthDigitCodeField(
            controller: _codeController,
            focusNode: _codeFocus,
            onCompleted: (_) {
              if (_surface == _AuthSurface.emailConfirm) {
                _handleEmailPrimary();
              } else if (_surface == _AuthSurface.emailReset) {
                _passwordFocus.requestFocus();
              }
            },
          ),
          const SizedBox(height: 10),
        ],
        if (showPassword) ...[
          _AuthTextField(
            controller: _passwordController,
            focusNode: _passwordFocus,
            placeholder: _surface == _AuthSurface.emailReset
                ? 'Новый пароль'
                : 'Пароль',
            obscureText: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _handleEmailPrimary(),
          ),
          const SizedBox(height: 4),
        ],
        const SizedBox(height: 10),
        _LiquidGlassAuthButton(
          label: _emailPrimaryLabel,
          icon: HugeIcon(
            icon: switch (_surface) {
              _AuthSurface.emailSignUp => HugeIcons.strokeRoundedUserAdd01,
              _AuthSurface.emailConfirm => HugeIcons.strokeRoundedTick02,
              _AuthSurface.emailForgot => HugeIcons.strokeRoundedMail01,
              _AuthSurface.emailReset => HugeIcons.strokeRoundedLockPassword,
              _ => HugeIcons.strokeRoundedLogin01,
            },
            size: 18,
            color: const Color(0xFF1A1A1A),
          ),
          onTap: _isLoading ? null : _handleEmailPrimary,
          isLoading: _loadingAction == _LoadingAction.email,
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: leftIsResend
                  ? GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _isLoading ? null : _handleResendCode,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 10,
                        ),
                        child: Text(
                          _loadingAction == _LoadingAction.resend
                              ? 'Отправляем…'
                              : 'Отправить код повторно',
                          textAlign: TextAlign.left,
                          style: text.body.copyWith(
                            fontSize: 14,
                            color: _isLoading
                                ? AppColors.white.withValues(alpha: 0.42)
                                : AppColors.white.withValues(alpha: 0.68),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    )
                  : showForgotLink
                  ? GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _isLoading ? null : _showForgotPassword,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 10,
                        ),
                        child: Text(
                          'Забыли пароль?',
                          textAlign: TextAlign.left,
                          style: text.body.copyWith(
                            fontSize: 14,
                            color: _isLoading
                                ? AppColors.white.withValues(alpha: 0.42)
                                : AppColors.white.withValues(alpha: 0.78),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _isLoading ? null : _toggleEmailMode,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 10,
                  ),
                  child: Text(
                    _emailSecondaryLabel,
                    textAlign: TextAlign.right,
                    style: text.body.copyWith(
                      fontSize: 14,
                      color: _isLoading
                          ? AppColors.white.withValues(alpha: 0.42)
                          : AppColors.white.withValues(alpha: 0.88),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _openLegalDocument(String type) {
    Navigator.of(context).push(
      FadeRoute(
        builder: (_) => type == 'terms'
            ? const TermsOfServiceScreen()
            : const PrivacyPolicyScreen(),
      ),
    );
  }
}

class _AuthErrorBanner extends StatelessWidget {
  const _AuthErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final text = context.appText;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0x33F87171),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x66FECACA)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: HugeIcon(
                icon: HugeIcons.strokeRoundedAlert02,
                size: 18,
                color: Color(0xFFFFE4E6),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: text.caption.copyWith(
                  color: const Color(0xFFFFF1F2),
                  fontSize: 13,
                  height: 1.35,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthDigitCodeField extends StatefulWidget {
  const _AuthDigitCodeField({
    required this.controller,
    required this.focusNode,
    this.onCompleted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String>? onCompleted;
  static const int length = 6;

  @override
  State<_AuthDigitCodeField> createState() => _AuthDigitCodeFieldState();
}

class _AuthDigitCodeFieldState extends State<_AuthDigitCodeField> {
  late final List<TextEditingController> _digits;
  late final List<FocusNode> _nodes;
  bool _syncingFromParent = false;
  bool _syncingToParent = false;

  int get _length => _AuthDigitCodeField.length;

  @override
  void initState() {
    super.initState();
    _digits = List.generate(_length, (_) => TextEditingController());
    _nodes = List.generate(_length, (index) {
      return index == 0 ? widget.focusNode : FocusNode();
    });
    for (final node in _nodes) {
      node.addListener(_onFocusChanged);
    }
    widget.controller.addListener(_pullFromParent);
    _pullFromParent();
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant _AuthDigitCodeField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_pullFromParent);
      widget.controller.addListener(_pullFromParent);
      _pullFromParent();
    }
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_onFocusChanged);
      _nodes[0] = widget.focusNode;
      widget.focusNode.addListener(_onFocusChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_pullFromParent);
    for (var i = 0; i < _digits.length; i++) {
      _nodes[i].removeListener(_onFocusChanged);
      _digits[i].dispose();
      if (i > 0) _nodes[i].dispose();
    }
    super.dispose();
  }

  void _pullFromParent() {
    if (_syncingToParent) return;
    final raw = widget.controller.text.replaceAll(RegExp(r'\D'), '');
    final clipped = raw.length > _length
        ? raw.substring(0, _length)
        : raw;
    _syncingFromParent = true;
    for (var i = 0; i < _length; i++) {
      final next = i < clipped.length ? clipped[i] : '';
      if (_digits[i].text != next) {
        _digits[i].value = TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: next.length),
        );
      }
    }
    _syncingFromParent = false;
  }

  void _pushToParent() {
    if (_syncingFromParent) return;
    final code = _digits.map((c) => c.text).join();
    _syncingToParent = true;
    if (widget.controller.text != code) {
      widget.controller.value = TextEditingValue(
        text: code,
        selection: TextSelection.collapsed(offset: code.length),
      );
    }
    _syncingToParent = false;
    if (code.length == _length) {
      widget.onCompleted?.call(code);
    }
  }

  void _onDigitChanged(int index, String value) {
    final digitsOnly = value.replaceAll(RegExp(r'\D'), '');

    // Paste / autofill can land multiple characters in one box.
    if (digitsOnly.length > 1) {
      final chars = digitsOnly.split('');
      for (var i = 0; i < _length; i++) {
        final next = i < chars.length ? chars[i] : '';
        _digits[i].value = TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: next.length),
        );
      }
      _pushToParent();
      final focusAt = chars.length >= _length
          ? _length - 1
          : chars.length;
      _nodes[focusAt].requestFocus();
      setState(() {});
      return;
    }

    final digit = digitsOnly.isEmpty ? '' : digitsOnly[digitsOnly.length - 1];
    if (_digits[index].text != digit) {
      _digits[index].value = TextEditingValue(
        text: digit,
        selection: TextSelection.collapsed(offset: digit.length),
      );
    }
    _pushToParent();

    if (digit.isNotEmpty && index < _length - 1) {
      _nodes[index + 1].requestFocus();
    }
    setState(() {});
  }

  KeyEventResult _onKey(int index, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey != LogicalKeyboardKey.backspace) {
      return KeyEventResult.ignored;
    }
    if (_digits[index].text.isNotEmpty) {
      _digits[index].clear();
      _pushToParent();
      setState(() {});
      return KeyEventResult.handled;
    }
    if (index > 0) {
      _digits[index - 1].clear();
      _pushToParent();
      _nodes[index - 1].requestFocus();
      setState(() {});
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < _length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Focus(
              onKeyEvent: (_, event) => _onKey(i, event),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(0x22FFFFFF),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _nodes[i].hasFocus
                        ? const Color(0xCCFFFFFF)
                        : const Color(0x66FFFFFF),
                    width: _nodes[i].hasFocus ? 1.4 : 1,
                  ),
                ),
                alignment: Alignment.center,
                child: EditableText(
                  controller: _digits[i],
                  focusNode: _nodes[i],
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFFFFFFF),
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                  cursorColor: AppColors.white,
                  backgroundCursorColor: const Color(0x66FFFFFF),
                  keyboardType: TextInputType.number,
                  textInputAction: i == _length - 1
                      ? TextInputAction.done
                      : TextInputAction.next,
                  autofillHints: i == 0
                      ? const [AutofillHints.oneTimeCode]
                      : null,
                  maxLines: 1,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(_length),
                  ],
                  onChanged: (value) => _onDigitChanged(i, value),
                  onSubmitted: (_) {
                    if (i == _length - 1) {
                      final code = _digits.map((c) => c.text).join();
                      if (code.length == _length) {
                        widget.onCompleted?.call(code);
                      }
                    } else {
                      _nodes[i + 1].requestFocus();
                    }
                  },
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _AuthTextField extends StatefulWidget {
  const _AuthTextField({
    required this.controller,
    required this.focusNode,
    required this.placeholder,
    this.obscureText = false,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String placeholder;
  final bool obscureText;
  final TextInputType keyboardType;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  State<_AuthTextField> createState() => _AuthTextFieldState();
}

class _AuthTextFieldState extends State<_AuthTextField> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isEmpty = widget.controller.text.isEmpty;
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: const Color(0x22FFFFFF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x66FFFFFF)),
      ),
      alignment: Alignment.centerLeft,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          if (isEmpty)
            Text(
              widget.placeholder,
              style: TextStyle(
                color: AppColors.white.withValues(alpha: 0.55),
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
          EditableText(
            controller: widget.controller,
            focusNode: widget.focusNode,
            style: const TextStyle(
              color: Color(0xFFFFFFFF),
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
            cursorColor: AppColors.white,
            backgroundCursorColor: const Color(0x66FFFFFF),
            keyboardType: widget.keyboardType,
            textInputAction: widget.textInputAction,
            obscureText: widget.obscureText,
            onSubmitted: widget.onSubmitted,
            maxLines: 1,
          ),
        ],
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
  });

  final String? label;
  final Widget icon;
  final VoidCallback? onTap;
  final bool isLoading;
  final double? width;

  bool get _isEnabled => onTap != null && !isLoading;

  @override
  Widget build(BuildContext context) {
    return GlassButton.custom(
      width: width,
      height: 52,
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
        child: SizedBox.expand(
          child: isLoading
              ? const Center(
                  child: _GlassLoader(size: 22, color: Color(0xFF1A1A1A)),
                )
              : label == null
              ? Center(child: icon)
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    icon,
                    const SizedBox(width: 10),
                    Text(
                      label!,
                      overflow: TextOverflow.ellipsis,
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

  late final TextStyle _resolvedStyle = GoogleFonts.urbanist(textStyle: _style);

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
