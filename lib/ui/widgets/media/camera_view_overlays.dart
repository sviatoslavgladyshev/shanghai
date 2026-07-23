part of 'camera_view.dart';

class _CameraOverlayMetrics {
  final bool compact;
  final double topGradientHeight;
  final double bottomGradientHeight;
  final double panelInset;
  final double panelRadius;
  final EdgeInsets panelPadding;
  final double panelTextSize;
  final double captureSize;
  final double captureInnerPadding;
  final double lensSelectorWidth;
  final double lensSelectorHeight;
  final double badgeFontSize;
  final EdgeInsets badgePadding;
  final double panelMaxWidth;
  final double rotatePillFontSize;
  final double rotatePillMaxWidth;

  const _CameraOverlayMetrics({
    required this.compact,
    required this.topGradientHeight,
    required this.bottomGradientHeight,
    required this.panelInset,
    required this.panelRadius,
    required this.panelPadding,
    required this.panelTextSize,
    required this.captureSize,
    required this.captureInnerPadding,
    required this.lensSelectorWidth,
    required this.lensSelectorHeight,
    required this.badgeFontSize,
    required this.badgePadding,
    required this.panelMaxWidth,
    required this.rotatePillFontSize,
    required this.rotatePillMaxWidth,
  });

  factory _CameraOverlayMetrics.fromViewport(Size viewport) {
    final compact = viewport.width < 360 || viewport.height < 700;
    final captureSize = (viewport.width * 0.22).clamp(74.0, 84.0).toDouble();
    return _CameraOverlayMetrics(
      compact: compact,
      topGradientHeight: (viewport.height * 0.13).clamp(82.0, 112.0).toDouble(),
      bottomGradientHeight: (viewport.height * 0.34)
          .clamp(196.0, 280.0)
          .toDouble(),
      panelInset: compact ? 12.0 : 16.0,
      panelRadius: compact ? 22.0 : 26.0,
      panelPadding: EdgeInsets.fromLTRB(
        compact ? 12 : 14,
        compact ? 10 : 12,
        compact ? 12 : 14,
        compact ? 12 : 14,
      ),
      panelTextSize: compact ? 12.0 : 13.0,
      captureSize: captureSize,
      captureInnerPadding: (captureSize * 0.06).clamp(4.0, 5.0).toDouble(),
      lensSelectorWidth: (viewport.width * 0.25).clamp(84.0, 96.0).toDouble(),
      lensSelectorHeight: compact ? 34.0 : 36.0,
      badgeFontSize: compact ? 11.0 : 12.0,
      badgePadding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: compact ? 5 : 6,
      ),
      panelMaxWidth: viewport.width >= 960
          ? 460.0
          : (viewport.width - ((compact ? 12.0 : 16.0) * 2))
                .clamp(280.0, 460.0)
                .toDouble(),
      rotatePillFontSize: compact ? 12.0 : 13.0,
      rotatePillMaxWidth: viewport.width >= 720 ? 320.0 : viewport.width - 40,
    );
  }
}

class _CameraOverlayScaffold extends StatelessWidget {
  final Duration transitionDuration;
  final _CameraOverlayMetrics metrics;
  final bool hasPendingCapture;
  final Uint8List? pendingImageBytes;
  final TransformationController previewTransformController;
  final bool isCapturing;
  final bool isConfirming;
  final bool showRotateOverlay;
  final String statusText;
  final bool canShowLensSelector;
  final bool isHalfLensSelected;
  final VoidCallback onSelectHalfLens;
  final VoidCallback onSelectWideLens;
  final VoidCallback? onRetake;
  final Future<void> Function()? onUsePhoto;
  final VoidCallback? onCapture;

  const _CameraOverlayScaffold({
    required this.transitionDuration,
    required this.metrics,
    required this.hasPendingCapture,
    required this.pendingImageBytes,
    required this.previewTransformController,
    required this.isCapturing,
    required this.isConfirming,
    required this.showRotateOverlay,
    required this.statusText,
    required this.canShowLensSelector,
    required this.isHalfLensSelected,
    required this.onSelectHalfLens,
    required this.onSelectWideLens,
    required this.onRetake,
    required this.onUsePhoto,
    required this.onCapture,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: AnimatedSwitcher(
            duration: transitionDuration,
            switchInCurve: Curves.easeInOut,
            switchOutCurve: Curves.easeInOut,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: CurvedAnimation(
                parent: animation,
                curve: Curves.easeInOut,
              ),
              child: child,
            ),
            child: hasPendingCapture
                ? _CapturedPreview(
                    key: const ValueKey('captured_preview'),
                    imageBytes: pendingImageBytes!,
                    previewTransformController: previewTransformController,
                  )
                : const SizedBox(key: ValueKey('live_preview_overlay')),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: metrics.topGradientHeight,
          child: IgnorePointer(
            child: AnimatedContainer(
              duration: transitionDuration,
              curve: Curves.easeInOut,
              child: AnimatedOpacity(
                duration: transitionDuration,
                curve: Curves.easeInOut,
                opacity: hasPendingCapture ? 0 : 1,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x70000000), Color(0x00000000)],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: metrics.bottomGradientHeight,
          child: IgnorePointer(
            child: AnimatedContainer(
              duration: transitionDuration,
              curve: Curves.easeInOut,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0xC2000000)],
                  ),
                ),
              ),
            ),
          ),
        ),
        _RotateOverlay(metrics: metrics, visible: showRotateOverlay),
        AnimatedPositioned(
          duration: transitionDuration,
          curve: Curves.easeInOut,
          left: metrics.panelInset,
          right: metrics.panelInset,
          bottom:
              metrics.panelInset + MediaQuery.viewPaddingOf(context).bottom + 8,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: metrics.panelMaxWidth),
              child: _CameraActionPanel(
                metrics: metrics,
                transitionDuration: transitionDuration,
                hasPendingCapture: hasPendingCapture,
                isCapturing: isCapturing,
                isConfirming: isConfirming,
                statusText: statusText,
                canShowLensSelector: canShowLensSelector,
                isHalfLensSelected: isHalfLensSelected,
                onSelectHalfLens: onSelectHalfLens,
                onSelectWideLens: onSelectWideLens,
                onRetake: onRetake,
                onUsePhoto: onUsePhoto,
                onCapture: onCapture,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CapturedPreview extends StatelessWidget {
  final Uint8List imageBytes;
  final TransformationController previewTransformController;

  const _CapturedPreview({
    super.key,
    required this.imageBytes,
    required this.previewTransformController,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.black,
      child: Center(
        child: InteractiveViewer(
          transformationController: previewTransformController,
          minScale: 1,
          maxScale: 4,
          boundaryMargin: const EdgeInsets.all(AppDimens.gapL),
          child: SizedBox.expand(
            child: Image.memory(
              imageBytes,
              fit: BoxFit.contain,
              alignment: Alignment.center,
              gaplessPlayback: true,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),
      ),
    );
  }
}

class _RotateOverlay extends StatelessWidget {
  final _CameraOverlayMetrics metrics;
  final bool visible;

  const _RotateOverlay({required this.metrics, required this.visible});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeInOut,
        opacity: visible ? 1 : 0,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: ColoredBox(
            color: AppColors.black.withValues(alpha: 0.26),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: metrics.rotatePillMaxWidth,
                ),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.black.withValues(alpha: 0.52),
                    borderRadius: BorderRadius.circular(AppDimens.radiusFull),
                    border: Border.all(
                      color: AppColors.white.withValues(alpha: 0.2),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    'Rotate phone horizontally',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body.copyWith(
                      color: AppColors.white.withValues(alpha: 0.94),
                      fontSize: metrics.rotatePillFontSize,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.1,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CameraActionPanel extends StatelessWidget {
  final _CameraOverlayMetrics metrics;
  final Duration transitionDuration;
  final bool hasPendingCapture;
  final bool isCapturing;
  final bool isConfirming;
  final String statusText;
  final bool canShowLensSelector;
  final bool isHalfLensSelected;
  final VoidCallback onSelectHalfLens;
  final VoidCallback onSelectWideLens;
  final VoidCallback? onRetake;
  final Future<void> Function()? onUsePhoto;
  final VoidCallback? onCapture;

  const _CameraActionPanel({
    required this.metrics,
    required this.transitionDuration,
    required this.hasPendingCapture,
    required this.isCapturing,
    required this.isConfirming,
    required this.statusText,
    required this.canShowLensSelector,
    required this.isHalfLensSelected,
    required this.onSelectHalfLens,
    required this.onSelectWideLens,
    required this.onRetake,
    required this.onUsePhoto,
    required this.onCapture,
  });

  @override
  Widget build(BuildContext context) {
    final reviewButtonHeight = (metrics.captureSize * 0.62)
        .clamp(44.0, 52.0)
        .toDouble();

    return ClipRRect(
      borderRadius: BorderRadius.circular(metrics.panelRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: metrics.panelPadding,
          decoration: BoxDecoration(
            color: AppColors.black.withValues(alpha: 0.34),
            borderRadius: BorderRadius.circular(metrics.panelRadius),
            border: Border.all(
              color: AppColors.white.withValues(alpha: 0.2),
              width: 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: transitionDuration,
                switchInCurve: Curves.easeInOut,
                switchOutCurve: Curves.easeInOut,
                transitionBuilder: (child, animation) =>
                    AppTransitions.fade(child: child, animation: animation),
                child: Text(
                  statusText,
                  key: ValueKey(statusText),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.white.withValues(alpha: 0.94),
                    fontSize: metrics.panelTextSize,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              AnimatedSwitcher(
                duration: transitionDuration,
                switchInCurve: AppMotion.emphasize,
                switchOutCurve: AppMotion.exit,
                layoutBuilder: (currentChild, previousChildren) => Stack(
                  alignment: Alignment.center,
                  children: [...previousChildren, ?currentChild],
                ),
                transitionBuilder: (child, animation) {
                  final curved = CurvedAnimation(
                    parent: animation,
                    curve: AppMotion.emphasize,
                    reverseCurve: AppMotion.exit,
                  );
                  return FadeTransition(
                    opacity: curved,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.08),
                        end: Offset.zero,
                      ).animate(curved),
                      child: child,
                    ),
                  );
                },
                child: SizedBox(
                  key: ValueKey(
                    hasPendingCapture ? 'confirm_actions' : 'capture_actions',
                  ),
                  height: metrics.captureSize,
                  child: hasPendingCapture
                      ? Center(
                          child: SizedBox(
                            height: reviewButtonHeight,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: LiquidGlassCtaButton(
                                    text: 'Retake',
                                    icon: HugeIcons.strokeRoundedRefresh,
                                    onTap: onRetake,
                                    height: reviewButtonHeight,
                                    borderRadius: reviewButtonHeight / 2,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: LiquidGlassCtaButton(
                                    text: 'Use Photo',
                                    icon: HugeIcons.strokeRoundedTick02,
                                    isLoading: isConfirming,
                                    onTap: onUsePhoto == null
                                        ? null
                                        : () => unawaited(onUsePhoto!()),
                                    light: true,
                                    height: reviewButtonHeight,
                                    borderRadius: reviewButtonHeight / 2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            _CameraLensSelector(
                              width: metrics.lensSelectorWidth,
                              height: metrics.lensSelectorHeight,
                              isVisible: canShowLensSelector,
                              isHalfLensSelected: isHalfLensSelected,
                              onSelectHalfLens: onSelectHalfLens,
                              onSelectWideLens: onSelectWideLens,
                            ),
                            Expanded(
                              child: Center(
                                child: _CameraCaptureButton(
                                  size: metrics.captureSize,
                                  innerPadding: metrics.captureInnerPadding,
                                  isCapturing: isCapturing,
                                  onTap: onCapture,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: metrics.lensSelectorWidth,
                              height: metrics.lensSelectorHeight,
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
}

class _CameraLensSelector extends StatelessWidget {
  final double width;
  final double height;
  final bool isVisible;
  final bool isHalfLensSelected;
  final VoidCallback onSelectHalfLens;
  final VoidCallback onSelectWideLens;

  const _CameraLensSelector({
    required this.width,
    required this.height,
    required this.isVisible,
    required this.isHalfLensSelected,
    required this.onSelectHalfLens,
    required this.onSelectWideLens,
  });

  @override
  Widget build(BuildContext context) {
    if (!isVisible) {
      return SizedBox(width: width, height: height);
    }

    final chipFontSize = (height * 0.36).clamp(12.0, 13.0).toDouble();
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AppColors.black.withValues(alpha: 0.34),
        borderRadius: BorderRadius.circular(AppDimens.radiusFull),
        border: Border.all(
          color: AppColors.white.withValues(alpha: 0.24),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _CameraLensChip(
              label: '0.5',
              selected: isHalfLensSelected,
              fontSize: chipFontSize,
              onTap: onSelectHalfLens,
            ),
          ),
          Expanded(
            child: _CameraLensChip(
              label: '1',
              selected: !isHalfLensSelected,
              fontSize: chipFontSize,
              onTap: onSelectWideLens,
            ),
          ),
        ],
      ),
    );
  }
}

class _CameraLensChip extends StatelessWidget {
  final String label;
  final bool selected;
  final double fontSize;
  final VoidCallback onTap;

  const _CameraLensChip({
    required this.label,
    required this.selected,
    required this.fontSize,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: AppMotion.instant,
        curve: AppMotion.emphasize,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? AppColors.white.withValues(alpha: 0.96)
              : const Color(0x00000000),
          borderRadius: BorderRadius.circular(AppDimens.radiusFull),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: AppTextStyles.label.copyWith(
            color: selected
                ? AppColors.black.withValues(alpha: 0.9)
                : AppColors.white.withValues(alpha: 0.86),
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
            height: 1,
          ),
        ),
      ),
    );
  }
}

class _CameraCaptureButton extends StatelessWidget {
  final double size;
  final double innerPadding;
  final bool isCapturing;
  final VoidCallback? onTap;

  const _CameraCaptureButton({
    required this.size,
    required this.innerPadding,
    required this.isCapturing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(innerPadding),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: AppColors.white.withValues(alpha: 0.78),
            width: 2,
          ),
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.white,
          ),
          child: const SizedBox.shrink(),
        ),
      ),
    );
  }
}
