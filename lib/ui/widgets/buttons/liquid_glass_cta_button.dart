import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../loaders/loader_shadcn.dart';

/// A frosted liquid-glass CTA button used across onboarding/paywall flows.
/// Genuinely backed by the [liquid_glass_widgets] blur/refraction pipeline
/// rather than a flat opaque fill.
///
/// Defaults to a dark glass tint (used by the paywall screens). Pass
/// [light] to switch to a white glass tint with dark content, used by the
/// onboarding flow's CTAs.
class LiquidGlassCtaButton extends StatefulWidget {
  final String text;
  final VoidCallback? onTap;
  final bool isLoading;
  final List<List<dynamic>>? icon;
  final Widget? childOverride;
  final bool light;

  /// Corner radius of the glass shape and its content border. Defaults to 14.
  final double borderRadius;

  /// Width of the unfilled rim left between the button's true outer edge
  /// and the inner opaque fill, so the genuine liquid-glass blur/refraction
  /// (rendered across the whole button by [GlassButton.custom] underneath)
  /// shows through as a glassy border instead of being covered edge-to-edge
  /// by the flat fill. Defaults to 3.
  final double glassRimWidth;

  /// Layers a strongly opaque black fill on top of the dark (`light: false`)
  /// glass tint, mirroring the [light] variant's own always-on opaque white
  /// fill. The raw 60%-alpha glass tint alone reads as solid black on a dark
  /// backdrop (paywall screens), but on a light backdrop enough of it bleeds
  /// through the blur for the button to read as gray instead of black —
  /// set true on light-background screens to fix that. No effect when
  /// [light] is true, since that variant already always applies its own
  /// opaque fill.
  final bool solidFill;

  /// Makes the enabled fill fully opaque while keeping the glass rim visible.
  final bool opaqueFill;

  /// Height of the button. Defaults to 52.
  final double height;

  /// Text size for the CTA label. Defaults to 16.
  final double fontSize;

  /// Optional trailing icon size. Defaults to 18.
  final double iconSize;

  /// Whether to render through the live liquid-glass backdrop pipeline.
  ///
  /// Set false for solid CTAs that sit inside animated route/footer chrome,
  /// where a live BackdropFilter layer can corrupt into a screen-wide blur on
  /// Impeller.
  final bool liveGlass;

  /// Hairline border around the fill. Set false for a clean solid CTA
  /// without a frosted white rim.
  final bool showBorder;

  const LiquidGlassCtaButton({
    super.key,
    required this.text,
    this.onTap,
    this.isLoading = false,
    this.icon,
    this.childOverride,
    this.light = false,
    this.borderRadius = 14,
    this.solidFill = false,
    this.opaqueFill = false,
    this.glassRimWidth = 3,
    this.height = 52,
    this.fontSize = 16,
    this.iconSize = 18,
    this.liveGlass = true,
    this.showBorder = true,
  });

  @override
  State<LiquidGlassCtaButton> createState() => _LiquidGlassCtaButtonState();
}

class _LiquidGlassCtaButtonState extends State<LiquidGlassCtaButton> {
  bool _isPressed = false;

  bool get _isEnabled => widget.onTap != null && !widget.isLoading;

  void _setPressed(bool value) {
    if (value && !_isEnabled) return;
    if (_isPressed == value) return;
    setState(() => _isPressed = value);
  }

  @override
  void didUpdateWidget(covariant LiquidGlassCtaButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isEnabled && _isPressed) {
      _isPressed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final contentColor = widget.light
        ? const Color(0xFF000000)
        : const Color(0xFFFFFFFF);
    final borderColor = widget.light
        ? const Color(0xFFFFFFFF)
        : const Color(0x4DFFFFFF);
    final pressedBorderColor = widget.light
        ? const Color(0xFFE7E7E7)
        : const Color(0x80FFFFFF);
    final glowColor = widget.light
        ? const Color(0x99FFFFFF)
        : const Color(0x4DFFFFFF);
    final Color glassColorEnabled;
    final Color glassColorDisabled;
    // Strongly opaque white fill so the button unambiguously reads as
    // white even sitting on a black footer — the glass settings below still
    // drive a genuine blur/refraction pass underneath this fill.
    final Color? overlayColor;
    if (widget.light) {
      glassColorEnabled = const Color(0x40FFFFFF);
      glassColorDisabled = const Color(0x22FFFFFF);
      overlayColor = _isPressed
          ? (widget.opaqueFill
                ? const Color(0xF2FFFFFF)
                : const Color(0xE6FFFFFF))
          : (_isEnabled
                ? (widget.opaqueFill
                      ? const Color(0xFFFFFFFF)
                      : const Color(0xF2FFFFFF))
                : const Color(0x99FFFFFF));
    } else {
      glassColorEnabled = const Color(0x99000000);
      glassColorDisabled = const Color(0x5C000000);
      overlayColor = widget.solidFill
          ? (_isPressed
                ? (widget.opaqueFill
                      ? const Color(0xF2000000)
                      : const Color(0xD9000000))
                : (_isEnabled
                      ? (widget.opaqueFill
                            ? const Color(0xFF000000)
                            : const Color(0xF2000000))
                      : const Color(0x99000000)))
          : null;
    }
    final innerRadius = (widget.borderRadius - widget.glassRimWidth)
        .clamp(0.0, widget.borderRadius)
        .toDouble();
    final Widget buttonContent =
        widget.childOverride ??
        (widget.isLoading
            ? ShadLoader(size: 20, surface: false, color: contentColor)
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.text,
                    style: TextStyle(
                      fontSize: widget.fontSize,
                      fontWeight: FontWeight.w700,
                      color: contentColor,
                    ),
                  ),
                  if (widget.icon != null) ...[
                    const SizedBox(width: 8),
                    HugeIcon(
                      icon: widget.icon!,
                      size: widget.iconSize,
                      color: contentColor,
                    ),
                  ],
                ],
              ));

    if (!widget.liveGlass) {
      final outerColor = _isEnabled ? glassColorEnabled : glassColorDisabled;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _isEnabled
            ? () {
                HapticFeedback.mediumImpact();
                widget.onTap!();
              }
            : null,
        onTapDown: _isEnabled ? (_) => _setPressed(true) : null,
        onTapUp: _isEnabled ? (_) => _setPressed(false) : null,
        onTapCancel: _isEnabled ? () => _setPressed(false) : null,
        child: AnimatedScale(
          scale: _isPressed ? 0.965 : 1,
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOutCubic,
          child: AnimatedOpacity(
            opacity: _isPressed ? 0.92 : 1,
            duration: const Duration(milliseconds: 90),
            curve: Curves.easeOutCubic,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: outerColor,
                borderRadius: BorderRadius.circular(widget.borderRadius),
                boxShadow: [
                  BoxShadow(
                    color: glowColor.withValues(alpha: _isPressed ? 0.22 : 0.3),
                    blurRadius: _isPressed ? 8 : 14,
                    offset: Offset(0, _isPressed ? 2 : 5),
                  ),
                ],
              ),
              child: SizedBox(
                width: double.infinity,
                height: widget.height,
                child: Padding(
                  padding: EdgeInsets.all(widget.glassRimWidth),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: overlayColor ?? outerColor,
                      borderRadius: BorderRadius.circular(innerRadius),
                      border: widget.showBorder
                          ? Border.all(
                              color: _isPressed
                                  ? pressedBorderColor
                                  : borderColor,
                              width: 1,
                            )
                          : null,
                    ),
                    child: Center(child: buttonContent),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _isPressed ? 0.965 : 1,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: _isPressed ? 0.92 : 1,
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOutCubic,
          child: GlassButton.custom(
            width: double.infinity,
            height: widget.height,
            label: widget.text,
            enabled: _isEnabled,
            useOwnLayer: true,
            shape: LiquidRoundedSuperellipse(borderRadius: widget.borderRadius),
            settings: LiquidGlassSettings(
              thickness: 24,
              blur: 22,
              glassColor: _isEnabled ? glassColorEnabled : glassColorDisabled,
              lightIntensity: widget.light ? 1.3 : 0.9,
              ambientStrength: 0.3,
              saturation: widget.light ? 1.2 : 1.1,
            ),
            interactionScale: 0.965,
            stretch: 0.2,
            glowColor: glowColor,
            onTap: _isEnabled
                ? () {
                    HapticFeedback.mediumImpact();
                    widget.onTap!();
                  }
                : () {},
            child: Padding(
              padding: EdgeInsets.all(widget.glassRimWidth),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: overlayColor,
                  borderRadius: BorderRadius.circular(innerRadius),
                  border: widget.showBorder
                      ? Border.all(
                          color: _isPressed ? pressedBorderColor : borderColor,
                          width: 1,
                        )
                      : null,
                ),
                child: Center(child: buttonContent),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
