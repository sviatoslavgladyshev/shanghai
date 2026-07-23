part of 'scan_flow_screen.dart';

class _ScanFlowLayoutMetrics {
  final double horizontalPadding;
  final double topPadding;
  final double titleSize;
  final double subtitleSize;
  final double contentMaxWidth;
  final double sectionGap;

  const _ScanFlowLayoutMetrics({
    required this.horizontalPadding,
    required this.topPadding,
    required this.titleSize,
    required this.subtitleSize,
    required this.contentMaxWidth,
    required this.sectionGap,
  });

  factory _ScanFlowLayoutMetrics.fromSize(Size size) {
    final width = size.width;
    final height = size.height;
    return _ScanFlowLayoutMetrics(
      horizontalPadding: (width * 0.042).clamp(16.0, 24.0).toDouble(),
      topPadding: (height * 0.018).clamp(10.0, 16.0).toDouble(),
      titleSize: (width * 0.052).clamp(18.0, 22.0).toDouble(),
      subtitleSize: (width * 0.036).clamp(13.0, 15.0).toDouble(),
      contentMaxWidth: width >= 980
          ? 880.0
          : width >= 760
          ? 720.0
          : width,
      sectionGap: (height * 0.022).clamp(12.0, 20.0).toDouble(),
    );
  }
}

class _ScanFlowQuestionShell extends StatelessWidget {
  final _ScanFlowLayoutMetrics metrics;
  final int currentStep;
  final int totalSteps;
  final String title;
  final String subtitle;
  final Widget child;

  const _ScanFlowQuestionShell({
    required this.metrics,
    required this.currentStep,
    required this.totalSteps,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: metrics.contentMaxWidth),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: metrics.topPadding),
            StepIndicator(totalSteps: totalSteps, currentStep: currentStep),
            const SizedBox(height: 12),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: metrics.horizontalPadding,
              ),
              child: Text(
                title,
                style: AppTextStyles.title.copyWith(
                  color: theme.textPrimary,
                  fontSize: metrics.titleSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: metrics.horizontalPadding,
              ),
              child: Text(
                subtitle,
                style: AppTextStyles.body.copyWith(
                  color: theme.textSecondary,
                  fontSize: metrics.subtitleSize,
                ),
              ),
            ),
            SizedBox(height: metrics.sectionGap),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

class _ScanCameraStep extends StatelessWidget {
  final bool isSubmitting;
  final String loadingMessage;
  final int generationStageIndex;
  final String? submitError;
  final Uint8List? originalImageBytes;
  final Map<String, Object?>? selectedParameters;
  final VoidCallback onClose;
  final VoidCallback onContinueInBackground;
  final Future<void> Function() onRetryGeneration;
  final Future<void> Function() onCancelGeneration;
  final bool isCancellingGeneration;
  final bool showContinueInBackground;
  final VoidCallback onDismissError;
  final Future<void> Function(Uint8List bytes) onCapture;
  final Future<void> Function() onCaptureMock;

  const _ScanCameraStep({
    required this.isSubmitting,
    required this.loadingMessage,
    required this.generationStageIndex,
    required this.submitError,
    required this.originalImageBytes,
    required this.selectedParameters,
    required this.onClose,
    required this.onContinueInBackground,
    required this.onRetryGeneration,
    required this.onCancelGeneration,
    required this.isCancellingGeneration,
    required this.showContinueInBackground,
    required this.onDismissError,
    required this.onCapture,
    required this.onCaptureMock,
  });

  @override
  Widget build(BuildContext context) {
    if (isSubmitting) {
      return DesignTrackingScreen(
        loadingMessage: loadingMessage,
        generationStageIndex: generationStageIndex,
        submitError: submitError,
        originalImageBytes: originalImageBytes,
        selectedParameters: selectedParameters,
        onClose: onClose,
        onContinueInBackground: onContinueInBackground,
        onRetryGeneration: onRetryGeneration,
        onCancelGeneration: onCancelGeneration,
        isCancellingGeneration: isCancellingGeneration,
        showContinueInBackground: showContinueInBackground,
        embedded: true,
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        CameraView(onCapture: onCapture, onCaptureMock: onCaptureMock),
        if (submitError != null)
          Positioned(
            left: AppDimens.gapM,
            right: AppDimens.gapM,
            bottom: AppDimens.gapM + MediaQuery.viewPaddingOf(context).bottom,
            child: _CameraErrorPanel(
              message: _friendlyCameraErrorMessage(submitError!),
              onDismiss: onDismissError,
            ),
          ),
      ],
    );
  }

  static String _friendlyCameraErrorMessage(String raw) {
    final message = raw.trim();
    final lower = message.toLowerCase();
    final looksTechnical =
        lower.contains('exception') ||
        lower.contains('socket') ||
        lower.contains('clientexception') ||
        lower.contains('stack trace') ||
        lower.contains('http ') ||
        lower.contains('uri=') ||
        lower.contains('package:') ||
        message.contains('://');

    if (looksTechnical || message.isEmpty) {
      return 'We couldn\'t finish that scan. Please check your connection and try again.';
    }
    if (message.length > 120) {
      return 'We couldn\'t finish that scan. Please try again.';
    }
    return message;
  }
}

class _CameraErrorPanel extends StatefulWidget {
  final String message;
  final VoidCallback onDismiss;

  const _CameraErrorPanel({required this.message, required this.onDismiss});

  @override
  State<_CameraErrorPanel> createState() => _CameraErrorPanelState();
}

class _CameraErrorPanelState extends State<_CameraErrorPanel> {
  double _dragOffset = 0;

  void _handleDragUpdate(DragUpdateDetails details) {
    final next = (_dragOffset + details.delta.dy).clamp(0.0, 72.0);
    if (next == _dragOffset) return;
    setState(() => _dragOffset = next);
  }

  void _handleDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (_dragOffset > 36 || velocity > 300) {
      widget.onDismiss();
      return;
    }
    if (_dragOffset == 0) return;
    setState(() => _dragOffset = 0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return GestureDetector(
      onVerticalDragUpdate: _handleDragUpdate,
      onVerticalDragEnd: _handleDragEnd,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _dragOffset, 0),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.card.withValues(alpha: theme.isDark ? 0.94 : 0.98),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: theme.border, width: 1),
            boxShadow: [
              BoxShadow(
                color: AppColors.black.withValues(
                  alpha: theme.isDark ? 0.32 : 0.1,
                ),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: theme.destructiveMuted,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: HugeIcon(
                      icon: HugeIcons.strokeRoundedAlert02,
                      size: 19,
                      color: theme.destructive,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.message,
                    style: AppTextStyles.body.copyWith(
                      color: theme.textPrimary,
                      fontSize: 13,
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: widget.onDismiss,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: theme.textPrimary,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      'Try again',
                      style: AppTextStyles.label.copyWith(
                        color: theme.background,
                        fontSize: 12,
                        height: 1,
                        fontWeight: FontWeight.w700,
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

class _ScanFlowFooter extends StatelessWidget {
  final bool canGoBack;
  final bool canProceed;
  final VoidCallback onBack;
  final VoidCallback onContinue;

  const _ScanFlowFooter({
    required this.canGoBack,
    required this.canProceed,
    required this.onBack,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return ActionFooter(
      padding: const EdgeInsets.fromLTRB(
        AppDimens.gapM,
        AppDimens.gapM,
        AppDimens.gapM,
        AppDimens.gapXL,
      ),
      showBorder: true,
      backgroundColor: theme.card,
      backButton: canGoBack
          ? AppBackButton(onTap: onBack, size: 54, borderRadius: 15)
          : null,
      primaryButton: LiquidGlassCtaButton(
        text: 'Continue',
        light: theme.isDark,
        borderRadius: 26,
        solidFill: true,
        height: 58,
        fontSize: 17,
        iconSize: 20,
        onTap: canProceed ? onContinue : null,
      ),
    );
  }
}
