part of 'design_result_screen.dart';

// Concept row sizing: a compact, non-scrolling row of cards — the selected
// concept expands to roughly half the row's width (image left, its index
// number right) while the rest collapse to narrow grayscale filmstrip
// thumbnails numbered by index. Tapping a collapsed card expands it and
// collapses the rest.
const double _kConceptRowHeight = 80.0;
const double _kConceptCardRadius = 16.0;
const double _kConceptExpandedFraction = 0.52;

class _DesignResultDetailsView extends StatelessWidget {
  final List<GeneratedRoomConcept> concepts;
  final int selectedConceptIndex;
  final String? thumbnailUrl;
  final String roomType;
  final String style;
  final String totalEstimate;
  final String? scaleOfChange;
  final String? dateLabel;
  final DateTime? createdAt;
  final List<FurnitureItem> furniture;
  final bool isHydratingProducts;
  final bool showThreeDGenerationTimeline;
  final DesignReactionCounts reactionCounts;
  final VoidCallback onPreviewTap;
  final ValueChanged<int> onConceptSelected;

  const _DesignResultDetailsView({
    required this.concepts,
    required this.selectedConceptIndex,
    required this.thumbnailUrl,
    required this.roomType,
    required this.style,
    required this.totalEstimate,
    this.scaleOfChange,
    this.dateLabel,
    this.createdAt,
    required this.furniture,
    required this.isHydratingProducts,
    required this.showThreeDGenerationTimeline,
    this.reactionCounts = const DesignReactionCounts(),
    required this.onPreviewTap,
    required this.onConceptSelected,
  });

  @override
  Widget build(BuildContext context) {
    final viewport = MediaQuery.sizeOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final metrics = _DesignResultLayoutMetrics.fromSize(
          Size(
            constraints.maxWidth,
            constraints.maxHeight.isFinite
                ? constraints.maxHeight
                : viewport.height,
          ),
        );
        // Centers and horizontally insets a section.
        Widget constrained(Widget child) => Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: metrics.contentMaxWidth),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: metrics.horizontalPadding,
              ),
              child: child,
            ),
          ),
        );

        final sections = <Widget>[
          if (showThreeDGenerationTimeline)
            constrained(_ThreeDGenerationTimelineCard(metrics: metrics)),
          if ((thumbnailUrl ?? '').isNotEmpty)
            constrained(
              _DesignPreviewCard(
                imageUrl: thumbnailUrl!,
                metrics: metrics,
                roomType: roomType,
                style: style,
                dateLabel: _heroDateLabel(createdAt, dateLabel),
                onTap: onPreviewTap,
              ),
            ),
          if (concepts.length > 1)
            constrained(
              _DesignConceptsSection(
                concepts: concepts,
                selectedConceptIndex: selectedConceptIndex,
                metrics: metrics,
                onSelected: onConceptSelected,
              ),
            ),
          constrained(
            _DesignMetadataSection(
              roomType: roomType,
              style: style,
              totalEstimate: totalEstimate,
              scaleOfChange: scaleOfChange,
              reactionCounts: reactionCounts,
              metrics: metrics,
            ),
          ),
          constrained(
            _FurnitureSection(
              furniture: furniture,
              roomType: roomType,
              style: style,
              generatedImageUrl: thumbnailUrl,
              totalBudget: totalEstimate,
              metrics: metrics,
              isLoading: isHydratingProducts,
            ),
          ),
        ];

        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.only(
            top: metrics.topPadding,
            bottom: metrics.bottomPadding,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = 0; index < sections.length; index++) ...[
                sections[index],
                if (index < sections.length - 1)
                  SizedBox(height: metrics.sectionSpacing),
              ],
            ],
          ),
        );
      },
    );
  }

  String? _heroDateLabel(DateTime? createdAt, String? fallback) {
    if (createdAt == null) {
      final raw = fallback?.trim();
      return raw == null || raw.isEmpty ? null : raw;
    }
    return '${DateFormatUtils.relative(createdAt)}, ${_formatTime(createdAt)}';
  }

  String _formatTime(DateTime value) {
    final hour = value.hour;
    final minute = value.minute.toString().padLeft(2, '0');
    final period = hour >= 12 ? 'PM' : 'AM';
    final hour12 = hour % 12 == 0 ? 12 : hour % 12;
    return '$hour12:$minute $period';
  }
}

class _ThreeDGenerationTimelineCard extends StatelessWidget {
  final _DesignResultLayoutMetrics metrics;

  const _ThreeDGenerationTimelineCard({required this.metrics});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return _GlassSurface(
      borderRadius: metrics.surfaceRadius,
      padding: EdgeInsets.all(metrics.stateCardPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '3D Generation',
            style: AppTextStyles.sectionTitle.copyWith(
              color: theme.textPrimary,
            ),
          ),
          SizedBox(height: metrics.inlineSpacing),
          Text(
            'Your 2D design is ready. We are building the 3D view separately.',
            style: AppTextStyles.body.copyWith(color: theme.textSecondary),
          ),
          SizedBox(height: metrics.contentSpacing),
          TimelineProgress(
            stageIndex: 1,
            isFailed: false,
            variant: TimelineProgressVariant.threeDGeneration,
          ),
        ],
      ),
    );
  }
}

/// Shared frosted-glass surface for card-like sections on the design result
/// and furniture detail screens, using the app's standard glass tokens.
class _GlassSurface extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;

  const _GlassSurface({
    required this.child,
    required this.borderRadius,
    required this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: theme.glassShadow(),
            blurRadius: theme.isDark ? 18 : 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: theme.glassBorder, width: 0.9),
      ),
      child: LiquidGlass.withOwnLayer(
        settings: LiquidGlassSettings(
          thickness: theme.isDark ? 22 : 16,
          blur: theme.isDark ? 18 : 16,
          glassColor: theme.glassCard,
          lightIntensity: theme.glassLightIntensity,
          ambientStrength: theme.glassAmbientStrength,
          saturation: theme.isDark ? 1.1 : 1.18,
        ),
        shape: LiquidRoundedSuperellipse(borderRadius: borderRadius),
        clipBehavior: Clip.none,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class _DesignPreviewCard extends StatelessWidget {
  final String imageUrl;
  final _DesignResultLayoutMetrics metrics;
  final String roomType;
  final String style;
  final String? dateLabel;
  final VoidCallback onTap;

  const _DesignPreviewCard({
    required this.imageUrl,
    required this.metrics,
    required this.roomType,
    required this.style,
    required this.dateLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final provider = DesignService.getSizedImageProvider(
      imageUrl,
      cacheWidth: 1280,
    );
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: context.appTheme.surfaceAlt,
          borderRadius: BorderRadius.circular(metrics.previewRadius),
          border: Border.all(color: context.appTheme.border, width: 0.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: AspectRatio(
          aspectRatio: 4 / 3,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image(
                image: provider,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
                gaplessPlayback: true,
                frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                  if (wasSynchronouslyLoaded) return child;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(color: context.appTheme.surfaceAlt),
                      Center(
                        child: HugeIcon(
                          icon: HugeIcons.strokeRoundedImage01,
                          size: 32,
                          color: context.appTheme.textMuted,
                        ),
                      ),
                      AnimatedOpacity(
                        opacity: frame == null ? 0 : 1,
                        duration: AppMotion.quick,
                        curve: AppMotion.standard,
                        child: child,
                      ),
                    ],
                  );
                },
                errorBuilder: (context, _, _) => Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: context.appTheme.surfaceAlt),
                    Center(
                      child: HugeIcon(
                        icon: HugeIcons.strokeRoundedImage01,
                        size: 32,
                        color: context.appTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.black.withValues(alpha: 0.04),
                      AppColors.black.withValues(alpha: 0.58),
                    ],
                    stops: const [0.45, 1],
                  ),
                ),
              ),
              Positioned(
                left: metrics.inlineSpacing * 2,
                right: metrics.inlineSpacing * 2,
                bottom: metrics.inlineSpacing * 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      roomType,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.title.copyWith(
                        color: AppColors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: metrics.inlineSpacing / 2),
                    Text(
                      dateLabel == null || dateLabel!.trim().isEmpty
                          ? style
                          : '$style • $dateLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.white.withValues(alpha: 0.88),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DesignConceptsSection extends StatelessWidget {
  final List<GeneratedRoomConcept> concepts;
  final int selectedConceptIndex;
  final _DesignResultLayoutMetrics metrics;
  final ValueChanged<int> onSelected;

  const _DesignConceptsSection({
    required this.concepts,
    required this.selectedConceptIndex,
    required this.metrics,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final showThreeDPrompt = concepts.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppSectionTitle('Design Concepts'),
        if (showThreeDPrompt) ...[
          SizedBox(height: metrics.inlineSpacing),
          Text(
            'Choose the version you want to turn into 3D.',
            style: AppTextStyles.body.copyWith(
              color: context.appTheme.textSecondary,
            ),
          ),
        ],
        // Matches the title→content gap used by the Overview and Furniture
        // sections below (metrics.contentSpacing), rather than a bespoke
        // inlineSpacing-derived value.
        SizedBox(height: metrics.contentSpacing),
        // A fixed, non-scrolling row — every concept is always on screen.
        // The selected card claims roughly half the row's width (see
        // _kConceptExpandedFraction); the rest split the remainder evenly
        // as narrow filmstrip thumbnails. Widths are computed here (rather
        // than via Expanded/flex, which can't animate) so each card's
        // AnimatedContainer can smoothly tween between the two.
        LayoutBuilder(
          builder: (context, constraints) {
            final gap = metrics.inlineSpacing;
            final totalGap = gap * (concepts.length - 1);
            final available = (constraints.maxWidth - totalGap).clamp(
              0.0,
              double.infinity,
            );
            final collapsedCount = concepts.length - 1;
            final expandedWidth = collapsedCount <= 0
                ? available
                : available * _kConceptExpandedFraction;
            final collapsedWidth = collapsedCount > 0
                ? (available - expandedWidth) / collapsedCount
                : 0.0;

            return SizedBox(
              height: _kConceptRowHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var index = 0; index < concepts.length; index++) ...[
                    if (index > 0) SizedBox(width: gap),
                    _ExpandingConceptCard(
                      concept: concepts[index],
                      isSelected: index == selectedConceptIndex,
                      width: index == selectedConceptIndex
                          ? expandedWidth
                          : collapsedWidth,
                      onTap: () => onSelected(index),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

/// A photo card that expands when selected and collapses to a narrow
/// filmstrip thumbnail otherwise. The expanded card splits horizontally —
/// a small color image on the left, just the concept name on the right (no
/// badge/icon at all — the black text panel is the only selection signal).
/// Collapsed cards are grayscale with their index number overlaid, since
/// they're too narrow for legible text.
class _ExpandingConceptCard extends StatelessWidget {
  final GeneratedRoomConcept concept;
  final bool isSelected;
  final double width;
  final VoidCallback onTap;

  const _ExpandingConceptCard({
    required this.concept,
    required this.isSelected,
    required this.width,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.medium,
        curve: AppMotion.emphasize,
        width: width,
        decoration: BoxDecoration(
          // Deliberately not selection-dependent: the image must never pick
          // up a tint/border from selection — only the text panel does.
          color: theme.card,
          borderRadius: BorderRadius.circular(_kConceptCardRadius),
          border: Border.all(color: theme.border, width: 1),
          boxShadow: [
            BoxShadow(
              color: theme.shadow.withValues(alpha: theme.isDark ? 0.2 : 0.06),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        // Belt-and-suspenders: AnimatedContainer's own clipBehavior wasn't
        // reliably rounding the right-hand corners of the black text panel
        // (a solid ColoredBox flush against the card's right edge), so this
        // explicit ClipRRect guarantees it regardless.
        child: ClipRRect(
          borderRadius: BorderRadius.circular(_kConceptCardRadius),
          child: isSelected
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 3,
                      child: _ConceptThumbnail(concept: concept),
                    ),
                    Expanded(
                      flex: 2,
                      child: _ExpandingConceptCaption(concept: concept),
                    ),
                  ],
                )
              : _ConceptThumbnail(
                  concept: concept,
                  grayscale: true,
                  showIndexOverlay: true,
                ),
        ),
      ),
    );
  }
}

// Standard luminance-preserving grayscale matrix, applied via ColorFiltered
// to desaturate collapsed concept thumbnails (same technique used for the
// selection transition in style_image_card.dart).
const List<double> _kGrayscaleMatrix = [
  0.2126,
  0.7152,
  0.0722,
  0,
  0,
  0.2126,
  0.7152,
  0.0722,
  0,
  0,
  0.2126,
  0.7152,
  0.0722,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
];

class _ConceptThumbnail extends StatelessWidget {
  final GeneratedRoomConcept concept;
  final bool grayscale;
  final bool showIndexOverlay;

  const _ConceptThumbnail({
    required this.concept,
    this.grayscale = false,
    this.showIndexOverlay = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final imageUrl = concept.generatedImage;
    final image = StorageUrlUtils.isLikelyImageSource(imageUrl)
        ? Image(
            image: DesignService.getSizedImageProvider(
              imageUrl!,
              cacheWidth: 720,
            ),
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded) return child;
              return AnimatedOpacity(
                opacity: frame == null ? 0 : 1,
                duration: AppMotion.quick,
                curve: AppMotion.standard,
                child: child,
              );
            },
          )
        : Center(
            child: HugeIcon(
              icon: HugeIcons.strokeRoundedSparkles,
              color: theme.textSecondary,
              size: 20,
            ),
          );

    // No fixed size here — the parent gives this a tight constraint
    // already, so Stack.expand fills exactly the space available to it.
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(color: theme.surfaceAlt),
          child: grayscale
              ? ColorFiltered(
                  colorFilter: const ColorFilter.matrix(_kGrayscaleMatrix),
                  child: image,
                )
              : image,
        ),
        if (showIndexOverlay) ...[
          const DecoratedBox(
            decoration: BoxDecoration(color: Color(0x33000000)),
          ),
          Center(
            child: Text(
              '${concept.index}',
              style: AppTextStyles.display.copyWith(
                color: AppColors.white,
                fontSize: 30,
                fontWeight: FontWeight.w800,
                shadows: const [
                  Shadow(color: Color(0xCC000000), blurRadius: 8),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ExpandingConceptCaption extends StatelessWidget {
  final GeneratedRoomConcept concept;

  const _ExpandingConceptCaption({required this.concept});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return ColoredBox(
      color: theme.textPrimary,
      child: Center(
        child: Text(
          '${concept.index}',
          style: AppTextStyles.display.copyWith(
            color: theme.background,
            fontSize: 30,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _DesignMetadataSection extends StatelessWidget {
  final String roomType;
  final String style;
  final String totalEstimate;
  final String? scaleOfChange;
  final DesignReactionCounts reactionCounts;
  final _DesignResultLayoutMetrics metrics;

  const _DesignMetadataSection({
    required this.roomType,
    required this.style,
    required this.totalEstimate,
    this.scaleOfChange,
    this.reactionCounts = const DesignReactionCounts(),
    required this.metrics,
  });

  @override
  Widget build(BuildContext context) {
    final budgetLabel = totalEstimate.trim();
    final roomOption = DesignTaxonomy.optionFor(
      DesignTaxonomy.roomOptions,
      roomType,
    );
    final styleOption = DesignTaxonomy.optionFor(
      DesignTaxonomy.styleOptions,
      style,
    );
    final budgetOption = DesignTaxonomy.optionFor(
      DesignTaxonomy.budgetOptions,
      DesignTaxonomy.budgetBandFor(totalEstimate) ?? totalEstimate,
    );
    final scaleOption = DesignTaxonomy.optionFor(
      DesignTaxonomy.scaleOptions,
      scaleOfChange,
    );
    final items = <_OverviewGridItemData>[
      _OverviewGridItemData(
        title: 'Room Type',
        value: roomType,
        thumbnailAsset: roomOption?.image,
      ),
      _OverviewGridItemData(
        title: 'Style',
        value: style,
        thumbnailAsset: styleOption?.image,
      ),
      if (budgetLabel.isNotEmpty)
        _OverviewGridItemData(
          title: 'Budget',
          value: budgetLabel,
          thumbnailAsset: budgetOption?.image,
        ),
      if (scaleOption != null)
        _OverviewGridItemData(
          title: 'Scope',
          value: scaleOption.label,
          thumbnailAsset: scaleOption.image,
        ),
    ];
    final crossAxisCount = metrics.compact ? 1 : 2;
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += crossAxisCount) {
      if (rows.isNotEmpty) rows.add(SizedBox(height: metrics.inlineSpacing));
      final rowItems = items.skip(i).take(crossAxisCount).toList();
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var j = 0; j < rowItems.length; j++) ...[
                if (j > 0) SizedBox(width: metrics.inlineSpacing),
                Expanded(
                  child: _OverviewGridTile(item: rowItems[j], metrics: metrics),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionTitle(
          'Overview',
          trailing: reactionCounts.hasReactions
              ? DesignReactionCountRow(counts: reactionCounts)
              : null,
        ),
        SizedBox(height: metrics.contentSpacing),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
      ],
    );
  }
}

class _OverviewGridItemData {
  final String title;
  final String value;
  final String? thumbnailAsset;

  const _OverviewGridItemData({
    required this.title,
    required this.value,
    this.thumbnailAsset,
  });
}

/// Renders each Overview stat as a photo-backed card — the taxonomy image
/// fills the whole tile with a bottom-weighted scrim behind the label/value,
/// matching the "your picks" cards on the design tracking screen instead of
/// a small left-aligned thumbnail.
class _OverviewGridTile extends StatelessWidget {
  final _OverviewGridItemData item;
  final _DesignResultLayoutMetrics metrics;

  const _OverviewGridTile({required this.item, required this.metrics});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final radius = metrics.surfaceRadius + 6;
    final hasImage = item.thumbnailAsset != null;
    final labelColor = hasImage ? const Color(0xCFFFFFFF) : theme.textSecondary;
    final valueColor = hasImage ? AppColors.white : theme.textPrimary;
    final textShadows = hasImage
        ? const [
            Shadow(
              color: Color(0xE6000000),
              blurRadius: 1,
              offset: Offset(0, 0.5),
            ),
            Shadow(color: Color(0xB3000000), blurRadius: 8),
          ]
        : null;

    return Container(
      height: metrics.compact ? 66 : 72,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: theme.shadow.withValues(alpha: theme.isDark ? 0.3 : 0.1),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: theme.isDark
              ? const Color(0x33FFFFFF)
              : const Color(0x99FFFFFF),
          width: 0.9,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [theme.surfaceAlt, theme.card],
                ),
              ),
            ),
            if (hasImage)
              Image.asset(
                item.thumbnailAsset!,
                fit: BoxFit.cover,
                errorBuilder: (context, _, _) => const SizedBox.shrink(),
              ),
            if (hasImage)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x33000000),
                      Color(0x85000000),
                      Color(0xD9000000),
                    ],
                    stops: [0, 0.25, 1],
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: metrics.inlineSpacing + 4,
                vertical: metrics.inlineSpacing,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      color: labelColor,
                      fontWeight: FontWeight.w600,
                      shadows: textShadows,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.body.copyWith(
                      color: valueColor,
                      fontWeight: FontWeight.w700,
                      shadows: textShadows,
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

class _FurnitureSection extends StatelessWidget {
  final List<FurnitureItem> furniture;
  final String roomType;
  final String style;
  final String? generatedImageUrl;
  final String? totalBudget;
  final _DesignResultLayoutMetrics metrics;
  final bool isLoading;

  const _FurnitureSection({
    required this.furniture,
    required this.roomType,
    required this.style,
    required this.generatedImageUrl,
    required this.totalBudget,
    required this.metrics,
    required this.isLoading,
  });

  @override
  Widget build(BuildContext context) {
    final hideCommerceDetails = kReleaseMode && isReviewSensitiveIos;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionTitle(
          hideCommerceDetails
              ? 'Furniture References'
              : 'Recommended Furniture',
          trailing: furniture.isEmpty
              ? null
              : Text(
                  '${furniture.length} items',
                  style: AppTextStyles.caption.copyWith(
                    color: context.appTheme.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
        SizedBox(height: metrics.contentSpacing),
        if (furniture.isEmpty)
          _GlassSurface(
            borderRadius: metrics.surfaceRadius,
            padding: EdgeInsets.all(metrics.stateCardPadding),
            child: SizedBox(
              width: double.infinity,
              child: isLoading
                  ? CustomLoader(
                      size: 24,
                      strokeWidth: 3,
                      color: context.appTheme.primary,
                      message: 'Loading product details...',
                    )
                  : Text(
                      hideCommerceDetails
                          ? 'This concept does not include furniture references yet.'
                          : 'This concept does not include product details yet.',
                      style: AppTextStyles.body.copyWith(
                        color: context.appTheme.textSecondary,
                      ),
                    ),
            ),
          )
        else
          ListView.separated(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            clipBehavior: Clip.none,
            itemCount: furniture.length,
            separatorBuilder: (_, index) =>
                SizedBox(height: metrics.furnitureItemSpacing),
            itemBuilder: (context, index) {
              final item = furniture[index];
              return _FurnitureProductCard(
                item: item,
                metrics: metrics,
                hideCommerceDetails: hideCommerceDetails,
                onTap: () {
                  Navigator.of(context).push(
                    FadeRoute(
                      builder: (_) => FurnitureDetailScreen(
                        item: item,
                        roomType: roomType,
                        style: style,
                        generatedImageUrl: generatedImageUrl,
                        totalBudget: totalBudget,
                      ),
                    ),
                  );
                },
              );
            },
          ),
      ],
    );
  }
}

class _FurnitureProductCard extends StatelessWidget {
  final FurnitureItem item;
  final _DesignResultLayoutMetrics metrics;
  final bool hideCommerceDetails;
  final VoidCallback onTap;

  const _FurnitureProductCard({
    required this.item,
    required this.metrics,
    required this.hideCommerceDetails,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    // A firm, fixed row height — deliberately not IntrinsicHeight, which let
    // each product photo's own aspect ratio inflate the card unpredictably
    // (portrait/product-shot images made some cards much taller than others).
    final cardHeight = metrics.compact ? 76.0 : 84.0;
    final thumbSize = cardHeight;
    final radius = metrics.surfaceRadius + 6;
    final subtitle = [
      if (item.brand.trim().isNotEmpty) item.brand.trim(),
      if (item.category.trim().isNotEmpty &&
          item.category.trim() != 'Furniture')
        item.category.trim(),
    ].join(' • ');

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: _GlassSurface(
        borderRadius: radius,
        padding: EdgeInsets.zero,
        // The thumbnail deliberately bypasses _GlassSurface's padding —
        // it stretches to the full card height and sits flush against the
        // top/bottom/left edges (the outer card's own border/clip supplies
        // the rounding there), instead of being a padded, separately
        // bordered square thumbnail floating inside the card.
        child: SizedBox(
          height: cardHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: thumbSize,
                child: item.imageUrl != null && item.imageUrl!.trim().isNotEmpty
                    ? Image(
                        image: DesignService.getSizedImageProvider(
                          item.imageUrl!,
                          cacheWidth: (thumbSize * 2).round(),
                          cacheHeight: (thumbSize * 2).round(),
                        ),
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.medium,
                        errorBuilder: (context, _, _) =>
                            _furnitureFallback(theme),
                      )
                    : _furnitureFallback(theme),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    metrics.inlineSpacing + 8,
                    metrics.inlineSpacing - 4,
                    metrics.inlineSpacing + 2,
                    metrics.inlineSpacing - 4,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.max,
                    children: [
                      Text(
                        item.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.body.copyWith(
                          color: theme.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.caption.copyWith(
                            color: theme.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          if (!hideCommerceDetails)
                            Text(
                              item.price.trim().isEmpty
                                  ? 'N/A'
                                  : item.price.trim(),
                              style: AppTextStyles.label.copyWith(
                                color: theme.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          const Spacer(),
                          HugeIcon(
                            icon: HugeIcons.strokeRoundedArrowRight01,
                            size: 16,
                            color: theme.textMuted,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _furnitureFallback(AppThemeData theme) {
    return Center(
      child: HugeIcon(icon: item.icon, size: 20, color: theme.textMuted),
    );
  }
}

class _DesignResultFooter extends StatelessWidget {
  final bool isPending;
  final bool hasReady3D;
  final String actionLabel;
  final VoidCallback onAction;
  final bool isCancelling;
  final VoidCallback? onCancel;
  final String budgetLabel;

  const _DesignResultFooter({
    required this.isPending,
    required this.hasReady3D,
    required this.actionLabel,
    required this.onAction,
    required this.isCancelling,
    required this.onCancel,
    required this.budgetLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final metrics = _DesignResultLayoutMetrics.fromSize(
      MediaQuery.sizeOf(context),
    );
    final footerKey = ValueKey(
      isPending
          ? 'three-d-loading'
          : hasReady3D
          ? 'three-d-ready'
          : 'three-d-unavailable',
    );

    return AnimatedAppearance(
      delay: const Duration(milliseconds: 80),
      child: Container(
        clipBehavior: Clip.none,
        padding: EdgeInsets.fromLTRB(
          metrics.footerPaddingHorizontal,
          metrics.footerPaddingVertical,
          metrics.footerPaddingHorizontal,
          metrics.footerBottomPadding,
        ),
        decoration: BoxDecoration(color: theme.background),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: metrics.contentMaxWidth),
            child: AnimatedSwitcher(
              duration: AppMotion.medium,
              switchInCurve: AppMotion.emphasize,
              switchOutCurve: AppMotion.exit,
              transitionBuilder: (child, animation) =>
                  _buildFadeSlideTransition(child, animation),
              child: KeyedSubtree(
                key: footerKey,
                child: isPending
                    ? _GeneratingFooterAction(
                        metrics: metrics,
                        onTap: onAction,
                        isCancelling: isCancelling,
                        onCancel: onCancel,
                      )
                    : _ReadyFooterAction(
                        metrics: metrics,
                        actionLabel: actionLabel,
                        onAction: onAction,
                        budgetLabel: budgetLabel,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReadyFooterAction extends StatelessWidget {
  final _DesignResultLayoutMetrics metrics;
  final String actionLabel;
  final VoidCallback onAction;
  final String budgetLabel;

  const _ReadyFooterAction({
    required this.metrics,
    required this.actionLabel,
    required this.onAction,
    required this.budgetLabel,
  });

  @override
  Widget build(BuildContext context) {
    final showBudget =
        budgetLabel.trim().isNotEmpty && budgetLabel.trim() != 'N/A';
    return Row(
      children: [
        if (showBudget) ...[
          _FooterBudgetIndicator(budgetLabel: budgetLabel),
          SizedBox(width: metrics.inlineSpacing + 4),
        ],
        Expanded(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              LiquidGlassCtaButton(
                text: actionLabel,
                icon: HugeIcons.strokeRoundedCube,
                onTap: onAction,
                height: metrics.footerButtonHeight,
                borderRadius: metrics.footerRadius,
                solidFill: true,
                glassRimWidth: 3,
                liveGlass: false,
              ),
              const Positioned(top: -8, right: 14, child: _BetaBadge()),
            ],
          ),
        ),
      ],
    );
  }
}

/// Flags the 3D viewer as a beta feature — floats over the CTA button's
/// top-right corner rather than crowding its text.
class _BetaBadge extends StatelessWidget {
  const _BetaBadge();

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: theme.background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.border, width: 1),
        boxShadow: [
          BoxShadow(
            color: theme.shadow.withValues(alpha: theme.isDark ? 0.3 : 0.12),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        'BETA',
        style: AppTextStyles.caption.copyWith(
          color: theme.textPrimary,
          fontSize: 9,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

class _FooterBudgetIndicator extends StatelessWidget {
  final String budgetLabel;

  const _FooterBudgetIndicator({required this.budgetLabel});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Budget',
          style: AppTextStyles.caption.copyWith(
            color: theme.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          budgetLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.label.copyWith(
            color: theme.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _GeneratingFooterAction extends StatelessWidget {
  final _DesignResultLayoutMetrics metrics;
  final VoidCallback onTap;
  final bool isCancelling;
  final VoidCallback? onCancel;

  const _GeneratingFooterAction({
    required this.metrics,
    required this.onTap,
    required this.isCancelling,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: metrics.footerButtonHeight,
          child: LiquidGlassCtaButton(
            text: 'Generating 3D view',
            onTap: onTap,
            height: metrics.footerButtonHeight,
            borderRadius: metrics.footerRadius,
            solidFill: true,
            glassRimWidth: 3,
            icon: null,
            isLoading: false,
            childOverride: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CustomLoader(
                  size: metrics.footerLoaderSize,
                  color: AppColors.white,
                  strokeWidth: 2.2,
                ),
                SizedBox(width: metrics.inlineSpacing + 4),
                Text(
                  'Generating 3D view',
                  style: AppTextStyles.button.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (onCancel != null) ...[
          SizedBox(height: metrics.inlineSpacing),
          GestureDetector(
            onTap: isCancelling ? null : onCancel,
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: double.infinity,
              height: metrics.footerButtonHeight - 4,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: theme.destructiveMuted,
                borderRadius: BorderRadius.circular(metrics.footerRadius),
                border: Border.all(
                  color: theme.destructive.withValues(
                    alpha: theme.isDark ? 0.7 : 0.32,
                  ),
                  width: 1,
                ),
              ),
              child: Text(
                isCancelling ? 'Cancelling 3D...' : 'Cancel 3D generation',
                style: AppTextStyles.button.copyWith(
                  color: theme.destructive,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _DesignResultLayoutMetrics {
  final double horizontalPadding;
  final double topPadding;
  final double bottomPadding;
  final double contentMaxWidth;
  final double sectionSpacing;
  final double contentSpacing;
  final double inlineSpacing;
  final double pillSpacing;
  final double pillHorizontalPadding;
  final double pillVerticalPadding;
  final double pillIconSize;
  final double previewRadius;
  final double surfaceRadius;
  final double furnitureItemSpacing;
  final double footerPaddingHorizontal;
  final double footerPaddingVertical;
  final double footerBottomPadding;
  final double footerButtonHeight;
  final double footerButtonHorizontalPadding;
  final double footerLoaderSize;
  final double footerRadius;
  final double stateHorizontalPadding;
  final double stateCardMaxWidth;
  final double stateCardPadding;
  final double stateIconSize;
  final double overlayInset;
  final bool compact;

  const _DesignResultLayoutMetrics({
    required this.horizontalPadding,
    required this.topPadding,
    required this.bottomPadding,
    required this.contentMaxWidth,
    required this.sectionSpacing,
    required this.contentSpacing,
    required this.inlineSpacing,
    required this.pillSpacing,
    required this.pillHorizontalPadding,
    required this.pillVerticalPadding,
    required this.pillIconSize,
    required this.previewRadius,
    required this.surfaceRadius,
    required this.furnitureItemSpacing,
    required this.footerPaddingHorizontal,
    required this.footerPaddingVertical,
    required this.footerBottomPadding,
    required this.footerButtonHeight,
    required this.footerButtonHorizontalPadding,
    required this.footerLoaderSize,
    required this.footerRadius,
    required this.stateHorizontalPadding,
    required this.stateCardMaxWidth,
    required this.stateCardPadding,
    required this.stateIconSize,
    required this.overlayInset,
    required this.compact,
  });

  factory _DesignResultLayoutMetrics.fromSize(Size size) {
    final width = size.width <= 0 ? 390.0 : size.width;
    final height = size.height <= 0 ? 844.0 : size.height;
    return _DesignResultLayoutMetrics(
      horizontalPadding: (width * 0.055).clamp(16.0, 28.0).toDouble(),
      topPadding: (height * 0.006).clamp(4.0, 8.0).toDouble(),
      bottomPadding: (height * 0.035).clamp(24.0, 40.0).toDouble(),
      contentMaxWidth: width >= 1080
          ? 860.0
          : width >= 720
          ? 720.0
          : width,
      sectionSpacing: (height * 0.028).clamp(20.0, 28.0).toDouble(),
      contentSpacing: (height * 0.010).clamp(8.0, 12.0).toDouble(),
      inlineSpacing: (width * 0.018).clamp(6.0, 10.0).toDouble(),
      pillSpacing: (width * 0.024).clamp(8.0, 12.0).toDouble(),
      pillHorizontalPadding: (width * 0.032).clamp(12.0, 16.0).toDouble(),
      pillVerticalPadding: (height * 0.009).clamp(6.0, 10.0).toDouble(),
      pillIconSize: (width * 0.036).clamp(14.0, 16.0).toDouble(),
      previewRadius: (width * 0.035).clamp(14.0, 20.0).toDouble(),
      surfaceRadius: (width * 0.032).clamp(12.0, 16.0).toDouble(),
      furnitureItemSpacing: (height * 0.016).clamp(10.0, 14.0).toDouble(),
      footerPaddingHorizontal: (width * 0.05).clamp(16.0, 24.0).toDouble(),
      footerPaddingVertical: (height * 0.014).clamp(12.0, 16.0).toDouble(),
      footerBottomPadding: (height * 0.008).clamp(6.0, 10.0).toDouble(),
      footerButtonHeight: (height * 0.066).clamp(52.0, 58.0).toDouble(),
      footerButtonHorizontalPadding: (width * 0.06)
          .clamp(18.0, 28.0)
          .toDouble(),
      footerLoaderSize: (width * 0.048).clamp(18.0, 22.0).toDouble(),
      footerRadius: (width * 0.065).clamp(24.0, 30.0).toDouble(),
      stateHorizontalPadding: (width * 0.06).clamp(24.0, 32.0).toDouble(),
      stateCardMaxWidth: width >= 900
          ? 520.0
          : width >= 640
          ? 460.0
          : width,
      stateCardPadding: (width * 0.05).clamp(16.0, 24.0).toDouble(),
      stateIconSize: (width * 0.09).clamp(34.0, 44.0).toDouble(),
      overlayInset: (width * 0.04).clamp(16.0, 24.0).toDouble(),
      compact: width < 360,
    );
  }
}
