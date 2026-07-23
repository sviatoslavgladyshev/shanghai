import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../core/theme/theme.dart';
import '../../../data/design_taxonomy.dart';
import '../../../data/models/design.dart';
import '../../../data/models/furniture_item.dart';
import '../../../services/design_share_service.dart';
import '../../../services/design_service.dart';
import '../../../services/model_cache_service.dart';
import '../../../services/room_service.dart';
import '../../widgets/cards/design_card.dart';
import '../../widgets/inputs/apple_search_bar.dart';
import '../../widgets/misc/header_app.dart';
import '../../widgets/misc/screen_scaffold.dart';
import '../../widgets/misc/slide_route.dart';
import '../../widgets/modals/confirm_dialog.dart';
import '../../widgets/modals/design_context_menu.dart';
import 'design_result_screen.dart';
import '../room/scan_flow_screen.dart';

part 'designs_gallery_filters.dart';
part 'designs_gallery_actions.dart';

class AllDesignsScreen extends StatefulWidget {
  final List<Design>? mockDesigns;
  final bool embeddedInTab;

  const AllDesignsScreen({
    super.key,
    this.mockDesigns,
    this.embeddedInTab = false,
  });

  @override
  State<AllDesignsScreen> createState() => _AllDesignsScreenState();
}

class _AllDesignsScreenState extends State<AllDesignsScreen>
    with AutomaticKeepAliveClientMixin<AllDesignsScreen> {
  List<Design> _allDesigns = [];
  List<Design> _filteredDesigns = [];
  List<_GalleryCategorySummary> _categorySummaries = const [];
  bool _isLoading = true;
  String _searchQuery = '';

  Set<String> _selectedRooms = <String>{};
  Set<String> _selectedStyles = <String>{};
  Set<String> _selectedCosts = <String>{};
  Set<String> _selectedScales = <String>{};
  Set<String> _selectedDates = <String>{};

  Timer? _debounce;
  StreamSubscription<List<Design>>? _designsSubscription;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final mock = widget.mockDesigns;
    if (mock != null) {
      _allDesigns = mock;
      _isLoading = false;
      _categorySummaries = _buildCategorySummaries();
      _filteredDesigns = _filteredDesignsSnapshot();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_precacheCategoryAssets());
      });
      return;
    }

    final cached = DesignService.cachedDesigns;
    if (cached != null && cached.isNotEmpty) {
      _allDesigns = cached
          .where((design) => design.hasRenderablePreview)
          .toList();
      _isLoading = false;
      _categorySummaries = _buildCategorySummaries();
      _filteredDesigns = _filteredDesignsSnapshot();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_precacheCategoryAssets());
        unawaited(
          DesignService.precacheDesignThumbnailsInContext(
            context,
            cached,
            maxCount: 4,
            cacheWidth: 620,
          ),
        );
      });
    }

    _loadDesigns();
    _listenToDesignStream();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _designsSubscription?.cancel();
    super.dispose();
  }

  void _listenToDesignStream() {
    _designsSubscription?.cancel();
    _designsSubscription = DesignService.watchUserDesigns(limit: 100).listen((
      designs,
    ) {
      if (!mounted) return;
      setState(() {
        _allDesigns = designs
            .where((design) => design.hasRenderablePreview)
            .toList();
        _categorySummaries = _buildCategorySummaries();
        _filteredDesigns = _filteredDesignsSnapshot();
        _isLoading = false;
      });
      unawaited(_precacheCategoryAssets());
    });
  }

  Future<void> _loadDesigns() async {
    if (_allDesigns.isEmpty) {
      setState(() => _isLoading = true);
    }
    final designs = await DesignService.fetchUserDesigns(limit: 100);
    if (!mounted) return;

    setState(() {
      _allDesigns = designs
          .where((design) => design.hasRenderablePreview)
          .toList();
      _categorySummaries = _buildCategorySummaries();
      _filteredDesigns = _filteredDesignsSnapshot();
      _isLoading = false;
    });
    unawaited(_precacheCategoryAssets());
    unawaited(
      DesignService.precacheDesignThumbnailsInContext(
        context,
        designs,
        maxCount: 4,
        cacheWidth: 620,
      ),
    );
  }

  void _applyFilters() {
    setState(() => _filteredDesigns = _filteredDesignsSnapshot());
  }

  List<Design> _filteredDesignsSnapshot() {
    var results = List<Design>.from(_allDesigns);

    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      results = results.where((d) {
        return d.roomType.toLowerCase().contains(q) ||
            d.style.toLowerCase().contains(q) ||
            d.budget.toLowerCase().contains(q) ||
            (d.scaleOfChange?.toLowerCase().contains(q) ?? false);
      }).toList();
    }

    results = results
        .where((d) => DesignTaxonomy.matchesRoom(_selectedRooms, d.roomType))
        .where((d) => DesignTaxonomy.matchesStyle(_selectedStyles, d.style))
        .where((d) => DesignTaxonomy.matchesBudget(_selectedCosts, d.budget))
        .where(
          (d) => DesignTaxonomy.matchesScale(_selectedScales, d.scaleOfChange),
        )
        .toList();

    if (DesignTaxonomy.selectedDateSortFor(_selectedDates) == 'Oldest First') {
      results.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    } else {
      results.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }

    return results;
  }

  List<_GalleryCategorySummary> _buildCategorySummaries() {
    final buckets = <String, _GalleryCategoryAccumulator>{};

    void add({
      required _GalleryCategoryKind kind,
      required String value,
      required String label,
      String? assetImage,
    }) {
      final trimmedValue = value.trim();
      final trimmedLabel = label.trim();
      if (trimmedValue.isEmpty || trimmedLabel.isEmpty) return;
      final key = '${kind.name}:$trimmedValue'.toLowerCase();
      final existing = buckets[key];
      if (existing == null) {
        buckets[key] = _GalleryCategoryAccumulator(
          kind: kind,
          value: trimmedValue,
          label: trimmedLabel,
          assetImage: assetImage,
        )..count = 1;
        return;
      }
      existing.count += 1;
      existing.assetImage ??= assetImage;
    }

    for (final design in _allDesigns) {
      final roomOption = DesignTaxonomy.optionFor(
        DesignTaxonomy.roomOptions,
        design.roomType,
      );
      add(
        kind: _GalleryCategoryKind.room,
        value: roomOption?.label ?? design.roomType,
        label: roomOption?.label ?? design.roomType,
        assetImage: roomOption?.image,
      );

      final styleOption = DesignTaxonomy.optionFor(
        DesignTaxonomy.styleOptions,
        design.style,
      );
      add(
        kind: _GalleryCategoryKind.style,
        value: styleOption?.label ?? design.style,
        label: styleOption?.label ?? design.style,
        assetImage: styleOption?.image,
      );
    }

    for (final option in DesignTaxonomy.budgetOptions) {
      final count = _allDesigns
          .where(
            (design) =>
                DesignTaxonomy.matchesBudget([option.label], design.budget),
          )
          .length;
      if (count == 0) continue;
      buckets['${_GalleryCategoryKind.budget.name}:${option.label}'
          .toLowerCase()] = _GalleryCategoryAccumulator(
        kind: _GalleryCategoryKind.budget,
        value: option.label,
        label: option.label,
        assetImage: option.image,
      )..count = count;
    }

    for (final option in DesignTaxonomy.scaleOptions) {
      final count = _allDesigns
          .where(
            (design) => DesignTaxonomy.matchesScale([
              option.label,
            ], design.scaleOfChange),
          )
          .length;
      if (count == 0) continue;
      buckets['${_GalleryCategoryKind.scale.name}:${option.label}'
          .toLowerCase()] = _GalleryCategoryAccumulator(
        kind: _GalleryCategoryKind.scale,
        value: option.label,
        label: option.label,
        assetImage: option.image,
      )..count = count;
    }

    final summaries = buckets.values
        .map((item) => item.toSummary())
        .toList(growable: false);
    summaries.sort((a, b) {
      final countCompare = b.count.compareTo(a.count);
      if (countCompare != 0) return countCompare;
      final kindCompare = a.kind.index.compareTo(b.kind.index);
      if (kindCompare != 0) return kindCompare;
      return a.label.compareTo(b.label);
    });

    final byKind = <_GalleryCategoryKind, List<_GalleryCategorySummary>>{
      for (final kind in _GalleryCategoryKind.values)
        kind: summaries.where((item) => item.kind == kind).toList(),
    };
    final ordered = <_GalleryCategorySummary>[];
    final seen = <String>{};

    void addOne(_GalleryCategorySummary item) {
      if (!seen.add(item.key)) return;
      ordered.add(item);
    }

    void addTop(_GalleryCategoryKind kind, int count) {
      for (final item in byKind[kind]!.take(count)) {
        addOne(item);
      }
    }

    addTop(_GalleryCategoryKind.room, 3);
    addTop(_GalleryCategoryKind.style, 3);
    addTop(_GalleryCategoryKind.budget, 4);
    addTop(_GalleryCategoryKind.scale, 2);

    for (final item in summaries) {
      if (ordered.length >= 14) break;
      addOne(item);
    }

    return ordered.toList(growable: false);
  }

  Future<void> _precacheCategoryAssets() async {
    final cacheWidth = (172 * MediaQuery.devicePixelRatioOf(context)).round();
    final assets = _categorySummaries
        .map((category) => category.assetImage?.trim())
        .whereType<String>()
        .where((asset) => asset.isNotEmpty)
        .toSet();
    for (final asset in assets) {
      if (!mounted) return;
      await precacheImage(
        ResizeImage(AssetImage(asset), width: cacheWidth),
        context,
      );
    }
  }

  bool _isCategoryActive(_GalleryCategorySummary category) {
    return switch (category.kind) {
      _GalleryCategoryKind.room => _selectedRooms.contains(category.value),
      _GalleryCategoryKind.style => _selectedStyles.contains(category.value),
      _GalleryCategoryKind.budget => _selectedCosts.contains(category.value),
      _GalleryCategoryKind.scale => _selectedScales.contains(category.value),
    };
  }

  void _applyCategory(_GalleryCategorySummary category) {
    final wasActive = _isCategoryActive(category);
    setState(() {
      _selectedRooms = <String>{};
      _selectedStyles = <String>{};
      _selectedCosts = <String>{};
      _selectedScales = <String>{};
      if (wasActive) return;

      switch (category.kind) {
        case _GalleryCategoryKind.room:
          _selectedRooms = {category.value};
          break;
        case _GalleryCategoryKind.style:
          _selectedStyles = {category.value};
          break;
        case _GalleryCategoryKind.budget:
          _selectedCosts = {category.value};
          break;
        case _GalleryCategoryKind.scale:
          _selectedScales = {category.value};
          break;
      }
    });
    _applyFilters();
  }

  void _openScanFlow() {
    debugPrint(
      '[NavTrace] ${DateTime.now().toIso8601String()} event=designs_gallery.open_scan_flow_start',
    );
    Navigator.of(context).push(SlideRoute(page: const ScanFlowScreen()));
  }

  void _toggleDateSort() {
    final isOldest =
        DesignTaxonomy.selectedDateSortFor(_selectedDates) == 'Oldest First';
    setState(() {
      _selectedDates = isOldest ? <String>{} : <String>{'Oldest First'};
      _filteredDesigns = _filteredDesignsSnapshot();
    });
  }

  String get _designListTitle {
    if (_selectedRooms.length == 1) return '${_selectedRooms.first} designs';
    if (_selectedStyles.length == 1) {
      return '${_selectedStyles.first} designs';
    }
    if (_selectedCosts.length == 1) return '${_selectedCosts.first} designs';
    if (_selectedScales.length == 1) return '${_selectedScales.first} designs';
    return 'All designs';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = context.appTheme;
    final viewport = MediaQuery.sizeOf(context);
    final screenWidth = viewport.width;
    final screenHeight = viewport.height;
    final horizontalPadding = (screenWidth * 0.04).clamp(12.0, 18.0).toDouble();
    final dynamicTopPadding = (screenHeight * 0.018)
        .clamp(10.0, 18.0)
        .toDouble();
    final controlGap = (screenHeight * 0.014).clamp(8.0, 14.0).toDouble();
    final sortLabel =
        DesignTaxonomy.selectedDateSortFor(_selectedDates) == 'Oldest First'
        ? 'Oldest first'
        : 'Recently updated';
    final categories = _isLoading
        ? const <_GalleryCategorySummary>[]
        : _categorySummaries;

    return ScreenScaffold(
      header: widget.embeddedInTab
          ? null
          : AppHeader(
              title: 'Your designs',
              showBackButton: true,
              showBorder: false,
              actions: [_GalleryCameraButton(onTap: _openScanFlow)],
            ),
      bodyColor: theme.background,
      includeBottomSafeArea: false,
      children: [
        if (widget.embeddedInTab)
          Padding(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              AppDimens.gapM,
              horizontalPadding,
              AppDimens.gapS,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Your designs',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.screenTitle.copyWith(
                      color: theme.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                _GalleryCameraButton(onTap: _openScanFlow),
              ],
            ),
          ),
        Padding(
          padding: EdgeInsets.only(
            left: horizontalPadding,
            right: horizontalPadding,
            top: dynamicTopPadding,
            bottom: controlGap,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: AppleSearchBar(
                      placeholder: 'Search designs',
                      height: 50,
                      radius: 24,
                      onChanged: (value) {
                        _debounce?.cancel();
                        _debounce = Timer(
                          const Duration(milliseconds: 200),
                          () {
                            if (!mounted) return;
                            setState(() => _searchQuery = value);
                            _applyFilters();
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  _GalleryFiltersButton(
                    activeCount: _activeFilterCount,
                    onTap: _showFiltersSheet,
                  ),
                ],
              ),
              SizedBox(height: controlGap),
              _GalleryResultSummaryRow(
                count: _filteredDesigns.length,
                sortLabel: sortLabel,
                onSortTap: _toggleDateSort,
              ),
              if (_hasActiveFilters) ...[
                SizedBox(height: controlGap),
                _ActiveDesignFiltersSection(
                  chips: _activeFilterChips,
                  onClearAll: _clearAllFilters,
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final listWidth = constraints.maxWidth;
              final listPadding = (listWidth * 0.04)
                  .clamp(12.0, 20.0)
                  .toDouble();
              final itemGap = (listWidth * 0.04).clamp(14.0, 20.0).toDouble();
              final bottomPadding =
                  MediaQuery.viewPaddingOf(context).bottom +
                  (widget.embeddedInTab ? AppDimens.bottomNavHeight + 12 : 28);

              if (_isLoading) {
                return _DesignsLoadingList(
                  padding: EdgeInsets.fromLTRB(
                    listPadding,
                    4,
                    listPadding,
                    bottomPadding,
                  ),
                  itemGap: itemGap,
                );
              }
              if (_filteredDesigns.isEmpty) {
                final hasNoSavedDesigns =
                    _allDesigns.isEmpty &&
                    !_hasActiveFilters &&
                    _searchQuery.isEmpty;
                return _GalleryEmptyState(
                  title: hasNoSavedDesigns
                      ? 'Your first design starts here'
                      : 'No matching designs',
                  subtitle: hasNoSavedDesigns
                      ? 'Take a photo of a room to create your first interior concept.'
                      : 'Try removing a filter or searching for something else.',
                  actionLabel: hasNoSavedDesigns
                      ? 'Create a design'
                      : (_hasActiveFilters ? 'Clear filters' : null),
                  onAction: hasNoSavedDesigns
                      ? () => Navigator.of(
                          context,
                        ).push(SlideRoute(page: const ScanFlowScreen()))
                      : (_hasActiveFilters ? _clearAllFilters : null),
                );
              }

              return CustomScrollView(
                key: const PageStorageKey<String>('designs_gallery_list'),
                physics: const BouncingScrollPhysics(),
                scrollCacheExtent: const ScrollCacheExtent.pixels(840),
                slivers: [
                  if (categories.isNotEmpty) ...[
                    SliverToBoxAdapter(child: SizedBox(height: controlGap)),
                    SliverToBoxAdapter(
                      child: _GalleryCategoryRail(
                        categories: categories,
                        horizontalPadding: horizontalPadding,
                        isActive: _isCategoryActive,
                        onTap: _applyCategory,
                      ),
                    ),
                    SliverToBoxAdapter(child: SizedBox(height: controlGap)),
                  ],
                  SliverToBoxAdapter(
                    child: _GalleryDesignListTitle(
                      title: _designListTitle,
                      count: _filteredDesigns.length,
                      horizontalPadding: listPadding,
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      listPadding,
                      8,
                      listPadding,
                      bottomPadding,
                    ),
                    sliver: SliverList.separated(
                      itemCount: _filteredDesigns.length,
                      separatorBuilder: (context, index) =>
                          SizedBox(height: itemGap),
                      itemBuilder: (context, index) {
                        final design = _filteredDesigns[index];
                        return RepaintBoundary(
                          child: DesignCard(
                            key: ValueKey(design.id),
                            design: design,
                            onTap: () => _openDesign(design),
                            onLongPressStartAt: (position) =>
                                _showDesignActions(design, position),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _GalleryResultSummaryRow extends StatelessWidget {
  final int count;
  final String sortLabel;
  final VoidCallback onSortTap;

  const _GalleryResultSummaryRow({
    required this.count,
    required this.sortLabel,
    required this.onSortTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final countLabel = count == 1 ? '1 design' : '$count designs';

    return Row(
      children: [
        Expanded(
          child: Text(
            countLabel,
            style: TextStyle(
              color: theme.textSecondary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        _GallerySortButton(label: sortLabel, onTap: onSortTap),
      ],
    );
  }
}

class _GallerySortButton extends StatefulWidget {
  final String label;
  final VoidCallback onTap;

  const _GallerySortButton({required this.label, required this.onTap});

  @override
  State<_GallerySortButton> createState() => _GallerySortButtonState();
}

class _GallerySortButtonState extends State<_GallerySortButton> {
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
      child: Semantics(
        button: true,
        label: 'Sort designs by ${widget.label}',
        child: AnimatedScale(
          scale: _isPressed ? 0.97 : 1,
          duration: AppMotion.tap,
          curve: AppMotion.emphasize,
          child: Container(
            constraints: const BoxConstraints(minHeight: 32),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: theme.surface.withValues(alpha: theme.isDark ? 0.45 : 0.7),
              borderRadius: BorderRadius.circular(AppDimens.radiusFull),
              border: Border.all(color: theme.border.withValues(alpha: 0.72)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.label,
                  style: TextStyle(
                    color: theme.textMuted,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 5),
                HugeIcon(
                  icon: HugeIcons.strokeRoundedSorting01,
                  size: 15,
                  color: theme.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GalleryCameraButton extends StatelessWidget {
  final VoidCallback onTap;

  const _GalleryCameraButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: theme.shadow.withValues(alpha: theme.isDark ? 0.24 : 0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: GlassButton.custom(
        width: 42,
        height: 42,
        label: 'Scan room',
        useOwnLayer: true,
        shape: const LiquidOval(),
        settings: LiquidGlassSettings(
          thickness: 18,
          blur: 18,
          glassColor: theme.glassControl,
          lightIntensity: theme.isDark ? 1.0 : theme.glassLightIntensity,
          ambientStrength: theme.isDark ? 0.5 : theme.glassAmbientStrength,
          saturation: theme.isDark ? 1.1 : 1.18,
        ),
        interactionScale: 1.04,
        stretch: 0.18,
        glowColor: theme.glassHighlight.withValues(
          alpha: theme.isDark ? 0.12 : 0.35,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: theme.glassControlOverlay,
            border: Border.all(color: theme.glassControlBorder, width: 0.75),
          ),
          child: Center(
            child: HugeIcon(
              icon: HugeIcons.strokeRoundedCamera01,
              size: 20,
              color: theme.textPrimary,
            ),
          ),
        ),
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
      ),
    );
  }
}

class _GalleryDesignListTitle extends StatelessWidget {
  final String title;
  final int count;
  final double horizontalPadding;

  const _GalleryDesignListTitle({
    required this.title,
    required this.count,
    required this.horizontalPadding,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final countLabel = count == 1 ? '1 item' : '$count items';

    return Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        AppDimens.gapS,
        horizontalPadding,
        AppDimens.gapXS,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.sectionTitle.copyWith(
                color: theme.textPrimary,
                letterSpacing: 0,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            countLabel,
            style: AppTextStyles.caption.copyWith(
              color: theme.textMuted,
              fontWeight: FontWeight.w700,
              letterSpacing: 0,
            ),
          ),
        ],
      ),
    );
  }
}

enum _GalleryCategoryKind { room, style, budget, scale }

class _GalleryCategorySummary {
  final _GalleryCategoryKind kind;
  final String value;
  final String label;
  final int count;
  final String? assetImage;

  const _GalleryCategorySummary({
    required this.kind,
    required this.value,
    required this.label,
    required this.count,
    this.assetImage,
  });

  String get typeLabel {
    return switch (kind) {
      _GalleryCategoryKind.room => 'Room',
      _GalleryCategoryKind.style => 'Category',
      _GalleryCategoryKind.budget => 'Budget',
      _GalleryCategoryKind.scale => 'Scale',
    };
  }

  String get countLabel => count == 1 ? '1 design' : '$count designs';

  String get key => '${kind.name}:$value'.toLowerCase();
}

class _GalleryCategoryAccumulator {
  final _GalleryCategoryKind kind;
  final String value;
  final String label;
  String? assetImage;
  int count = 0;

  _GalleryCategoryAccumulator({
    required this.kind,
    required this.value,
    required this.label,
    this.assetImage,
  });

  _GalleryCategorySummary toSummary() {
    return _GalleryCategorySummary(
      kind: kind,
      value: value,
      label: label,
      count: count,
      assetImage: assetImage,
    );
  }
}

class _GalleryCategoryRail extends StatelessWidget {
  final List<_GalleryCategorySummary> categories;
  final double horizontalPadding;
  final bool Function(_GalleryCategorySummary category) isActive;
  final ValueChanged<_GalleryCategorySummary> onTap;

  const _GalleryCategoryRail({
    required this.categories,
    required this.horizontalPadding,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          child: Text(
            'Browse by category',
            textAlign: TextAlign.start,
            style: AppTextStyles.sectionTitle.copyWith(
              color: theme.textPrimary,
              letterSpacing: 0,
            ),
          ),
        ),
        const SizedBox(height: 10),
        RepaintBoundary(
          child: SizedBox(
            height: 116,
            child: ListView.separated(
              physics: const BouncingScrollPhysics(),
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              scrollCacheExtent: const ScrollCacheExtent.pixels(360),
              itemCount: categories.length,
              separatorBuilder: (context, index) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final category = categories[index];
                return _GalleryCategoryCard(
                  category: category,
                  active: isActive(category),
                  onTap: () => onTap(category),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _GalleryCategoryCard extends StatelessWidget {
  final _GalleryCategorySummary category;
  final bool active;
  final VoidCallback onTap;

  const _GalleryCategoryCard({
    required this.category,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: Curves.easeOutCubic,
        width: 172,
        height: 116,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: active
                ? theme.primary
                : AppColors.white.withValues(alpha: theme.isDark ? 0.18 : 0.4),
            width: active ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _GalleryCategoryImage(category: category),
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.black.withValues(alpha: active ? 0.2 : 0.34),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category.typeLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.white.withValues(alpha: 0.82),
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    category.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.title.copyWith(
                      color: AppColors.white,
                      fontSize: 18,
                      height: 1.08,
                      letterSpacing: 0,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    category.countLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.white.withValues(alpha: 0.86),
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GalleryCategoryImage extends StatelessWidget {
  final _GalleryCategorySummary category;

  const _GalleryCategoryImage({required this.category});

  @override
  Widget build(BuildContext context) {
    final asset = category.assetImage?.trim();
    if (asset != null && asset.isNotEmpty) {
      final cacheWidth = (172 * MediaQuery.devicePixelRatioOf(context)).round();
      return Image.asset(
        asset,
        fit: BoxFit.cover,
        cacheWidth: cacheWidth,
        filterQuality: FilterQuality.low,
        errorBuilder: (context, error, stackTrace) =>
            _CategoryImageFallback(category: category),
      );
    }

    final theme = context.appTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.lerp(theme.primary, theme.surfaceAlt, 0.72),
      ),
    );
  }
}

class _CategoryImageFallback extends StatelessWidget {
  final _GalleryCategorySummary category;

  const _CategoryImageFallback({required this.category});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.lerp(theme.primary, theme.card, 0.68),
      ),
      child: Center(
        child: HugeIcon(
          icon: _iconFor(category.kind),
          size: 30,
          color: AppColors.white.withValues(alpha: 0.88),
        ),
      ),
    );
  }

  List<List<dynamic>> _iconFor(_GalleryCategoryKind kind) {
    return switch (kind) {
      _GalleryCategoryKind.room => HugeIcons.strokeRoundedSofa01,
      _GalleryCategoryKind.style => HugeIcons.strokeRoundedPaintBoard,
      _GalleryCategoryKind.budget => HugeIcons.strokeRoundedDollarCircle,
      _GalleryCategoryKind.scale => HugeIcons.strokeRoundedSparkles,
    };
  }
}

class _DesignsLoadingList extends StatelessWidget {
  final EdgeInsetsGeometry padding;
  final double itemGap;

  const _DesignsLoadingList({required this.padding, required this.itemGap});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: padding,
      itemCount: 3,
      separatorBuilder: (context, index) => SizedBox(height: itemGap),
      itemBuilder: (context, index) => const _DesignSkeletonCard(),
    );
  }
}

class _DesignSkeletonCard extends StatelessWidget {
  const _DesignSkeletonCard();

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Container(
      height: 330,
      decoration: BoxDecoration(
        color: theme.glassCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.glassBorder, width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: theme.muted.withValues(alpha: 0.72),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SkeletonLine(width: 190, height: 18),
                const SizedBox(height: 10),
                _SkeletonLine(width: 142, height: 13),
                const SizedBox(height: 18),
                Row(
                  children: [
                    _SkeletonLine(width: 116, height: 14),
                    const Spacer(),
                    _SkeletonLine(width: 58, height: 14),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SkeletonLine extends StatelessWidget {
  final double width;
  final double height;

  const _SkeletonLine({required this.width, required this.height});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: theme.muted.withValues(alpha: theme.isDark ? 0.52 : 0.76),
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }
}

class _GalleryEmptyState extends StatelessWidget {
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _GalleryEmptyState({
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final isPrimaryEmptyState = actionLabel == 'Create a design';

    return Align(
      alignment: const Alignment(0, -0.32),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isPrimaryEmptyState) ...[
              Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: theme.primary.withValues(
                    alpha: theme.isDark ? 0.14 : 0.06,
                  ),
                ),
                child: Center(
                  child: HugeIcon(
                    icon: HugeIcons.strokeRoundedHome03,
                    size: 38,
                    color: theme.primary,
                  ),
                ),
              ),
              const SizedBox(height: 22),
            ],
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.sectionTitle.copyWith(
                color: theme.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(
                color: theme.textSecondary,
                height: 1.32,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 20),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onAction,
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  decoration: BoxDecoration(
                    color: theme.primary,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [
                      BoxShadow(
                        color: theme.shadowSoft,
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isPrimaryEmptyState) ...[
                        HugeIcon(
                          icon: HugeIcons.strokeRoundedCamera01,
                          size: 17,
                          color: theme.background,
                        ),
                        const SizedBox(width: 8),
                      ],
                      Text(
                        actionLabel!,
                        style: AppTextStyles.button.copyWith(
                          color: theme.background,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
