part of 'discovery_screens.dart';

class _LocateMeButton extends StatefulWidget {
  final bool locating;
  final bool hasFix;
  final VoidCallback? onTap;

  const _LocateMeButton({
    required this.locating,
    required this.hasFix,
    this.onTap,
  });

  @override
  State<_LocateMeButton> createState() => _LocateMeButtonState();
}

class _LocateMeButtonState extends State<_LocateMeButton>
    with SingleTickerProviderStateMixin {
  static const double _size = 44;
  static const double _expandedWidth = 122;
  static const double _radius = _size / 2; // capsule, always same height

  late final AnimationController _morph;
  late final Animation<double> _t;

  @override
  void initState() {
    super.initState();
    _morph = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
      reverseDuration: const Duration(milliseconds: 360),
      value: widget.locating ? 1 : 0,
    );
    _t = CurvedAnimation(
      parent: _morph,
      curve: const Cubic(0.22, 1.0, 0.36, 1.0),
      reverseCurve: const Cubic(0.4, 0.0, 0.2, 1.0),
    );
  }

  @override
  void didUpdateWidget(covariant _LocateMeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.locating == oldWidget.locating) return;
    if (widget.locating) {
      _morph.forward();
    } else {
      _morph.reverse();
    }
  }

  @override
  void dispose() {
    _morph.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final iconColor = widget.locating || widget.hasFix
        ? theme.accent
        : theme.textPrimary;

    return Semantics(
      label: widget.locating
          ? 'Определяем местоположение'
          : 'Моё местоположение',
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _t,
          builder: (context, child) {
            final t = _t.value;
            final width = _size + (_expandedWidth - _size) * t;
            return Container(
              width: width,
              height: _size,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(_radius),
                boxShadow: [
                  BoxShadow(
                    color: theme.shadow.withValues(
                      alpha: theme.isDark ? 0.34 : 0.12,
                    ),
                    blurRadius: 18 + 6 * t,
                    offset: Offset(0, 6 + 2 * t),
                  ),
                ],
              ),
              child: LightweightLiquidGlass(
                settings: theme.cleanGlassSettings(
                  thickness: 14 + 4 * t,
                  blur: 14 + 4 * t,
                  glassColor: theme.card.withValues(
                    alpha: theme.isDark ? 0.52 : 0.88,
                  ),
                ),
                shape: LiquidRoundedSuperellipse(borderRadius: _radius),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.glassCard,
                    borderRadius: BorderRadius.circular(_radius),
                    border: Border.all(color: theme.glassControlBorder),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(_radius),
                    child: child,
                  ),
                ),
              ),
            );
          },
          child: SizedBox(
            height: _size,
            child: AnimatedBuilder(
              animation: _t,
              builder: (context, _) {
                final t = _t.value;
                return Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      widget.locating
                          ? CustomLoader(size: 20, color: theme.accent)
                          : HugeIcon(
                              icon: HugeIcons.strokeRoundedGps01,
                              size: 20,
                              color: iconColor,
                            ),
                      ClipRect(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          widthFactor: t,
                          child: Opacity(
                            opacity: t.clamp(0.0, 1.0),
                            child: Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: Text(
                                'Ищем…',
                                maxLines: 1,
                                softWrap: false,
                                style: theme.text.label.copyWith(
                                  color: theme.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

void _openBusinessMap(BuildContext context, Business business) {
  Navigator.push<void>(
    context,
    discoveryGlassPageRoute(BusinessMapScreen(business: business)),
  );
}
