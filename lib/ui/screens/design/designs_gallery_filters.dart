part of 'designs_gallery_screen.dart';

enum _DesignFilterType { room, style, cost, scale, date }

class _DesignFilterSelection {
  final Set<String> rooms;
  final Set<String> styles;
  final Set<String> costs;
  final Set<String> scales;
  final Set<String> dates;

  const _DesignFilterSelection({
    this.rooms = const <String>{},
    this.styles = const <String>{},
    this.costs = const <String>{},
    this.scales = const <String>{},
    this.dates = const <String>{},
  });

  bool get hasActiveFilters =>
      rooms.isNotEmpty ||
      styles.isNotEmpty ||
      costs.isNotEmpty ||
      scales.isNotEmpty ||
      dates.isNotEmpty;

  int get activeCount =>
      rooms.length +
      styles.length +
      costs.length +
      scales.length +
      dates.length;

  Set<String> valuesFor(_DesignFilterType type) {
    switch (type) {
      case _DesignFilterType.room:
        return rooms;
      case _DesignFilterType.style:
        return styles;
      case _DesignFilterType.cost:
        return costs;
      case _DesignFilterType.scale:
        return scales;
      case _DesignFilterType.date:
        return dates;
    }
  }
}

class _ActiveDesignFilterChipData {
  final String value;
  final List<List<dynamic>>? icon;
  final VoidCallback onRemove;

  const _ActiveDesignFilterChipData({
    required this.value,
    required this.icon,
    required this.onRemove,
  });
}

List<DesignTaxonomyOption> _optionsFor(_DesignFilterType type) {
  switch (type) {
    case _DesignFilterType.room:
      return DesignTaxonomy.roomOptions;
    case _DesignFilterType.style:
      return DesignTaxonomy.styleOptions;
    case _DesignFilterType.cost:
      return DesignTaxonomy.budgetOptions;
    case _DesignFilterType.scale:
      return DesignTaxonomy.scaleOptions;
    case _DesignFilterType.date:
      return DesignTaxonomy.dateOptions;
  }
}

String _categoryLabel(_DesignFilterType type) {
  switch (type) {
    case _DesignFilterType.room:
      return 'Room';
    case _DesignFilterType.style:
      return 'Style';
    case _DesignFilterType.cost:
      return 'Estimated budget';
    case _DesignFilterType.scale:
      return 'Design type';
    case _DesignFilterType.date:
      return 'Sort by';
  }
}

String _categorySummary(
  _DesignFilterType type,
  _DesignFilterSelection selection,
) {
  switch (type) {
    case _DesignFilterType.room:
      return _selectionSummary(selection.rooms, emptyLabel: 'Any');
    case _DesignFilterType.style:
      return _selectionSummary(selection.styles, emptyLabel: 'Any');
    case _DesignFilterType.cost:
      return _selectionSummary(selection.costs, emptyLabel: 'Any');
    case _DesignFilterType.scale:
      return _selectionSummary(selection.scales, emptyLabel: 'Any');
    case _DesignFilterType.date:
      if (selection.dates.isEmpty) return 'Recently updated';
      return _selectionSummary(selection.dates, emptyLabel: 'Recently updated');
  }
}

String _selectionSummary(Set<String> values, {required String emptyLabel}) {
  if (values.isEmpty) return emptyLabel;
  if (values.length == 1) return values.first;
  return '${values.length} selected';
}

String _filterDisplayLabel(_DesignFilterType type, String label) {
  if (type == _DesignFilterType.date && label == 'Newest First') {
    return 'Recently updated';
  }
  if (type == _DesignFilterType.date && label == 'Oldest First') {
    return 'Oldest first';
  }
  if (type == _DesignFilterType.cost) {
    if (label == '< \$1,000') return 'Under \$1k';
    return label.replaceAll(' - ', '-');
  }
  return label;
}

List<List<dynamic>>? _activeChipIcon(_DesignFilterType type, String value) {
  switch (type) {
    case _DesignFilterType.room:
      return DesignTaxonomy.iconFor(DesignTaxonomy.roomOptions, value);
    case _DesignFilterType.style:
      return DesignTaxonomy.iconFor(DesignTaxonomy.styleOptions, value);
    case _DesignFilterType.cost:
      return DesignTaxonomy.budgetChipIcon;
    case _DesignFilterType.scale:
      return DesignTaxonomy.iconFor(DesignTaxonomy.scaleOptions, value);
    case _DesignFilterType.date:
      return DesignTaxonomy.iconFor(DesignTaxonomy.dateOptions, value);
  }
}

extension _AllDesignsScreenFilters on _AllDesignsScreenState {
  _DesignFilterSelection get _currentFilterSelection {
    return _DesignFilterSelection(
      rooms: Set<String>.from(_selectedRooms),
      styles: Set<String>.from(_selectedStyles),
      costs: Set<String>.from(_selectedCosts),
      scales: Set<String>.from(_selectedScales),
      dates: Set<String>.from(_selectedDates),
    );
  }

  bool get _hasActiveFilters => _currentFilterSelection.hasActiveFilters;

  int get _activeFilterCount => _currentFilterSelection.activeCount;

  List<_ActiveDesignFilterChipData> get _activeFilterChips {
    return [
      for (final room in _selectedRooms)
        _ActiveDesignFilterChipData(
          value: _filterDisplayLabel(_DesignFilterType.room, room),
          icon: _activeChipIcon(_DesignFilterType.room, room),
          onRemove: () => _clearSingleFilter(_DesignFilterType.room, room),
        ),
      for (final style in _selectedStyles)
        _ActiveDesignFilterChipData(
          value: _filterDisplayLabel(_DesignFilterType.style, style),
          icon: _activeChipIcon(_DesignFilterType.style, style),
          onRemove: () => _clearSingleFilter(_DesignFilterType.style, style),
        ),
      for (final cost in _selectedCosts)
        _ActiveDesignFilterChipData(
          value: _filterDisplayLabel(_DesignFilterType.cost, cost),
          icon: _activeChipIcon(_DesignFilterType.cost, cost),
          onRemove: () => _clearSingleFilter(_DesignFilterType.cost, cost),
        ),
      for (final scale in _selectedScales)
        _ActiveDesignFilterChipData(
          value: _filterDisplayLabel(_DesignFilterType.scale, scale),
          icon: _activeChipIcon(_DesignFilterType.scale, scale),
          onRemove: () => _clearSingleFilter(_DesignFilterType.scale, scale),
        ),
      for (final date in _selectedDates)
        _ActiveDesignFilterChipData(
          value: _filterDisplayLabel(_DesignFilterType.date, date),
          icon: _activeChipIcon(_DesignFilterType.date, date),
          onRemove: () => _clearSingleFilter(_DesignFilterType.date, date),
        ),
    ];
  }

  Future<void> _showFiltersSheet() async {
    final selection = await Navigator.of(context).push<_DesignFilterSelection>(
      PageRouteBuilder<_DesignFilterSelection>(
        opaque: false,
        barrierDismissible: false,
        barrierColor: const Color(0x00000000),
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 280),
        pageBuilder: (routeContext, animation, secondaryAnimation) {
          return _DesignFiltersOverlay(
            initialSelection: _currentFilterSelection,
            designs: _allDesigns,
            searchQuery: _searchQuery,
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            child,
      ),
    );
    if (!mounted || selection == null) return;
    _applyFilterSelection(selection);
  }

  void _applyFilterSelection(_DesignFilterSelection selection) {
    // ignore: invalid_use_of_protected_member
    setState(() {
      _selectedRooms = Set<String>.from(selection.rooms);
      _selectedStyles = Set<String>.from(selection.styles);
      _selectedCosts = Set<String>.from(selection.costs);
      _selectedScales = Set<String>.from(selection.scales);
      _selectedDates = Set<String>.from(selection.dates);
    });
    _applyFilters();
  }

  void _clearSingleFilter(_DesignFilterType type, String value) {
    // ignore: invalid_use_of_protected_member
    setState(() {
      switch (type) {
        case _DesignFilterType.room:
          _selectedRooms.remove(value);
          break;
        case _DesignFilterType.style:
          _selectedStyles.remove(value);
          break;
        case _DesignFilterType.cost:
          _selectedCosts.remove(value);
          break;
        case _DesignFilterType.scale:
          _selectedScales.remove(value);
          break;
        case _DesignFilterType.date:
          _selectedDates.remove(value);
          break;
      }
    });
    _applyFilters();
  }

  void _clearAllFilters() {
    _applyFilterSelection(const _DesignFilterSelection());
  }
}

class _GalleryFiltersButton extends StatefulWidget {
  final int activeCount;
  final VoidCallback onTap;

  const _GalleryFiltersButton({required this.activeCount, required this.onTap});

  @override
  State<_GalleryFiltersButton> createState() => _GalleryFiltersButtonState();
}

class _GalleryFiltersButtonState extends State<_GalleryFiltersButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final isActive = widget.activeCount > 0;
    final foregroundColor = isActive ? theme.primary : theme.textPrimary;

    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: Semantics(
        button: true,
        label: isActive
            ? 'Open filters, ${widget.activeCount} active'
            : 'Open filters',
        child: AnimatedScale(
          scale: _isPressed ? 0.96 : 1,
          duration: AppMotion.tap,
          curve: AppMotion.emphasize,
          child: SizedBox(
            width: 50,
            height: 50,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: theme.shadow.withValues(
                            alpha: theme.isDark ? 0.26 : 0.12,
                          ),
                          blurRadius: theme.isDark ? 18 : 20,
                          offset: const Offset(0, 7),
                        ),
                      ],
                    ),
                    foregroundDecoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: theme.isDark
                            ? const Color(0x66FFFFFF)
                            : const Color(0xFFE6EDF5),
                        width: 1.15,
                      ),
                    ),
                    child: LiquidGlass.withOwnLayer(
                      settings: LiquidGlassSettings(
                        thickness: theme.isDark ? 24 : 20,
                        blur: theme.isDark ? 20 : 18,
                        glassColor: _isPressed
                            ? (theme.isDark
                                  ? const Color(0x4DFFFFFF)
                                  : const Color(0xF0FFFFFF))
                            : (theme.isDark
                                  ? const Color(0x3AFFFFFF)
                                  : const Color(0xD8FFFFFF)),
                        lightIntensity: theme.isDark ? 1.16 : 1.82,
                        ambientStrength: theme.isDark ? 0.5 : 0.34,
                        saturation: theme.isDark ? 1.12 : 1.24,
                      ),
                      shape: const LiquidRoundedSuperellipse(borderRadius: 18),
                      clipBehavior: Clip.none,
                      child: Center(
                        child: HugeIcon(
                          icon: HugeIcons.strokeRoundedFilterHorizontal,
                          size: 22,
                          color: foregroundColor,
                        ),
                      ),
                    ),
                  ),
                ),
                if (isActive)
                  Positioned(
                    top: -4,
                    right: -4,
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 20,
                        minHeight: 20,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(
                        color: theme.primary,
                        border: Border.all(color: theme.background, width: 2),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${widget.activeCount}',
                        style: AppTextStyles.caption.copyWith(
                          color: theme.background,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DesignFiltersOverlay extends StatefulWidget {
  final _DesignFilterSelection initialSelection;
  final List<Design> designs;
  final String searchQuery;

  const _DesignFiltersOverlay({
    required this.initialSelection,
    required this.designs,
    required this.searchQuery,
  });

  @override
  State<_DesignFiltersOverlay> createState() => _DesignFiltersOverlayState();
}

class _DesignFiltersOverlayState extends State<_DesignFiltersOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _dragController;
  late Set<String> _selectedRooms;
  late Set<String> _selectedStyles;
  late Set<String> _selectedCosts;
  late Set<String> _selectedScales;
  late Set<String> _selectedDates;

  @override
  void initState() {
    super.initState();

    _selectedRooms = Set<String>.from(widget.initialSelection.rooms);
    _selectedStyles = Set<String>.from(widget.initialSelection.styles);
    _selectedCosts = Set<String>.from(widget.initialSelection.costs);
    _selectedScales = Set<String>.from(widget.initialSelection.scales);
    _selectedDates = Set<String>.from(widget.initialSelection.dates);

    _dragController =
        AnimationController(
          vsync: this,
          duration: AppMotion.fast,
          lowerBound: 0,
          upperBound: 1,
        )..addListener(() {
          if (mounted) setState(() {});
        });
  }

  @override
  void dispose() {
    _dragController.dispose();
    super.dispose();
  }

  _DesignFilterSelection get _selection {
    return _DesignFilterSelection(
      rooms: Set<String>.from(_selectedRooms),
      styles: Set<String>.from(_selectedStyles),
      costs: Set<String>.from(_selectedCosts),
      scales: Set<String>.from(_selectedScales),
      dates: Set<String>.from(_selectedDates),
    );
  }

  int _matchingCountFor(_DesignFilterSelection selection) {
    var results = List<Design>.from(widget.designs);

    final query = widget.searchQuery.trim().toLowerCase();
    if (query.isNotEmpty) {
      results = results.where((design) {
        return design.roomType.toLowerCase().contains(query) ||
            design.style.toLowerCase().contains(query) ||
            design.budget.toLowerCase().contains(query) ||
            (design.scaleOfChange?.toLowerCase().contains(query) ?? false);
      }).toList();
    }

    return results
        .where(
          (design) =>
              DesignTaxonomy.matchesRoom(selection.rooms, design.roomType),
        )
        .where(
          (design) =>
              DesignTaxonomy.matchesStyle(selection.styles, design.style),
        )
        .where(
          (design) =>
              DesignTaxonomy.matchesBudget(selection.costs, design.budget),
        )
        .where(
          (design) => DesignTaxonomy.matchesScale(
            selection.scales,
            design.scaleOfChange,
          ),
        )
        .length;
  }

  double _dismissDistance(BuildContext context) {
    final viewport = MediaQuery.sizeOf(context);
    return (viewport.height * 0.58).clamp(320.0, 560.0).toDouble();
  }

  void _handleDragStart(DragStartDetails _) {
    if (_dragController.isAnimating) {
      _dragController.stop();
    }
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    final distance = _dismissDistance(context);
    final delta = details.primaryDelta ?? 0;
    if (delta <= 0) return;
    final nextValue = (_dragController.value + delta / distance).clamp(
      0.0,
      1.0,
    );
    _dragController.value = nextValue;
  }

  void _handleDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final shouldDismiss =
        velocity > 900 ||
        _dragController.value > 0.18 ||
        velocity > 0 && _dragController.value > 0.08;
    if (shouldDismiss) {
      unawaited(_animateDismiss());
      return;
    }
    unawaited(_animateSnapBack());
  }

  Future<void> _animateSnapBack() async {
    await _dragController.animateTo(
      0,
      duration: AppMotion.medium,
      curve: AppMotion.emphasize,
    );
    if (!mounted) return;
  }

  Future<void> _animateDismiss() async {
    await _dragController.animateTo(
      1,
      duration: const Duration(milliseconds: 240),
      curve: AppMotion.emphasize,
    );
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  void _toggleOption(_DesignFilterType type, String label) {
    setState(() {
      switch (type) {
        case _DesignFilterType.room:
          if (_selectedRooms.contains(label)) {
            _selectedRooms.clear();
          } else {
            _selectedRooms
              ..clear()
              ..add(label);
          }
          break;
        case _DesignFilterType.style:
          if (_selectedStyles.contains(label)) {
            _selectedStyles.clear();
          } else {
            _selectedStyles
              ..clear()
              ..add(label);
          }
          break;
        case _DesignFilterType.cost:
          if (_selectedCosts.contains(label)) {
            _selectedCosts.clear();
          } else {
            _selectedCosts
              ..clear()
              ..add(label);
          }
          break;
        case _DesignFilterType.scale:
          if (_selectedScales.contains(label)) {
            _selectedScales.clear();
          } else {
            _selectedScales
              ..clear()
              ..add(label);
          }
          break;
        case _DesignFilterType.date:
          if (_selectedDates.contains(label)) {
            _selectedDates.clear();
          } else {
            _selectedDates
              ..clear()
              ..add(label);
          }
          break;
      }
    });
  }

  void _clearCategory(_DesignFilterType type) {
    setState(() {
      switch (type) {
        case _DesignFilterType.room:
          _selectedRooms.clear();
          break;
        case _DesignFilterType.style:
          _selectedStyles.clear();
          break;
        case _DesignFilterType.cost:
          _selectedCosts.clear();
          break;
        case _DesignFilterType.scale:
          _selectedScales.clear();
          break;
        case _DesignFilterType.date:
          _selectedDates.clear();
          break;
      }
    });
  }

  void _clearAll() {
    setState(() {
      _selectedRooms.clear();
      _selectedStyles.clear();
      _selectedCosts.clear();
      _selectedScales.clear();
      _selectedDates.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final viewport = MediaQuery.sizeOf(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final bottomSafe = MediaQuery.viewPaddingOf(context).bottom;
    final selection = _selection;
    final matchingCount = _matchingCountFor(selection);
    final routeAnimation =
        ModalRoute.of(context)?.animation ?? const AlwaysStoppedAnimation(1);
    final isCompact = viewport.width < 390;
    final sheetMaxHeight = (viewport.height * (isCompact ? 0.82 : 0.78))
        .clamp(viewport.height * 0.72, viewport.height * 0.88)
        .toDouble();
    final sheetRadius = (viewport.width * 0.062).clamp(20.0, 28.0).toDouble();
    final horizontalPadding = (viewport.width * 0.05)
        .clamp(16.0, 24.0)
        .toDouble();
    final contentGap = (viewport.height * 0.018).clamp(12.0, 18.0).toDouble();
    final sectionGap = (viewport.height * 0.022).clamp(14.0, 22.0).toDouble();
    final handleWidth = (viewport.width * 0.12).clamp(44.0, 58.0).toDouble();
    final handleHeight = (viewport.height * 0.005).clamp(4.0, 6.0).toDouble();
    final dragDistance = _dismissDistance(context);

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).pop(),
            child: AnimatedBuilder(
              animation: routeAnimation,
              builder: (context, _) {
                final opacity =
                    (Curves.easeOut.transform(routeAnimation.value) *
                            (1 - (_dragController.value * 0.35)))
                        .clamp(0.0, 0.34)
                        .toDouble();
                return Container(
                  color: AppColors.black.withValues(alpha: opacity),
                );
              },
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: AnimatedBuilder(
            animation: routeAnimation,
            builder: (context, child) {
              final routeProgress = Curves.easeOutCubic.transform(
                routeAnimation.value,
              );
              final routeSlide =
                  (1 - routeProgress) *
                  (viewport.height * 0.16).clamp(96.0, 150.0).toDouble();
              final dragOffset = _dragController.value * dragDistance;
              final scale = 0.985 + (0.015 * routeProgress);
              final opacity = routeProgress.clamp(0.0, 1.0).toDouble();

              return Opacity(
                opacity: opacity,
                child: Transform.translate(
                  offset: Offset(0, routeSlide + dragOffset),
                  child: Transform.scale(
                    alignment: Alignment.bottomCenter,
                    scale: scale,
                    child: child,
                  ),
                ),
              );
            },
            child: Container(
              width: double.infinity,
              constraints: BoxConstraints(maxHeight: sheetMaxHeight),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(sheetRadius),
                ),
                boxShadow: [
                  BoxShadow(
                    color: theme.glassShadow(),
                    blurRadius: theme.isDark ? 24 : 30,
                    offset: const Offset(0, -6),
                  ),
                ],
              ),
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(sheetRadius),
                ),
                border: Border(
                  top: BorderSide(color: theme.glassBorder, width: 0.9),
                  left: BorderSide(color: theme.glassBorder, width: 0.9),
                  right: BorderSide(color: theme.glassBorder, width: 0.9),
                ),
              ),
              child: LiquidGlass.withOwnLayer(
                settings: LiquidGlassSettings(
                  thickness: theme.isDark ? 26 : 20,
                  blur: theme.isDark ? 22 : 20,
                  glassColor: theme.isDark
                      ? const Color(0xE60A0A0A)
                      : const Color(0xF2FFFFFF),
                  lightIntensity: theme.glassLightIntensity,
                  ambientStrength: theme.glassAmbientStrength,
                  saturation: theme.isDark ? 1.1 : 1.18,
                ),
                shape: LiquidVerticalRoundedSuperellipse(
                  topRadius: sheetRadius,
                  bottomRadius: 0,
                ),
                clipBehavior: Clip.none,
                child: ClipRRect(
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(sheetRadius),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.max,
                    children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onVerticalDragStart: _handleDragStart,
                        onVerticalDragUpdate: _handleDragUpdate,
                        onVerticalDragEnd: _handleDragEnd,
                        onVerticalDragCancel: () =>
                            unawaited(_animateSnapBack()),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            horizontalPadding,
                            contentGap,
                            horizontalPadding,
                            contentGap,
                          ),
                          child: Column(
                            children: [
                              Container(
                                width: handleWidth,
                                height: handleHeight,
                                decoration: BoxDecoration(
                                  color: theme.border,
                                  borderRadius: BorderRadius.circular(
                                    AppDimens.radiusFull,
                                  ),
                                ),
                              ),
                              SizedBox(height: contentGap),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Filters',
                                          style: AppTextStyles.sectionTitle,
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          "Find the designs you're looking for",
                                          style: AppTextStyles.body.copyWith(
                                            color: theme.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (selection.hasActiveFilters)
                                    _SheetTextButton(
                                      label: 'Reset',
                                      onTap: _clearAll,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      Container(height: 1, color: theme.border),
                      Expanded(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                            0,
                            sectionGap,
                            0,
                            sectionGap,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final type in _DesignFilterType.values) ...[
                                _FilterSheetSection(
                                  type: type,
                                  title: _categoryLabel(type),
                                  summary: _categorySummary(type, selection),
                                  selectedValues: selection.valuesFor(type),
                                  options: _optionsFor(type),
                                  sidePadding: horizontalPadding,
                                  onClear: selection.valuesFor(type).isEmpty
                                      ? null
                                      : () => _clearCategory(type),
                                  onOptionTap: (option) =>
                                      _toggleOption(type, option.label),
                                ),
                                if (type != _DesignFilterType.values.last)
                                  SizedBox(height: sectionGap),
                              ],
                            ],
                          ),
                        ),
                      ),
                      Container(height: 1, color: theme.border),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          contentGap * 0.75,
                          horizontalPadding,
                          contentGap + bottomSafe + bottomInset,
                        ),
                        child: Row(
                          children: [
                            if (selection.hasActiveFilters) ...[
                              _SheetTextButton(
                                label: 'Clear filters',
                                onTap: _clearAll,
                              ),
                              const SizedBox(width: AppDimens.gapS),
                            ],
                            Expanded(
                              child: _SheetApplyButton(
                                resultCount: matchingCount,
                                onTap: matchingCount == 0
                                    ? null
                                    : () =>
                                          Navigator.of(context).pop(selection),
                              ),
                            ),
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
    );
  }
}

String _sentenceCase(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return trimmed;
  final lower = trimmed.toLowerCase();
  return lower[0].toUpperCase() + lower.substring(1);
}

class _FilterSheetSection extends StatelessWidget {
  final _DesignFilterType type;
  final String title;
  final String summary;
  final Set<String> selectedValues;
  final List<DesignTaxonomyOption> options;
  final double sidePadding;
  final VoidCallback? onClear;
  final ValueChanged<DesignTaxonomyOption> onOptionTap;

  const _FilterSheetSection({
    required this.type,
    required this.title,
    required this.summary,
    required this.selectedValues,
    required this.options,
    required this.sidePadding,
    required this.onClear,
    required this.onOptionTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final viewport = MediaQuery.sizeOf(context);
    final sectionBottomGap = (viewport.height * 0.02)
        .clamp(6.0, 10.0)
        .toDouble();
    final displaySummary = type == _DesignFilterType.date
        ? _filterDisplayLabel(type, summary)
        : summary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: sidePadding),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyles.body.copyWith(
                    color: theme.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: AppDimens.gapS),
              Text(
                displaySummary,
                style: AppTextStyles.label.copyWith(
                  color: selectedValues.isEmpty
                      ? theme.textMuted
                      : theme.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (onClear != null)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: _SheetTextButton(label: 'Clear', onTap: onClear),
                ),
            ],
          ),
        ),
        SizedBox(height: sectionBottomGap),
        _buildOptionsBody(),
      ],
    );
  }

  Widget _buildOptionsBody() {
    switch (type) {
      case _DesignFilterType.room:
        return _VisualOptionRow(
          type: type,
          options: options,
          selectedValues: selectedValues,
          onOptionTap: onOptionTap,
          tileWidth: 108,
          imageHeight: 80,
          useSentenceCase: true,
          leadingAllLabel: 'All rooms',
          onClearAll: onClear,
          sidePadding: sidePadding,
        );
      case _DesignFilterType.style:
        return _VisualOptionRow(
          type: type,
          options: options,
          selectedValues: selectedValues,
          onOptionTap: onOptionTap,
          tileWidth: 100,
          imageHeight: 122,
          sidePadding: sidePadding,
        );
      case _DesignFilterType.cost:
        return _VisualOptionRow(
          type: type,
          options: options,
          selectedValues: selectedValues,
          onOptionTap: onOptionTap,
          tileWidth: 100,
          imageHeight: 72,
          sidePadding: sidePadding,
        );
      case _DesignFilterType.scale:
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: sidePadding),
          child: _ScaleOptionsRow(
            options: options,
            selectedValues: selectedValues,
            onOptionTap: onOptionTap,
          ),
        );
      case _DesignFilterType.date:
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: sidePadding),
          child: _SortOptionsList(
            options: options,
            selectedValues: selectedValues,
            onOptionTap: onOptionTap,
          ),
        );
    }
  }
}

class _VisualOptionRow extends StatelessWidget {
  final _DesignFilterType type;
  final List<DesignTaxonomyOption> options;
  final Set<String> selectedValues;
  final ValueChanged<DesignTaxonomyOption> onOptionTap;
  final double tileWidth;
  final double imageHeight;
  final bool useSentenceCase;
  final String? leadingAllLabel;
  final VoidCallback? onClearAll;
  final double sidePadding;

  const _VisualOptionRow({
    required this.type,
    required this.options,
    required this.selectedValues,
    required this.onOptionTap,
    required this.tileWidth,
    required this.imageHeight,
    this.useSentenceCase = false,
    this.leadingAllLabel,
    this.onClearAll,
    required this.sidePadding,
  });

  @override
  Widget build(BuildContext context) {
    final rowHeight = imageHeight + 36;
    return SizedBox(
      height: rowHeight,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.symmetric(horizontal: sidePadding),
        clipBehavior: Clip.none,
        children: [
          if (leadingAllLabel != null) ...[
            _AllOptionTile(
              label: leadingAllLabel!,
              isSelected: selectedValues.isEmpty,
              width: tileWidth,
              imageHeight: imageHeight,
              onTap: selectedValues.isEmpty ? () {} : (onClearAll ?? () {}),
            ),
            const SizedBox(width: 10),
          ],
          for (var i = 0; i < options.length; i++) ...[
            _VisualOptionTile(
              type: type,
              option: options[i],
              isSelected: selectedValues.contains(options[i].label),
              onTap: () => onOptionTap(options[i]),
              width: tileWidth,
              imageHeight: imageHeight,
              displayLabel: useSentenceCase
                  ? _sentenceCase(options[i].label)
                  : _filterDisplayLabel(type, options[i].label),
            ),
            if (i != options.length - 1) const SizedBox(width: 10),
          ],
        ],
      ),
    );
  }
}

class _AllOptionTile extends StatefulWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final double width;
  final double imageHeight;

  const _AllOptionTile({
    required this.label,
    required this.isSelected,
    required this.onTap,
    required this.width,
    required this.imageHeight,
  });

  @override
  State<_AllOptionTile> createState() => _AllOptionTileState();
}

class _AllOptionTileState extends State<_AllOptionTile> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final isSelected = widget.isSelected;
    const radius = 14.0;

    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _isPressed ? 0.96 : 1,
        duration: AppMotion.tap,
        curve: AppMotion.emphasize,
        child: SizedBox(
          width: widget.width,
          child: Column(
            children: [
              SizedBox(
                width: widget.width,
                height: widget.imageHeight,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radius),
                    boxShadow: [
                      BoxShadow(
                        color: theme.shadow.withValues(
                          alpha: isSelected
                              ? (theme.isDark ? 0.32 : 0.16)
                              : (theme.isDark ? 0.18 : 0.07),
                        ),
                        blurRadius: isSelected ? 15 : 10,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radius),
                    border: Border.all(
                      color: isSelected
                          ? theme.primary
                          : (theme.isDark
                                ? const Color(0x4DFFFFFF)
                                : const Color(0xFFE0E7EF)),
                      width: isSelected ? 1.7 : 1.05,
                    ),
                  ),
                  child: LiquidGlass.withOwnLayer(
                    settings: LiquidGlassSettings(
                      thickness: theme.isDark ? 22 : 18,
                      blur: theme.isDark ? 18 : 16,
                      glassColor: isSelected
                          ? (theme.isDark
                                ? const Color(0x42FFFFFF)
                                : const Color(0xE8FFFFFF))
                          : (theme.isDark
                                ? const Color(0x2FFFFFFF)
                                : const Color(0xCFFFFFFF)),
                      lightIntensity: theme.isDark ? 1.12 : 1.7,
                      ambientStrength: theme.isDark ? 0.5 : 0.32,
                      saturation: theme.isDark ? 1.1 : 1.22,
                    ),
                    shape: const LiquidRoundedSuperellipse(
                      borderRadius: radius,
                    ),
                    clipBehavior: Clip.none,
                    child: Center(
                      child: HugeIcon(
                        icon: HugeIcons.strokeRoundedGridView,
                        size: 22,
                        color: isSelected ? theme.primary : theme.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 7),
              Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTextStyles.label.copyWith(
                  color: theme.textPrimary,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VisualOptionTile extends StatefulWidget {
  final _DesignFilterType type;
  final DesignTaxonomyOption option;
  final bool isSelected;
  final VoidCallback onTap;
  final double width;
  final double imageHeight;
  final String displayLabel;

  const _VisualOptionTile({
    required this.type,
    required this.option,
    required this.isSelected,
    required this.onTap,
    required this.width,
    required this.imageHeight,
    required this.displayLabel,
  });

  @override
  State<_VisualOptionTile> createState() => _VisualOptionTileState();
}

class _VisualOptionTileState extends State<_VisualOptionTile> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final isSelected = widget.isSelected;
    const radius = 14.0;

    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _isPressed ? 0.96 : 1,
        duration: AppMotion.tap,
        curve: AppMotion.emphasize,
        child: SizedBox(
          width: widget.width,
          child: Column(
            children: [
              SizedBox(
                width: widget.width,
                height: widget.imageHeight,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (isSelected)
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(radius),
                            boxShadow: [
                              BoxShadow(
                                color: theme.shadow.withValues(
                                  alpha: theme.isDark ? 0.3 : 0.16,
                                ),
                                blurRadius: 14,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                        ),
                      ),
                    Positioned.fill(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(radius),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            widget.option.image != null
                                ? _FilterOptionImage(
                                    image: widget.option.image!,
                                    type: widget.type,
                                  )
                                : ColoredBox(
                                    color: theme.surfaceAlt,
                                    child: Center(
                                      child: HugeIcon(
                                        icon:
                                            widget.option.icon ??
                                            HugeIcons.strokeRoundedImage01,
                                        size: 26,
                                        color: theme.textMuted,
                                      ),
                                    ),
                                  ),
                            if (isSelected)
                              ColoredBox(
                                color: theme.primary.withValues(alpha: 0.16),
                              ),
                          ],
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(radius),
                          border: Border.all(
                            color: isSelected
                                ? theme.primary
                                : theme.border.withValues(alpha: 0.5),
                            width: isSelected ? 2 : 1,
                          ),
                        ),
                      ),
                    ),
                    if (isSelected)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: theme.primary,
                            border: Border.all(
                              color: theme.background,
                              width: 1.5,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: HugeIcon(
                            icon: HugeIcons.strokeRoundedTick02,
                            size: 12,
                            color: theme.background,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 7),
              Text(
                widget.displayLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTextStyles.label.copyWith(
                  color: theme.textPrimary,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterOptionImage extends StatelessWidget {
  final String image;
  final _DesignFilterType type;

  const _FilterOptionImage({required this.image, required this.type});

  @override
  Widget build(BuildContext context) {
    if (type == _DesignFilterType.scale) {
      return Image.asset(
        _centeredScaleImage(image),
        fit: BoxFit.cover,
        alignment: Alignment.center,
      );
    }

    return Image.asset(image, fit: BoxFit.cover, alignment: Alignment.center);
  }

  String _centeredScaleImage(String image) {
    final lower = image.toLowerCase();
    if (lower.contains('reimagine')) {
      return 'assets/onboarding/questions_image/scale/reimagine-centered.webp';
    }
    if (lower.contains('refresh')) {
      return 'assets/onboarding/questions_image/scale/refresh-centered.webp';
    }
    return image;
  }
}

class _ScaleOptionsRow extends StatelessWidget {
  final List<DesignTaxonomyOption> options;
  final Set<String> selectedValues;
  final ValueChanged<DesignTaxonomyOption> onOptionTap;

  const _ScaleOptionsRow({
    required this.options,
    required this.selectedValues,
    required this.onOptionTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < options.length; i++) ...[
          Expanded(
            child: _ScaleOptionCard(
              option: options[i],
              isSelected: selectedValues.contains(options[i].label),
              onTap: () => onOptionTap(options[i]),
            ),
          ),
          if (i != options.length - 1) const SizedBox(width: 10),
        ],
      ],
    );
  }
}

class _ScaleOptionCard extends StatefulWidget {
  final DesignTaxonomyOption option;
  final bool isSelected;
  final VoidCallback onTap;

  const _ScaleOptionCard({
    required this.option,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_ScaleOptionCard> createState() => _ScaleOptionCardState();
}

class _ScaleOptionCardState extends State<_ScaleOptionCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final isSelected = widget.isSelected;
    const radius = 16.0;
    const imageHeight = 92.0;

    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _isPressed ? 0.97 : 1,
        duration: AppMotion.tap,
        curve: AppMotion.emphasize,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: imageHeight,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (isSelected)
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(radius),
                          boxShadow: [
                            BoxShadow(
                              color: theme.shadow.withValues(
                                alpha: theme.isDark ? 0.3 : 0.16,
                              ),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(radius),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          widget.option.image != null
                              ? _FilterOptionImage(
                                  image: widget.option.image!,
                                  type: _DesignFilterType.scale,
                                )
                              : ColoredBox(
                                  color: theme.surfaceAlt,
                                  child: Center(
                                    child: HugeIcon(
                                      icon:
                                          widget.option.icon ??
                                          HugeIcons.strokeRoundedSofa01,
                                      size: 28,
                                      color: theme.textMuted,
                                    ),
                                  ),
                                ),
                          if (isSelected)
                            ColoredBox(
                              color: theme.primary.withValues(alpha: 0.16),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(radius),
                        border: Border.all(
                          color: isSelected
                              ? theme.primary
                              : theme.border.withValues(alpha: 0.5),
                          width: isSelected ? 2 : 1,
                        ),
                      ),
                    ),
                  ),
                  if (isSelected)
                    Positioned(
                      top: 7,
                      right: 7,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: theme.primary,
                          border: Border.all(
                            color: theme.background,
                            width: 1.5,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: HugeIcon(
                          icon: HugeIcons.strokeRoundedTick02,
                          size: 13,
                          color: theme.background,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.option.label,
              style: AppTextStyles.body.copyWith(
                color: theme.textPrimary,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
            if (widget.option.subtitle != null) ...[
              const SizedBox(height: 2),
              Text(
                widget.option.subtitle!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption.copyWith(
                  color: theme.textSecondary,
                  height: 1.25,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SortOptionsList extends StatelessWidget {
  final List<DesignTaxonomyOption> options;
  final Set<String> selectedValues;
  final ValueChanged<DesignTaxonomyOption> onOptionTap;

  const _SortOptionsList({
    required this.options,
    required this.selectedValues,
    required this.onOptionTap,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveSelected = selectedValues.isEmpty
        ? const <String>{'Newest First'}
        : selectedValues;

    return Column(
      children: [
        for (var i = 0; i < options.length; i++) ...[
          _SortOptionRow(
            label: _filterDisplayLabel(
              _DesignFilterType.date,
              options[i].label,
            ),
            icon: options[i].icon,
            isSelected: effectiveSelected.contains(options[i].label),
            onTap: () => onOptionTap(options[i]),
          ),
          if (i != options.length - 1) const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _SortOptionRow extends StatefulWidget {
  final String label;
  final List<List<dynamic>>? icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _SortOptionRow({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_SortOptionRow> createState() => _SortOptionRowState();
}

class _SortOptionRowState extends State<_SortOptionRow> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final isSelected = widget.isSelected;
    const radius = 28.0;
    final iconColor = isSelected ? theme.primary : theme.textSecondary;

    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _isPressed ? 0.985 : 1,
        duration: AppMotion.tap,
        curve: AppMotion.emphasize,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            boxShadow: [
              BoxShadow(
                color: theme.shadow.withValues(
                  alpha: isSelected
                      ? (theme.isDark ? 0.28 : 0.12)
                      : (theme.isDark ? 0.18 : 0.055),
                ),
                blurRadius: isSelected ? 16 : 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: isSelected
                  ? theme.primary.withValues(alpha: theme.isDark ? 0.72 : 0.48)
                  : (theme.isDark
                        ? const Color(0x4DFFFFFF)
                        : const Color(0xFFE0E7EF)),
              width: isSelected ? 1.5 : 1.05,
            ),
          ),
          child: LiquidGlass.withOwnLayer(
            settings: LiquidGlassSettings(
              thickness: theme.isDark ? 22 : 18,
              blur: theme.isDark ? 18 : 16,
              glassColor: isSelected
                  ? (theme.isDark
                        ? const Color(0x42FFFFFF)
                        : const Color(0xE8FFFFFF))
                  : (_isPressed
                        ? (theme.isDark
                              ? const Color(0x38FFFFFF)
                              : const Color(0xE0FFFFFF))
                        : (theme.isDark
                              ? const Color(0x2FFFFFFF)
                              : const Color(0xCFFFFFFF))),
              lightIntensity: theme.isDark ? 1.12 : 1.7,
              ambientStrength: theme.isDark ? 0.5 : 0.32,
              saturation: theme.isDark ? 1.1 : 1.22,
            ),
            shape: const LiquidRoundedSuperellipse(borderRadius: radius),
            clipBehavior: Clip.none,
            child: Container(
              constraints: const BoxConstraints(minHeight: 54),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              child: Row(
                children: [
                  HugeIcon(
                    icon: widget.icon ?? HugeIcons.strokeRoundedArrowDown01,
                    size: 20,
                    color: iconColor,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.label,
                      style: AppTextStyles.body.copyWith(
                        color: theme.textPrimary,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w600,
                      ),
                    ),
                  ),
                  if (isSelected)
                    HugeIcon(
                      icon: HugeIcons.strokeRoundedTick02,
                      size: 18,
                      color: theme.primary,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetTextButton extends StatefulWidget {
  final String label;
  final VoidCallback? onTap;

  const _SheetTextButton({required this.label, required this.onTap});

  @override
  State<_SheetTextButton> createState() => _SheetTextButtonState();
}

class _SheetTextButtonState extends State<_SheetTextButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final isEnabled = widget.onTap != null;

    return GestureDetector(
      onTapDown: isEnabled ? (_) => setState(() => _isPressed = true) : null,
      onTapUp: isEnabled ? (_) => setState(() => _isPressed = false) : null,
      onTapCancel: isEnabled ? () => setState(() => _isPressed = false) : null,
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: AppMotion.quick,
        curve: AppMotion.standard,
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimens.gapS,
          vertical: AppDimens.gapXS,
        ),
        decoration: BoxDecoration(
          color: _isPressed ? theme.surfaceAlt : const Color(0x00000000),
          borderRadius: BorderRadius.circular(AppDimens.radiusS),
        ),
        child: Text(
          widget.label,
          style: AppTextStyles.label.copyWith(
            color: isEnabled
                ? theme.primary
                : theme.textMuted.withValues(alpha: 0.8),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _SheetApplyButton extends StatefulWidget {
  final int resultCount;
  final VoidCallback? onTap;

  const _SheetApplyButton({required this.resultCount, required this.onTap});

  @override
  State<_SheetApplyButton> createState() => _SheetApplyButtonState();
}

class _SheetApplyButtonState extends State<_SheetApplyButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final isEnabled = widget.onTap != null;
    final label = widget.resultCount == 0
        ? 'No matching designs'
        : widget.resultCount == 1
        ? 'View 1 design'
        : 'Show ${widget.resultCount} designs';

    return GestureDetector(
      onTapDown: isEnabled ? (_) => setState(() => _isPressed = true) : null,
      onTapUp: isEnabled ? (_) => setState(() => _isPressed = false) : null,
      onTapCancel: isEnabled ? () => setState(() => _isPressed = false) : null,
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _isPressed ? 0.99 : 1,
        duration: AppMotion.tap,
        curve: AppMotion.emphasize,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.standard,
          height: 48,
          decoration: BoxDecoration(
            color: isEnabled
                ? theme.primary
                : theme.textMuted.withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(AppDimens.radiusFull),
            boxShadow: [
              if (!_isPressed && isEnabled)
                BoxShadow(
                  color: theme.shadowSoft,
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
            ],
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppTextStyles.button.copyWith(
              color: isEnabled ? theme.background : theme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _ActiveDesignFiltersSection extends StatelessWidget {
  final List<_ActiveDesignFilterChipData> chips;
  final VoidCallback onClearAll;

  const _ActiveDesignFiltersSection({
    required this.chips,
    required this.onClearAll,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppDimens.gapS,
      runSpacing: AppDimens.gapS,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final chip in chips)
          _ActiveDesignFilterChip(
            label: chip.value,
            icon: chip.icon,
            onRemove: chip.onRemove,
          ),
        if (chips.length > 1) _ActiveFilterClearButton(onTap: onClearAll),
      ],
    );
  }
}

class _ActiveFilterClearButton extends StatefulWidget {
  final VoidCallback onTap;

  const _ActiveFilterClearButton({required this.onTap});

  @override
  State<_ActiveFilterClearButton> createState() =>
      _ActiveFilterClearButtonState();
}

class _ActiveFilterClearButtonState extends State<_ActiveFilterClearButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _isPressed ? 0.97 : 1,
        duration: AppMotion.tap,
        curve: AppMotion.emphasize,
        child: AnimatedContainer(
          duration: AppMotion.quick,
          curve: AppMotion.standard,
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimens.gapS,
            vertical: AppDimens.gapXS,
          ),
          decoration: BoxDecoration(
            color: _isPressed ? theme.surfaceAlt : const Color(0x00000000),
            borderRadius: BorderRadius.circular(AppDimens.radiusS),
          ),
          child: Text(
            'Clear',
            style: AppTextStyles.label.copyWith(
              color: theme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _ActiveDesignFilterChip extends StatefulWidget {
  final String label;
  final List<List<dynamic>>? icon;
  final VoidCallback onRemove;

  const _ActiveDesignFilterChip({
    required this.label,
    required this.icon,
    required this.onRemove,
  });

  @override
  State<_ActiveDesignFilterChip> createState() =>
      _ActiveDesignFilterChipState();
}

class _ActiveDesignFilterChipState extends State<_ActiveDesignFilterChip> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _isPressed ? 0.98 : 1,
        duration: AppMotion.tap,
        curve: AppMotion.emphasize,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            boxShadow: [
              BoxShadow(
                color: theme.glassShadow(pressed: _isPressed),
                blurRadius: theme.isDark ? 14 : 18,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: theme.glassBorder, width: 0.9),
          ),
          child: LiquidGlass.withOwnLayer(
            settings: LiquidGlassSettings(
              thickness: theme.isDark ? 18 : 14,
              blur: theme.isDark ? 14 : 12,
              glassColor: _isPressed ? theme.glassCardPressed : theme.glassCard,
              lightIntensity: theme.glassLightIntensity,
              ambientStrength: theme.glassAmbientStrength,
              saturation: theme.isDark ? 1.05 : 1.12,
            ),
            shape: const LiquidRoundedSuperellipse(borderRadius: 999),
            clipBehavior: Clip.none,
            child: Container(
              constraints: const BoxConstraints(minHeight: 38, maxWidth: 260),
              padding: const EdgeInsets.fromLTRB(12, 7, 5, 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.icon != null) ...[
                    HugeIcon(
                      icon: widget.icon!,
                      size: AppDimens.iconSizeS,
                      color: theme.textSecondary,
                    ),
                    const SizedBox(width: AppDimens.gapXS),
                  ],
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 220),
                    child: Text(
                      widget.label,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.label.copyWith(
                        color: theme.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppDimens.gapXS),
                  GestureDetector(
                    onTap: widget.onRemove,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: theme.textSecondary.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: HugeIcon(
                        icon: HugeIcons.strokeRoundedCancel01,
                        size: AppDimens.iconSizeS,
                        color: theme.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
