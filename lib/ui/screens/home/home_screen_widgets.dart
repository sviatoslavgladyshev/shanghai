part of 'home_screen.dart';

const Map<String, Object?> _homePreviewTrackingParameters = {
  'Room': 'Living Room',
  'Budget': '\$1k - \$5k',
  'Style': 'Scandinavian',
  'Change level': 'Refresh',
};

const String _homePreviewTrackingImageAssetPath =
    'sample_data/test_image2.jpeg';

extension _HomeScreenWidgets on _HomeScreenState {
  Widget _buildScanLiveActivity({
    double horizontalPadding = 16,
    double bottomSpacing = 0,
  }) {
    final previewState = widget.previewScanActivityState;
    if (previewState != null) {
      if (!previewState.hasWidget) return const SizedBox.shrink();
      return Column(
        children: [
          _HomeActivityCard(
            state: previewState,
            onTap: () => unawaited(_openScanActivity(context, previewState)),
            horizontalPadding: horizontalPadding,
          ),
          if (bottomSpacing > 0) SizedBox(height: bottomSpacing),
        ],
      );
    }

    return ValueListenableBuilder<ScanActivityState>(
      valueListenable: ScanActivityService.notifier,
      builder: (context, scanState, _) {
        return ValueListenableBuilder<
          Map<String, ThreeDGenerationRecoveryState>
        >(
          valueListenable: ThreeDGenerationRecoveryService.notifier,
          builder: (context, _, child) {
            final cards = <Widget>[];
            final threeDStates =
                ThreeDGenerationRecoveryService.visiblePendingStates;

            if (scanState.hasWidget) {
              cards.add(
                _HomeActivityCard(
                  state: scanState,
                  onTap: () => unawaited(_openScanActivity(context, scanState)),
                  horizontalPadding: horizontalPadding,
                ),
              );
            }

            for (final threeDState in threeDStates) {
              if (cards.isNotEmpty) {
                cards.add(const SizedBox(height: 12));
              }
              cards.add(
                _HomeThreeDActivityCard(
                  state: threeDState,
                  horizontalPadding: horizontalPadding,
                  isCancelling: _isCancellingThreeD,
                  cancelError: _threeDCancelError,
                  onTap: () => _openThreeDActivityFromHome(threeDState),
                  onCancel: () => cancelThreeDFromHome(threeDState),
                ),
              );
            }

            if (cards.isEmpty) return const SizedBox.shrink();
            if (bottomSpacing > 0) {
              cards.add(SizedBox(height: bottomSpacing));
            }
            return Column(children: cards);
          },
        );
      },
    );
  }

  Future<void> _openThreeDActivityFromHome(
    ThreeDGenerationRecoveryState state,
  ) async {
    final designId = state.designId.trim();
    if (designId.isEmpty) {
      Navigator.of(context).push(SlideRoute(page: const ScanActivityScreen()));
      return;
    }
    await _openDesignById(context, designId);
  }

  Future<void> _openScanActivity(
    BuildContext context,
    ScanActivityState state,
  ) async {
    if (widget.previewScanActivityState != null) {
      await _openPreviewTrackingScreen(context, state);
      return;
    }

    if (_isGuest) {
      unawaited(
        _promptForSignIn(
          title: 'Create an account to view activity',
          message:
              'Create an account to track your design activity and keep it available across devices.',
        ),
      );
      return;
    }

    final designId = state.designId?.trim();
    final recoveryState = (designId == null || designId.isEmpty)
        ? null
        : ScanRecoveryService.stateForDesign(designId);

    if (recoveryState != null &&
        (recoveryState.isPending || recoveryState.isFailed)) {
      final navigator = Navigator.of(context);
      navigator.push(
        TrackingRoute(
          builder: (_) => DesignTrackingScreen.live(
            state: recoveryState,
            onClose: () => navigator.maybePop(),
          ),
        ),
      );
      return;
    }

    if (designId != null && designId.isNotEmpty) {
      unawaited(_openDesignById(context, designId));
      return;
    }

    Navigator.of(context).push(SlideRoute(page: const ScanActivityScreen()));
  }

  Future<void> _openPreviewTrackingScreen(
    BuildContext context,
    ScanActivityState state,
  ) async {
    final isFailed = state.stage == ScanActivityStage.failed;
    final imageProvider = const AssetImage(_homePreviewTrackingImageAssetPath);
    await precacheImage(imageProvider, context);
    if (!context.mounted) return;

    Navigator.of(context).push(
      TrackingRoute(
        builder: (_) => DesignTrackingScreen(
          loadingMessage: state.message.isEmpty
              ? 'Generating your design...'
              : state.message,
          generationStageIndex: _trackingStageIndexFor(state.stage),
          submitError: isFailed ? state.message : null,
          originalImageProvider: imageProvider,
          selectedParameters: _homePreviewTrackingParameters,
          onClose: () => Navigator.of(context).maybePop(),
          showContinueInBackground: !isFailed,
          onContinueInBackground: () => Navigator.of(context).maybePop(),
        ),
      ),
    );
  }

  int _trackingStageIndexFor(ScanActivityStage stage) {
    switch (stage) {
      case ScanActivityStage.idle:
        return 0;
      case ScanActivityStage.generating2D:
        return 1;
      case ScanActivityStage.generating3D:
        return 2;
      case ScanActivityStage.done:
        return 3;
      case ScanActivityStage.failed:
        return 2;
    }
  }

  Widget _buildRecentDesigns({double horizontalPadding = 16}) {
    final stateHeight = (MediaQuery.sizeOf(context).height * 0.24)
        .clamp(184.0, 220.0)
        .toDouble();
    final displayDesigns = _displayDesigns;

    late final Widget child;
    if (_isLoadingDesigns && !_hasLoadedDesignsOnce) {
      child = _RecentDesignsLoadingState(
        key: const ValueKey('recent_designs_loading'),
        horizontalPadding: horizontalPadding,
      );
    } else if (displayDesigns.isEmpty) {
      child = SizedBox(
        key: const ValueKey('recent_designs_empty'),
        height: stateHeight,
        child: AppEmptyState(
          title: _isGuest
              ? 'Guest mode is active'
              : 'A new room idea is one photo away',
          subtitle: _isGuest
              ? 'Create an account when you want to save and revisit your room designs.'
              : 'Take a photo to create your first design.',
        ),
      );
    } else {
      child = _HomeRecentDesignsList(
        key: const ValueKey('recent_designs_list'),
        designs: displayDesigns.take(4).toList(growable: false),
        horizontalPadding: horizontalPadding,
        onTapDesign: (design) => unawaited(_openDesignById(context, design.id)),
        onLongPressStartAt: _showDesignActions,
        designTitleBuilder: _designDisplayTitle,
        accentColorBuilder: _getAccentColor,
      );
    }

    return Padding(padding: const EdgeInsets.only(top: 12), child: child);
  }

  Widget _buildScanCta(BuildContext context, {double horizontalPadding = 16}) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: _HomeScanCtaCard(
        disabled: _isUsageExceeded,
        onTap: () => _openScanFlow(context),
      ),
    );
  }

  Color _getAccentColor(int index) {
    const colors = [
      Color(0xFF667EEA),
      Color(0xFF34D399),
      Color(0xFF764BA2),
      Color(0xFFF59E0B),
      Color(0xFFEC4899),
    ];
    return colors[index % colors.length];
  }
}

class _HomeGuestModeCard extends StatelessWidget {
  final VoidCallback onTap;

  const _HomeGuestModeCard({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SectionCard(
        borderRadius: 24,
        padding: const EdgeInsets.all(16),
        liquidGlass: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Guest mode',
              style: AppTextStyles.body.copyWith(
                color: theme.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    'Browse 2 preview designs. Create an account to save your own and keep them across devices.',
                    style: AppTextStyles.caption.copyWith(
                      color: theme.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '2 previews',
                  style: AppTextStyles.caption.copyWith(
                    color: theme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentDesignsLoadingState extends StatelessWidget {
  final double horizontalPadding;

  const _RecentDesignsLoadingState({
    super.key,
    required this.horizontalPadding,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final width = MediaQuery.sizeOf(context).width;
    final cardWidth = (width - (horizontalPadding * 2))
        .clamp(280.0, 520.0)
        .toDouble();
    final imageHeight = (cardWidth * 9 / 16).clamp(152.0, 220.0).toDouble();

    Widget block({
      required double width,
      required double height,
      double radius = AppDimens.radiusS,
    }) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: theme.muted,
          borderRadius: BorderRadius.circular(radius),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: Column(
        children: List.generate(2, (index) {
          return Padding(
            padding: EdgeInsets.only(top: index == 0 ? 0 : 14),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: AppDecorations.card(theme: theme),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: imageHeight,
                    decoration: BoxDecoration(
                      color: theme.surfaceAlt,
                      borderRadius: BorderRadius.circular(AppDimens.radiusS),
                    ),
                  ),
                  const SizedBox(height: 10),
                  block(width: cardWidth * 0.62, height: 12),
                  const SizedBox(height: 8),
                  block(width: cardWidth * 0.42, height: 10),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _HomeActivityCard extends StatelessWidget {
  final ScanActivityState state;
  final VoidCallback onTap;
  final double horizontalPadding;

  const _HomeActivityCard({
    required this.state,
    required this.onTap,
    required this.horizontalPadding,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final isFailed = state.stage == ScanActivityStage.failed;
    final isDone = state.stage == ScanActivityStage.done;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SectionCard(
          borderRadius: 24,
          padding: const EdgeInsets.all(16),
          liquidGlass: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      state.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: theme.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              GlassLinearProgressBar(
                value: (isFailed || isDone || state.progressReliable)
                    ? state.progress.clamp(0.0, 1.0)
                    : null,
                compact: true,
              ),
              if (state.message.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  state.message,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: theme.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeThreeDActivityCard extends StatelessWidget {
  final ThreeDGenerationRecoveryState state;
  final double horizontalPadding;
  final bool isCancelling;
  final String? cancelError;
  final VoidCallback onTap;
  final VoidCallback onCancel;

  const _HomeThreeDActivityCard({
    required this.state,
    required this.horizontalPadding,
    required this.isCancelling,
    required this.cancelError,
    required this.onTap,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: SectionCard(
        borderRadius: 24,
        padding: const EdgeInsets.all(14),
        liquidGlass: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '3D Generation',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: theme.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              state.message.isEmpty
                  ? '3D generation is still running in the background...'
                  : state.message,
              style: TextStyle(
                color: theme.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 14),
            // No granular backend progress is tracked for background 3D
            // generation, so the bar sweeps indeterminately instead of
            // claiming a fake percentage.
            const GlassLinearProgressBar(value: null, compact: true),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: onTap,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: theme.surfaceAlt,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: theme.border, width: 1),
                      ),
                      child: Text(
                        'Open design',
                        style: TextStyle(
                          color: theme.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: isCancelling ? null : onCancel,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: theme.destructiveMuted,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: theme.destructive.withValues(
                            alpha: theme.isDark ? 0.7 : 0.3,
                          ),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        isCancelling ? 'Cancelling...' : 'Cancel 3D',
                        style: TextStyle(
                          color: theme.destructive,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (cancelError != null) ...[
              const SizedBox(height: 8),
              Text(
                cancelError!,
                style: TextStyle(
                  color: theme.destructive,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HomeRecentDesignsList extends StatelessWidget {
  final List<Design> designs;
  final double horizontalPadding;
  final ValueChanged<Design> onTapDesign;
  final Future<void> Function(Design, Offset) onLongPressStartAt;
  final String Function(Design) designTitleBuilder;
  final Color Function(int) accentColorBuilder;

  const _HomeRecentDesignsList({
    super.key,
    required this.designs,
    required this.horizontalPadding,
    required this.onTapDesign,
    required this.onLongPressStartAt,
    required this.designTitleBuilder,
    required this.accentColorBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: Column(
        children: List.generate(designs.length, (index) {
          final design = designs[index];
          return Padding(
            padding: EdgeInsets.only(top: index == 0 ? 0 : 14),
            child: RecentDesignCard(
              key: ValueKey(design.id),
              title: designTitleBuilder(design),
              style: design.style,
              roomType: design.roomType,
              budget: design.budget,
              date: DateFormatUtils.relative(design.createdAt),
              scaleOfChange: design.scaleOfChange,
              accentColor: accentColorBuilder(index),
              thumbnailUrl: design.thumbnailUrl,
              reactionCounts: design.combinedReactionCounts,
              isWide: true,
              onTap: () => onTapDesign(design),
              onLongPressStartAt: (position) =>
                  onLongPressStartAt(design, position),
            ),
          );
        }),
      ),
    );
  }
}

class _HomeScanCtaCard extends StatelessWidget {
  final bool disabled;
  final VoidCallback onTap;

  const _HomeScanCtaCard({required this.disabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 360;
        final cardPadding = isCompact ? 16.0 : 20.0;
        final titleSize = (constraints.maxWidth * 0.068)
            .clamp(19.0, 23.0)
            .toDouble();
        final subtitleSize = (constraints.maxWidth * 0.037)
            .clamp(12.5, 14.0)
            .toDouble();
        final eyebrowColor = disabled ? theme.textMuted : theme.primary;
        final titleColor = disabled ? theme.textMuted : theme.textPrimary;
        final subtitleColor = disabled ? theme.textMuted : theme.textSecondary;
        final cardColor =
            Color.lerp(
              theme.isDark ? const Color(0xFF171717) : const Color(0xFFFFFFFF),
              theme.primary,
              theme.isDark ? 0.08 : 0.025,
            ) ??
            (theme.isDark ? theme.card : const Color(0xFFFFFFFF));

        final card = Container(
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: theme.shadow.withValues(
                  alpha: theme.isDark ? 0.3 : 0.09,
                ),
                blurRadius: 24,
                offset: const Offset(0, 9),
              ),
            ],
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: theme.isDark
                  ? const Color(0x42FFFFFF)
                  : const Color(0xD6FFFFFF),
              width: 1.0,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: ColoredBox(
              color: cardColor,
              child: Padding(
                padding: EdgeInsets.all(cardPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Create a new design',
                      style: theme.text.overline.copyWith(
                        color: eyebrowColor,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'See your room differently',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: titleColor,
                        fontSize: titleSize,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Take a photo and turn your space into a new '
                      'interior concept.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: subtitleColor,
                        fontSize: subtitleSize,
                        fontWeight: FontWeight.w500,
                        height: 1.3,
                      ),
                    ),
                    SizedBox(height: isCompact ? 14 : 18),
                    Row(
                      children: [
                        Expanded(child: _ScanCtaButton(disabled: disabled)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        return Semantics(
          button: true,
          label: 'Take a photo to create a new room design.',
          child: GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: card,
          ),
        );
      },
    );
  }
}

/// The card's single primary action — the camera icon lives inside the
/// button itself rather than floating beside it as its own circle, so there
/// is exactly one obvious thing to tap.
class _ScanCtaButton extends StatelessWidget {
  final bool disabled;

  const _ScanCtaButton({required this.disabled});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    // Always full-strength text/icon color — even when disabled. Only the
    // pill's own fill dims to signal disabled state; the label must stay
    // legible ("Take a photo" greyed out to near-illegibility read as a
    // bug, not a disabled affordance).
    final foreground = theme.textPrimary;
    final fillColor = disabled
        ? (theme.isDark ? const Color(0x2EFFFFFF) : const Color(0xCCFFFFFF))
        : (theme.isDark ? const Color(0x40FFFFFF) : const Color(0xF7FFFFFF));

    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: theme.shadow.withValues(alpha: theme.isDark ? 0.22 : 0.1),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: theme.isDark ? const Color(0x4DFFFFFF) : theme.glassBorder,
          width: 1.0,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: ColoredBox(
          color: fillColor,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 18, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                HugeIcon(
                  icon: HugeIcons.strokeRoundedCamera01,
                  size: 18,
                  color: foreground,
                ),
                const SizedBox(width: 8),
                Text(
                  'Take a photo',
                  style: TextStyle(
                    color: foreground,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.1,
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
