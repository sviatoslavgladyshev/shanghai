part of 'discovery_screens.dart';

class TripsScreen extends StatefulWidget {
  const TripsScreen({super.key});

  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends State<TripsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return SafeArea(
      bottom: false,
      child: AnimatedBuilder(
        animation: DiscoveryPreferences.instance,
        builder: (context, _) {
          final localized = AppStrings.forCode(
            DiscoveryPreferences.instance.language.code,
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(localized.trips, style: theme.text.screenTitle),
                    const SizedBox(height: 4),
                    Text(
                      localized.tripsSubtitle,
                      style: theme.text.caption.copyWith(
                        color: theme.textSecondary,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _TripsGlassSwitcher(
                      index: _tab,
                      labels: [localized.messages, localized.plans],
                      onChanged: (value) => setState(() => _tab = value),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _tab == 0
                    ? const ConversationsScreen(embedded: true)
                    : const _TripsPlansPane(),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Two-segment control with a sliding liquid-glass pill — same idea as
/// [CustomBottomNav]'s track + draggable indicator.
class _TripsGlassSwitcher extends StatefulWidget {
  final int index;
  final List<String> labels;
  final ValueChanged<int> onChanged;

  const _TripsGlassSwitcher({
    required this.index,
    required this.labels,
    required this.onChanged,
  });

  @override
  State<_TripsGlassSwitcher> createState() => _TripsGlassSwitcherState();
}

class _TripsGlassSwitcherState extends State<_TripsGlassSwitcher> {
  static const double _height = 52;
  static const double _radius = 26;
  static const double _inset = 4;
  static const double _pillPressedGrowth = 1.06;

  double? _dragLeft;
  int? _pressedIndex;

  bool get _isActive => _pressedIndex != null || _dragLeft != null;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final selectedFg = theme.isDark ? AppColors.white : theme.textPrimary;
    final unselectedFg = theme.isDark
        ? AppColors.white.withValues(alpha: 0.72)
        : theme.textSecondary;
    final trackGlass = theme.isDark ? const Color(0xFF080A0D) : theme.card;

    return LayoutBuilder(
      builder: (context, constraints) {
        final barWidth = constraints.maxWidth;
        final count = widget.labels.length;
        final tabWidth = barWidth / count;
        final selectedIndex = widget.index.clamp(0, count - 1).toInt();

        final minLeft = _inset;
        final maxLeft = barWidth - tabWidth + _inset;
        final restingLeft = (selectedIndex * tabWidth + _inset).clamp(
          minLeft,
          maxLeft,
        );
        final indicatorLeft = (_dragLeft ?? restingLeft).clamp(
          minLeft,
          maxLeft,
        );

        final restPillWidth = tabWidth - (_inset * 2);
        final restPillHeight = _height - (_inset * 2);
        final currentPillWidth = _isActive
            ? restPillWidth * _pillPressedGrowth
            : restPillWidth;
        final currentPillHeight = _isActive
            ? restPillHeight * _pillPressedGrowth
            : restPillHeight;

        final pillCenterX = indicatorLeft + restPillWidth / 2;
        final pillCenterY = _height / 2;
        final currentPillLeft = pillCenterX - currentPillWidth / 2;
        final currentPillTop = pillCenterY - currentPillHeight / 2;

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragUpdate: (details) {
            final pointerLeft = (details.localPosition.dx - tabWidth / 2).clamp(
              minLeft,
              maxLeft,
            );
            setState(() => _dragLeft = pointerLeft);
            final rawIndex = ((pointerLeft - _inset) / tabWidth).round().clamp(
              0,
              count - 1,
            );
            if (rawIndex != widget.index) widget.onChanged(rawIndex);
          },
          onHorizontalDragEnd: (_) => setState(() => _dragLeft = null),
          onHorizontalDragCancel: () => setState(() => _dragLeft = null),
          child: Container(
            height: _height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_radius),
              boxShadow: [
                BoxShadow(
                  color: theme.shadow.withValues(
                    alpha: theme.isDark ? 0.42 : 0.14,
                  ),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_radius),
              border: Border.all(
                color: theme.isDark
                    ? const Color(0x52FFFFFF)
                    : theme.glassBorder,
                width: 1,
              ),
            ),
            child: LiquidGlass.withOwnLayer(
              settings: theme.cleanGlassSettings(
                thickness: 14,
                blur: 14,
                glassColor: trackGlass.withValues(
                  alpha: theme.isDark ? 0.42 : 0.72,
                ),
              ),
              shape: const LiquidRoundedSuperellipse(borderRadius: _radius),
              clipBehavior: Clip.none,
              child: Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.none,
                children: [
                  AnimatedPositioned(
                    duration: Duration(
                      milliseconds: _dragLeft != null ? 90 : 220,
                    ),
                    curve: Curves.easeOutCubic,
                    left: currentPillLeft,
                    top: currentPillTop,
                    width: currentPillWidth,
                    height: currentPillHeight,
                    child: _TripsSwitcherPill(theme: theme, pressed: _isActive),
                  ),
                  Row(
                    children: List.generate(count, (index) {
                      final selected = index == selectedIndex;
                      final pressed = _pressedIndex == index;
                      return Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => widget.onChanged(index),
                          onTapDown: (_) {
                            setState(() {
                              _pressedIndex = index;
                              _dragLeft = index * tabWidth + minLeft;
                            });
                            if (index != widget.index) {
                              widget.onChanged(index);
                            }
                          },
                          onTapCancel: () => setState(() {
                            _pressedIndex = null;
                            _dragLeft = null;
                          }),
                          onTapUp: (_) => setState(() {
                            _pressedIndex = null;
                            _dragLeft = null;
                          }),
                          child: Center(
                            child: AnimatedScale(
                              scale: pressed ? 1.06 : 1,
                              duration: const Duration(milliseconds: 140),
                              curve: pressed
                                  ? Curves.easeOut
                                  : Curves.easeOutBack,
                              child: Text(
                                widget.labels[index],
                                maxLines: 1,
                                style: theme.text.label.copyWith(
                                  color: selected ? selectedFg : unselectedFg,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TripsSwitcherPill extends StatelessWidget {
  final AppThemeData theme;
  final bool pressed;

  const _TripsSwitcherPill({required this.theme, required this.pressed});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: pressed ? 1 : 0),
      duration: const Duration(milliseconds: 200),
      curve: pressed ? Curves.easeOutBack : Curves.easeOut,
      builder: (context, t, _) {
        final settings = LiquidGlassSettings.lerp(
          theme.cleanGlassSettings(
            thickness: 16,
            blur: 14,
            glassColor: AppColors.white.withValues(
              alpha: theme.isDark ? 0.34 : 0.92,
            ),
          ),
          theme.cleanGlassSettings(
            thickness: 20,
            blur: 16,
            glassColor: AppColors.white.withValues(
              alpha: theme.isDark ? 0.44 : 0.98,
            ),
          ),
          t,
        );

        return LiquidGlass.withOwnLayer(
          settings: settings,
          shape: const LiquidRoundedSuperellipse(borderRadius: 22),
          clipBehavior: Clip.none,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.white.withValues(
                alpha: theme.isDark ? 0.12 : 0.58,
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: theme.isDark
                    ? AppColors.white.withValues(alpha: 0.72)
                    : const Color(0xFFB8C2CE).withValues(alpha: 0.78),
                width: 1,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TripsPlansPane extends StatelessWidget {
  const _TripsPlansPane();

  @override
  Widget build(BuildContext context) {
    final repository = DiscoveryRepositories.current;
    final theme = context.appTheme;

    return ValueListenableBuilder<Set<String>>(
      valueListenable: repository.savedIds,
      builder: (context, savedIds, child) {
        final savedBusinesses = repository
            .businesses()
            .where((business) => savedIds.contains(business.id))
            .toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
          children: [
            _InfoPanel(
              children: [
                Text('Мои бронирования', style: theme.text.sectionTitle),
                const SizedBox(height: 5),
                Text(
                  'Предстоящие, завершённые и отменённые записи.',
                  style: theme.text.caption,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: DiscoveryGlassButton(
                    label: 'Открыть бронирования',
                    icon: HugeIcons.strokeRoundedCalendar01,
                    onTap: () => Navigator.push(
                      context,
                      platformRoute(const MyBookingsScreen()),
                    ),
                  ),
                ),
              ],
            ),
            // Trip planning is not wired yet — keep for a later release.
            //             const SizedBox(height: 12),
            //             _InfoPanel(
            //               children: [
            //                 Row(
            //                   children: [
            //                     HugeIcon(
            //                       icon: HugeIcons.strokeRoundedLuggage01,
            //                       color: theme.accent,
            //                       size: 28,
            //                     ),
            //                     const SizedBox(width: 12),
            //                     Expanded(
            //                       child: Column(
            //                         crossAxisAlignment: CrossAxisAlignment.start,
            //                         children: [
            //                           Text(
            //                             'Спланировать поездку',
            //                             style: theme.text.sectionTitle,
            //                           ),
            //                           const SizedBox(height: 4),
            //                           Text(
            //                             'Добавьте город, даты, отель и места по дням.',
            //                             style: theme.text.caption,
            //                           ),
            //                         ],
            //                       ),
            //                     ),
            //                   ],
            //                 ),
            //                 const SizedBox(height: 14),
            //                 SizedBox(
            //                   width: double.infinity,
            //                   child: DiscoveryGlassButton(
            //                     label: 'Создать поездку',
            //                     onTap: () => showDiscoveryMessage(
            //                       context,
            //                       'Создание поездки будет подключено к общему backend.',
            //                     ),
            //                   ),
            //                 ),
            //               ],
            //             ),
            const SizedBox(height: 28),
            Row(
              children: [
                Expanded(
                  child: Text('Сохранённые места', style: theme.text.title),
                ),
                Text('${savedBusinesses.length}', style: theme.text.caption),
              ],
            ),
            const SizedBox(height: 12),
            if (savedBusinesses.isEmpty)
              const DiscoveryEmptyCard(
                'Пока ничего нет',
                'Сохраняйте места из каталога — они появятся здесь и их можно будет добавить в поездку.',
              )
            else
              ...savedBusinesses.map(
                (business) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: BusinessCard(business: business),
                ),
              ),
          ],
        );
      },
    );
  }
}
