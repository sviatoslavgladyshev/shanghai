import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show LightweightLiquidGlass;

import '../../core/theme/theme.dart';
import '../../data/discovery/business.dart';
import '../../data/discovery/discovery_repository.dart';
import '../../ui/widgets/buttons/back_button.dart';
import '../../ui/widgets/misc/slide_route.dart';

const double discoveryGlassControlRadius = 28;
const double discoveryGlassCardRadius = 30;

List<String> discoveryLiveCities() {
  final cities = DiscoveryRepositories.current.cities;
  if (cities.isNotEmpty) return cities;
  final fromBusinesses =
      DiscoveryRepositories.current
          .businesses()
          .map((b) => b.city.trim())
          .where((c) => c.isNotEmpty)
          .toSet()
          .toList()
        ..sort();
  return fromBusinesses;
}

List<String> discoveryLiveCategories() {
  final categories = DiscoveryRepositories.current.categories;
  if (categories.isNotEmpty) return categories;
  final fromBusinesses =
      DiscoveryRepositories.current
          .businesses()
          .map((b) => b.category.trim())
          .where((c) => c.isNotEmpty)
          .toSet()
          .toList()
        ..sort();
  return fromBusinesses;
}

PageRoute<T> discoveryGlassPageRoute<T>(
  Widget page, {
  bool fullscreenDialog = false,
}) {
  return SlideRoute<T>(page: page, fullscreenDialog: fullscreenDialog);
}

void showDiscoveryMessage(BuildContext context, String message) {
  final overlay = Overlay.of(context);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => Positioned(
      left: 20,
      right: 20,
      bottom: 122,
      child: DiscoveryGlassNotice(message: message),
    ),
  );
  overlay.insert(entry);
  Future<void>.delayed(const Duration(seconds: 2), entry.remove);
}

void showDiscoveryDriverAddress(BuildContext context, Business business) {
  Navigator.push<void>(
    context,
    discoveryGlassPageRoute(
      DiscoveryDriverAddressScreen(business: business),
      fullscreenDialog: true,
    ),
  );
}

class DiscoveryEmptyCard extends StatelessWidget {
  final String title;
  final String description;
  const DiscoveryEmptyCard(this.title, this.description, {super.key});

  @override
  Widget build(BuildContext context) => _DiscoveryInfoText(
    children: [
      Text(title, style: context.appTheme.text.sectionTitle),
      const SizedBox(height: 6),
      Text(description, style: context.appTheme.text.caption),
    ],
  );
}

class _DiscoveryInfoText extends StatelessWidget {
  final List<Widget> children;
  const _DiscoveryInfoText({required this.children});

  @override
  Widget build(BuildContext context) => DiscoveryGlassSurface(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    radius: discoveryGlassCardRadius,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );
}

class DiscoveryGlassSearchField extends StatefulWidget {
  final String placeholder;
  final ValueChanged<String> onChanged;
  const DiscoveryGlassSearchField({
    super.key,
    required this.placeholder,
    required this.onChanged,
  });

  @override
  State<DiscoveryGlassSearchField> createState() =>
      _DiscoveryGlassSearchFieldState();
}

class _DiscoveryGlassSearchFieldState extends State<DiscoveryGlassSearchField>
    with SingleTickerProviderStateMixin {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  late final AnimationController _cancelReveal;
  late final Animation<double> _cancelFade;
  late final Animation<Offset> _cancelSlide;

  @override
  void initState() {
    super.initState();
    _cancelReveal = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
      reverseDuration: const Duration(milliseconds: 110),
    );
    final curved = CurvedAnimation(
      parent: _cancelReveal,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _cancelFade = curved;
    _cancelSlide = Tween<Offset>(
      begin: const Offset(0.28, 0),
      end: Offset.zero,
    ).animate(curved);
    _focusNode.addListener(_syncCancelWithFocus);
  }

  void _syncCancelWithFocus() {
    // Show with keyboard focus, but do NOT hide on unfocus — scroll dismisses
    // the keyboard without dismissing «Отмена».
    if (_focusNode.hasFocus) _showCancel();
  }

  void _showCancel() {
    if (_cancelReveal.isAnimating &&
        _cancelReveal.status == AnimationStatus.forward) {
      return;
    }
    if (_cancelReveal.isCompleted) return;
    _cancelReveal.forward();
  }

  void _hideCancel() {
    if (_cancelReveal.isDismissed) return;
    _cancelReveal.reverse();
  }

  @override
  void dispose() {
    _focusNode.removeListener(_syncCancelWithFocus);
    _cancelReveal.dispose();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _clear() {
    _controller.clear();
    widget.onChanged('');
    setState(() {});
  }

  void _cancel() {
    _clear();
    _focusNode.unfocus();
    _hideCancel();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final hasText = _controller.text.isNotEmpty;
    return TapRegion(
      groupId: 'discovery_search',
      // Dismiss keyboard only — keep «Отмена» until the user taps it.
      // (List scroll hits outside this region and must not hide Cancel.)
      onTapOutside: (_) => _focusNode.unfocus(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Listener(
              behavior: HitTestBehavior.translucent,
              // Reveal cancel + always focus on any press in the search chrome
              // (icon, padding, empty placeholder — not only the text hit target).
              onPointerDown: (_) {
                _showCancel();
                if (!_focusNode.hasFocus) {
                  _focusNode.requestFocus();
                }
              },
              child: DiscoveryGlassSurface(
                radius: discoveryGlassControlRadius,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 16,
                ),
                child: Row(
                  children: [
                    HugeIcon(
                      icon: HugeIcons.strokeRoundedSearch01,
                      color: theme.textSecondary,
                      size: 23,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Stack(
                        alignment: Alignment.centerLeft,
                        children: [
                          if (!hasText)
                            IgnorePointer(
                              child: Text(
                                widget.placeholder,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.text.body.copyWith(
                                  color: theme.textMuted,
                                ),
                              ),
                            ),
                          EditableText(
                            controller: _controller,
                            focusNode: _focusNode,
                            style: theme.text.body,
                            cursorColor: theme.accent,
                            backgroundCursorColor: theme.textMuted,
                            keyboardType: TextInputType.text,
                            textInputAction: TextInputAction.search,
                            maxLines: 1,
                            onChanged: (value) {
                              setState(() {});
                              widget.onChanged(value);
                            },
                            onSubmitted: (_) => _focusNode.unfocus(),
                          ),
                        ],
                      ),
                    ),
                    if (hasText)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _clear,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: HugeIcon(
                            icon: HugeIcons.strokeRoundedCancel01,
                            size: 18,
                            color: theme.textMuted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _cancelReveal,
            builder: (context, child) {
              final t = _cancelReveal.value;
              return IgnorePointer(
                ignoring: t < 0.05,
                child: ClipRect(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    widthFactor: t,
                    child: child,
                  ),
                ),
              );
            },
            child: FadeTransition(
              opacity: _cancelFade,
              child: SlideTransition(
                position: _cancelSlide,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _cancel,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Text(
                      'Отмена',
                      maxLines: 1,
                      softWrap: false,
                      style: theme.text.body.copyWith(
                        color: theme.accent,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DiscoveryGlassSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double? width;
  const DiscoveryGlassSurface({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.radius = discoveryGlassControlRadius,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Container(
      width: width,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: theme.shadow.withValues(alpha: theme.isDark ? .3 : .1),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: LightweightLiquidGlass(
        settings: theme.cleanGlassSettings(
          thickness: 12,
          blur: 14,
          glassColor: theme.card.withValues(alpha: theme.isDark ? .48 : .88),
        ),
        shape: LiquidRoundedSuperellipse(borderRadius: radius),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: theme.glassCard,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: theme.glassControlBorder),
          ),
          child: child,
        ),
      ),
    );
  }
}

class DiscoveryGlassButton extends StatelessWidget {
  final String label;
  final List<List<dynamic>>? icon;
  final VoidCallback onTap;
  const DiscoveryGlassButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final foreground = theme.textPrimary;
    final resolvedIcon = icon;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: DiscoveryGlassSurface(
        radius: discoveryGlassControlRadius,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (resolvedIcon != null) ...[
              HugeIcon(icon: resolvedIcon, size: 18, color: foreground),
              const SizedBox(width: 7),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                textAlign: TextAlign.center,
                style: theme.text.button.copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DiscoveryGlassIconButton extends StatelessWidget {
  final String label;
  final List<List<dynamic>> icon;
  final VoidCallback onTap;
  const DiscoveryGlassIconButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      onTap: onTap,
      child: DiscoveryGlassSurface(
        radius: AppDimens.radiusFull,
        padding: const EdgeInsets.all(14),
        child: HugeIcon(
          icon: icon,
          color: context.appTheme.textPrimary,
          size: 22,
        ),
      ),
    ),
  );
}

class DiscoveryGlassChip extends StatelessWidget {
  final String label;
  final List<List<dynamic>> icon;
  final VoidCallback onTap;
  final bool selected;
  const DiscoveryGlassChip({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final selectedFg = theme.isDark ? const Color(0xFF0B0D10) : AppColors.white;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        HugeIcon(
          icon: icon,
          size: 18,
          color: selected ? selectedFg : theme.textSecondary,
        ),
        const SizedBox(width: 7),
        Text(
          label,
          style: theme.text.label.copyWith(
            color: selected ? selectedFg : theme.textPrimary,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );

    return GestureDetector(
      onTap: onTap,
      child: AnimatedScale(
        scale: selected ? 1.04 : 1,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        child: selected
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.accent,
                  borderRadius: BorderRadius.circular(AppDimens.radiusFull),
                  border: Border.all(color: theme.accent, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: theme.accent.withValues(alpha: 0.38),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 10,
                  ),
                  child: content,
                ),
              )
            : DiscoveryGlassSurface(
                radius: AppDimens.radiusFull,
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 10,
                ),
                child: content,
              ),
      ),
    );
  }
}

class DiscoveryGlassListRow extends StatelessWidget {
  final String label;
  final String? subtitle;
  final List<List<dynamic>>? icon;
  final VoidCallback onTap;
  const DiscoveryGlassListRow({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final resolvedIcon = icon;
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: DiscoveryGlassSurface(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              if (resolvedIcon != null) ...[
                HugeIcon(icon: resolvedIcon, color: theme.accent, size: 21),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: theme.text.label),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(subtitle!, style: theme.text.caption),
                    ],
                  ],
                ),
              ),
              HugeIcon(
                icon: HugeIcons.strokeRoundedArrowRight01,
                color: theme.textSecondary,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DiscoveryGlassHeader extends StatelessWidget {
  final String title;
  final VoidCallback onBack;
  final Widget? trailing;
  const DiscoveryGlassHeader({
    super.key,
    required this.title,
    required this.onBack,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
    child: Row(
      children: [
        AppBackButton(onTap: onBack),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.appTheme.text.navTitle,
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    ),
  );
}

class DiscoveryGlassNotice extends StatelessWidget {
  final String message;
  const DiscoveryGlassNotice({super.key, required this.message});

  @override
  Widget build(BuildContext context) => DiscoveryGlassSurface(
    radius: AppDimens.radiusFull,
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
    child: Text(
      message,
      textAlign: TextAlign.center,
      style: context.appTheme.text.label,
    ),
  );
}

class DiscoveryCityGlassPopup extends StatelessWidget {
  final String currentCity;
  final LayerLink anchorLink;
  final Animation<double> animation;
  const DiscoveryCityGlassPopup({
    super.key,
    required this.currentCity,
    required this.anchorLink,
    required this.animation,
  });

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.pop(context),
        ),
      ),
      CompositedTransformFollower(
        link: anchorLink,
        showWhenUnlinked: false,
        targetAnchor: Alignment.bottomCenter,
        followerAnchor: Alignment.topLeft,
        offset: const Offset(-36, 8),
        child: FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: .12, end: 1).animate(animation),
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 230,
              child: DiscoveryGlassSurface(
                radius: discoveryGlassCardRadius,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (discoveryLiveCities().isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          'Города появятся, когда бизнесы присоединятся',
                          style: context.appTheme.text.caption,
                        ),
                      )
                    else
                      ...discoveryLiveCities().map(
                        (city) => GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => Navigator.pop(context, city),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    city,
                                    style: context.appTheme.text.label,
                                  ),
                                ),
                                if (city == currentCity)
                                  HugeIcon(
                                    icon: HugeIcons.strokeRoundedTick02,
                                    color: context.appTheme.accent,
                                    size: 19,
                                  ),
                              ],
                            ),
                          ),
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
  );
}

class DiscoveryDriverAddressScreen extends StatelessWidget {
  final Business business;
  const DiscoveryDriverAddressScreen({super.key, required this.business});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return ColoredBox(
      color: theme.background,
      child: SafeArea(
        child: Column(
          children: [
            DiscoveryGlassHeader(
              title: 'Покажите водителю',
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      business.name.zhHans.trim().isNotEmpty
                          ? business.name.zhHans
                          : business.name.resolve(),
                      style: theme.text.display.copyWith(fontSize: 34),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 28),
                    DiscoveryGlassSurface(
                      padding: const EdgeInsets.all(22),
                      child: Text(
                        business.chineseAddress,
                        style: theme.text.title.copyWith(
                          fontSize: 28,
                          height: 1.35,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    if (business.metro.trim().isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(
                        business.metro.trim(),
                        style: theme.text.title.copyWith(
                          fontSize: 22,
                          color: theme.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                    const SizedBox(height: 28),
                    DiscoveryGlassButton(
                      label: '复制地址 · Скопировать',
                      icon: HugeIcons.strokeRoundedCopy01,
                      onTap: () => Clipboard.setData(
                        ClipboardData(
                          text: [
                            business.chineseAddress,
                            if (business.metro.trim().isNotEmpty)
                              business.metro.trim(),
                          ].join('\n'),
                        ),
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
