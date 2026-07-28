import 'package:flutter/cupertino.dart';
import '../../../core/theme/theme.dart';

/// Shared push route with the native iOS interactive back-swipe gesture.
class SlideRoute<T> extends CupertinoPageRoute<T> {
  final Widget page;

  SlideRoute({
    required this.page,
    super.settings,
    super.fullscreenDialog,
  }) : super(builder: (_) => page);

  @override
  Duration get transitionDuration => AppMotion.slow;

  @override
  Duration get reverseTransitionDuration => AppMotion.medium;
}

/// Opaque paywall route that animates only the incoming page.
///
/// `CupertinoPageRoute` also animates/parallaxes the outgoing route; from Home
/// that means repainting the glass nav, cards, and feed while the paywall's
/// own glass surfaces are being created. This keeps Home still behind the new
/// opaque route, which makes the paywall push much lighter.
class PaywallRoute<T> extends PageRouteBuilder<T> {
  PaywallRoute({required WidgetBuilder builder, super.settings})
    : super(
        pageBuilder: (context, animation, secondaryAnimation) =>
            RepaintBoundary(child: builder(context)),
        transitionDuration: AppMotion.medium,
        reverseTransitionDuration: AppMotion.fast,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(opacity: curved, child: child);
        },
      );
}

/// Opaque full-screen route with a pure fade transition in both directions —
/// for flows where a slide reads as "going back" but the screen is actually
/// finishing/closing (e.g. onboarding's result screen -> Done).
class FadeRoute<T> extends PageRouteBuilder<T> {
  FadeRoute({required WidgetBuilder builder, super.settings})
    : super(
        pageBuilder: (context, animation, secondaryAnimation) =>
            builder(context),
        transitionDuration: AppMotion.medium,
        reverseTransitionDuration: AppMotion.medium,
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            AppTransitions.fade(child: child, animation: animation),
      );
}

/// Lighter route for heavy full-screen progress surfaces opened from Home.
/// It keeps the outgoing feed still and only fades in the incoming screen.
class TrackingRoute<T> extends PageRouteBuilder<T> {
  TrackingRoute({required WidgetBuilder builder, super.settings})
    : super(
        pageBuilder: (context, animation, secondaryAnimation) =>
            RepaintBoundary(child: builder(context)),
        transitionDuration: AppMotion.fast,
        reverseTransitionDuration: AppMotion.fast,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(opacity: curved, child: child);
        },
      );
}

/// Minimalist Scale + Fade overlay for dialogs and sheets.
class FadeOverlayRoute<T> extends PageRouteBuilder<T> {
  final WidgetBuilder builder;

  FadeOverlayRoute({required this.builder})
    : super(
        opaque: false,
        transitionDuration: AppMotion.medium,
        reverseTransitionDuration: AppMotion.fast,
        pageBuilder: (ctx, animation, secondaryAnimation) => builder(ctx),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curve = CurvedAnimation(
            parent: animation,
            curve: AppMotion.emphasize,
            reverseCurve: AppMotion.exit,
          );

          final scale = Tween<double>(
            begin: AppMotion.overlayScale,
            end: 1.0,
          ).animate(curve);

          return FadeTransition(
            opacity: curve,
            child: ScaleTransition(scale: scale, child: child),
          );
        },
      );
}
