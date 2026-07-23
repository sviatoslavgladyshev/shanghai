part of 'design_result_screen.dart';

class _ZoomableImageScreen extends StatelessWidget {
  final String imageUrl;

  const _ZoomableImageScreen({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    return ScreenScaffold(
      includeTopSafeArea: false,
      includeBottomSafeArea: false,
      bodyColor: AppColors.black,
      statusBarColor: AppColors.black,
      children: [
        ColoredBox(
          color: AppColors.black,
          child: SafeArea(
            bottom: false,
            child: SizedBox(
              height: AppDimens.headerHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppDimens.gapM),
                child: Row(
                  children: [
                    AppBackButton(onTap: () => Navigator.of(context).pop()),
                    const SizedBox(width: AppDimens.backButtonSpacing),
                    Expanded(
                      child: Text(
                        'Preview',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.subheading.copyWith(
                          color: AppColors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: InteractiveViewer(
            minScale: 1,
            maxScale: 4,
            child: Center(
              child: Image(
                image: DesignService.getSizedImageProvider(
                  imageUrl,
                  cacheWidth: 1600,
                ),
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
        ColoredBox(
          color: AppColors.black,
          child: const SafeArea(top: false, child: SizedBox.shrink()),
        ),
      ],
    );
  }
}

class _Design3DViewerScreen extends StatefulWidget {
  final _ThreeDViewController controller;
  final bool forceGeneratingState;

  const _Design3DViewerScreen({
    required this.controller,
    this.forceGeneratingState = false,
  });

  @override
  State<_Design3DViewerScreen> createState() => _Design3DViewerScreenState();
}

class _Design3DViewerScreenState extends State<_Design3DViewerScreen>
    with WidgetsBindingObserver {
  static const List<DeviceOrientation> _viewerOrientations =
      <DeviceOrientation>[
        DeviceOrientation.portraitUp,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ];
  static const List<DeviceOrientation> _defaultOrientations =
      <DeviceOrientation>[DeviceOrientation.portraitUp];

  bool get _isPending =>
      widget.forceGeneratingState || widget.controller.is3DPending;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(SystemChrome.setPreferredOrientations(_viewerOrientations));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(SystemChrome.setPreferredOrientations(_defaultOrientations));
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    if (!mounted) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final viewport = MediaQuery.sizeOf(context);
    final isLandscape = viewport.width > viewport.height;
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        return MediaQuery.removePadding(
          context: context,
          removeTop: true,
          removeBottom: true,
          removeLeft: true,
          removeRight: true,
          child: ScreenScaffold(
            includeTopSafeArea: false,
            includeBottomSafeArea: false,
            bodyColor: theme.background,
            statusBarColor: AppColors.black,
            children: [
              Expanded(
                child: _buildFullScreen3D(
                  context,
                  isLandscape: isLandscape,
                  viewport: viewport,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFullScreen3D(
    BuildContext context, {
    required bool isLandscape,
    required Size viewport,
  }) {
    final metrics = _DesignResultLayoutMetrics.fromSize(viewport);
    final topSafeInset = MediaQuery.of(context).viewPadding.top;
    final overlayTopInset =
        metrics.overlayInset + (isLandscape ? 10.0 : topSafeInset + 8.0);
    final viewerState = _viewerBodyFor(
      context: context,
      isLandscape: isLandscape,
    );
    return Stack(
      children: [
        Positioned.fill(
          child: AnimatedSwitcher(
            duration: AppMotion.medium,
            switchInCurve: AppMotion.emphasize,
            switchOutCurve: AppMotion.exit,
            transitionBuilder: (child, animation) =>
                _buildFadeSlideTransition(child, animation, beginY: 0.04),
            child: KeyedSubtree(
              key: ValueKey(
                '${viewerState.$1}-${viewport.width.round()}x${viewport.height.round()}',
              ),
              child: viewerState.$2,
            ),
          ),
        ),
        Positioned(
          top: overlayTopInset,
          left: metrics.overlayInset,
          child: _ViewerOverlayButton(
            label: 'Back to design',
            icon: HugeIcons.strokeRoundedArrowLeft01,
            onTap: () => Navigator.of(context).pop(),
          ),
        ),
      ],
    );
  }

  (String, Widget) _viewerBodyFor({
    required BuildContext context,
    required bool isLandscape,
  }) {
    if (!isLandscape) {
      if (_isPending) {
        return ('loading', _buildGeneratingState(context));
      }
      if (widget.controller.hasModel) {
        return ('rotate', _buildRotateToLandscapeState(context));
      }
    }

    return ('viewer', _build3DView(context));
  }

  Widget _buildGeneratingState(BuildContext context) {
    final metrics = _DesignResultLayoutMetrics.fromSize(
      MediaQuery.sizeOf(context),
    );
    return _ThreeDGlassLoadingPanel(metrics: metrics);
  }

  Widget _buildRotateToLandscapeState(BuildContext context) {
    final theme = context.appTheme;
    final metrics = _DesignResultLayoutMetrics.fromSize(
      MediaQuery.sizeOf(context),
    );
    return _ViewerStateCard(
      metrics: metrics,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          HugeIcon(
            icon: HugeIcons.strokeRoundedRotate01,
            size: metrics.stateIconSize,
            color: theme.textPrimary,
          ),
          SizedBox(height: metrics.contentSpacing),
          const Text(
            '3D is ready',
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionTitle,
          ),
          SizedBox(height: metrics.inlineSpacing + 2),
          Text(
            'Rotate your phone to landscape to view and interact with the 3D model.',
            textAlign: TextAlign.center,
            style: AppTextStyles.body.copyWith(color: theme.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _build3DView(BuildContext context) {
    if (_isPending) {
      return _buildGeneratingState(context);
    }

    final url = widget.controller.resolved3DUrl ?? '';
    final theme = context.appTheme;

    if (url.isEmpty) {
      final message =
          widget.controller.threeDError ??
          'This design does not have a 3D model attached yet.';
      final title = widget.controller.threeDError != null
          ? '3D view unavailable'
          : '3D model unavailable';

      return _buildUnavailableState(
        context: context,
        title: title,
        message: message,
        theme: theme,
      );
    }

    return PlyViewer(filePath: url, backgroundColor: theme.background);
  }

  Widget _buildUnavailableState({
    required BuildContext context,
    required String title,
    required String message,
    required AppThemeData theme,
  }) {
    final metrics = _DesignResultLayoutMetrics.fromSize(
      MediaQuery.sizeOf(context),
    );
    return _ViewerStateCard(
      metrics: metrics,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionTitle,
          ),
          SizedBox(height: metrics.inlineSpacing + 2),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.body.copyWith(color: theme.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _ViewerStateCard extends StatelessWidget {
  final _DesignResultLayoutMetrics metrics;
  final Widget child;

  const _ViewerStateCard({required this.metrics, required this.child});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: metrics.stateHorizontalPadding,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: metrics.stateCardMaxWidth),
          child: AppSurface(
            padding: EdgeInsets.all(metrics.stateCardPadding),
            radius: metrics.surfaceRadius + 2,
            child: child,
          ),
        ),
      ),
    );
  }
}

class _ThreeDGlassLoadingPanel extends StatefulWidget {
  final _DesignResultLayoutMetrics metrics;

  const _ThreeDGlassLoadingPanel({required this.metrics});

  @override
  State<_ThreeDGlassLoadingPanel> createState() =>
      _ThreeDGlassLoadingPanelState();
}

class _ThreeDGlassLoadingPanelState extends State<_ThreeDGlassLoadingPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  static const _stages = [
    'Mapping your room',
    'Preparing the 3D layout',
    'Building your 3D view',
    'Finalizing your design',
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final viewport = MediaQuery.sizeOf(context);
    final compact = viewport.width < 390 || viewport.height < 720;
    final panelRadius = compact ? 28.0 : 32.0;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            theme.background,
            Color.lerp(
              theme.background,
              theme.primary,
              theme.isDark ? 0.18 : 0.08,
            )!,
            Color.lerp(
              theme.background,
              theme.accent,
              theme.isDark ? 0.14 : 0.06,
            )!,
          ],
        ),
      ),
      child: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: widget.metrics.stateHorizontalPadding,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: widget.metrics.stateCardMaxWidth + 40,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(panelRadius),
                boxShadow: [
                  BoxShadow(
                    color: theme.shadow.withValues(
                      alpha: theme.isDark ? 0.42 : 0.16,
                    ),
                    blurRadius: 42,
                    spreadRadius: -10,
                    offset: const Offset(0, 24),
                  ),
                ],
              ),
              child: LiquidGlass.withOwnLayer(
                settings: LiquidGlassSettings(
                  thickness: theme.isDark ? 26 : 24,
                  blur: theme.isDark ? 24 : 22,
                  glassColor: theme.isDark
                      ? const Color(0x30000000)
                      : const Color(0xA8FFFFFF),
                  lightIntensity: theme.isDark ? 1.0 : 1.38,
                  ambientStrength: theme.isDark ? 0.5 : 0.34,
                  saturation: theme.isDark ? 1.08 : 1.18,
                ),
                shape: LiquidRoundedSuperellipse(borderRadius: panelRadius),
                clipBehavior: Clip.antiAlias,
                child: Container(
                  padding: EdgeInsets.all(compact ? 22 : 26),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(panelRadius),
                    border: Border.all(
                      color: theme.isDark
                          ? const Color(0x42FFFFFF)
                          : const Color(0xC9FFFFFF),
                      width: 1,
                    ),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppColors.white.withValues(
                          alpha: theme.isDark ? 0.05 : 0.34,
                        ),
                        AppColors.white.withValues(
                          alpha: theme.isDark ? 0.01 : 0.12,
                        ),
                      ],
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Creating your design',
                        style: AppTextStyles.overline.copyWith(
                          color: theme.primary,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Building your 3D room',
                        style: theme.text.title.copyWith(
                          color: theme.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'This usually takes a moment. You can return to your design while we finish.',
                        style: theme.text.body.copyWith(
                          color: theme.textSecondary,
                          height: 1.35,
                        ),
                      ),
                      SizedBox(height: compact ? 18 : 24),
                      AspectRatio(
                        aspectRatio: 1.38,
                        child: AnimatedBuilder(
                          animation: _controller,
                          builder: (context, _) {
                            return CustomPaint(
                              painter: _ThreeDRoomLoadingPainter(
                                progress: _controller.value,
                                theme: theme,
                              ),
                              child: const SizedBox.expand(),
                            );
                          },
                        ),
                      ),
                      SizedBox(height: compact ? 18 : 22),
                      AnimatedBuilder(
                        animation: _controller,
                        builder: (context, _) {
                          final activeIndex =
                              (_controller.value * _stages.length).floor() %
                              _stages.length;
                          return Column(
                            children: [
                              for (var i = 0; i < _stages.length; i++)
                                _ThreeDStageRow(
                                  label: _stages[i],
                                  active: i == activeIndex,
                                ),
                            ],
                          );
                        },
                      ),
                    ],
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

class _ThreeDStageRow extends StatelessWidget {
  final String label;
  final bool active;

  const _ThreeDStageRow({required this.label, required this.active});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return AnimatedContainer(
      duration: AppMotion.quick,
      curve: AppMotion.standard,
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          AnimatedContainer(
            duration: AppMotion.quick,
            width: active ? 20 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: active ? theme.primary : theme.border,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: theme.text.caption.copyWith(
                color: active ? theme.textPrimary : theme.textMuted,
                fontWeight: active ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThreeDRoomLoadingPainter extends CustomPainter {
  final double progress;
  final AppThemeData theme;

  _ThreeDRoomLoadingPainter({required this.progress, required this.theme});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final radius = Radius.circular(size.shortestSide * 0.12);
    final background = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          theme.isDark ? const Color(0x22000000) : const Color(0x4DFFFFFF),
          Color.lerp(
            theme.primary,
            theme.background,
            0.72,
          )!.withValues(alpha: theme.isDark ? 0.28 : 0.18),
        ],
      ).createShader(rect);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, radius), background);

    final gridPaint = Paint()
      ..color = theme.textMuted.withValues(alpha: theme.isDark ? 0.22 : 0.18)
      ..strokeWidth = 1;
    for (var i = 1; i < 6; i++) {
      final y = size.height * (0.18 + i * 0.105);
      canvas.drawLine(
        Offset(size.width * 0.12, y),
        Offset(size.width * 0.88, y + size.height * 0.16),
        gridPaint,
      );
    }
    for (var i = 0; i < 5; i++) {
      final x = size.width * (0.18 + i * 0.16);
      canvas.drawLine(
        Offset(x, size.height * 0.22),
        Offset(x - size.width * 0.16, size.height * 0.78),
        gridPaint,
      );
    }

    final linePaint = Paint()
      ..color = theme.textPrimary.withValues(alpha: theme.isDark ? 0.68 : 0.54)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    final glowPaint = Paint()
      ..color = theme.primary.withValues(alpha: theme.isDark ? 0.34 : 0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

    final floor = Path()
      ..moveTo(size.width * 0.18, size.height * 0.7)
      ..lineTo(size.width * 0.48, size.height * 0.42)
      ..lineTo(size.width * 0.82, size.height * 0.61)
      ..lineTo(size.width * 0.52, size.height * 0.86)
      ..close();
    canvas.drawPath(floor, glowPaint);
    canvas.drawPath(floor, linePaint);

    final leftWall = Path()
      ..moveTo(size.width * 0.18, size.height * 0.7)
      ..lineTo(size.width * 0.18, size.height * 0.28)
      ..lineTo(size.width * 0.48, size.height * 0.12)
      ..lineTo(size.width * 0.48, size.height * 0.42);
    final rightWall = Path()
      ..moveTo(size.width * 0.48, size.height * 0.12)
      ..lineTo(size.width * 0.82, size.height * 0.31)
      ..lineTo(size.width * 0.82, size.height * 0.61);
    canvas.drawPath(leftWall, linePaint);
    canvas.drawPath(rightWall, linePaint);

    final furniturePaint = Paint()
      ..color = theme.primary.withValues(alpha: theme.isDark ? 0.48 : 0.36)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * 0.4,
          size.height * 0.52,
          size.width * 0.22,
          size.height * 0.13,
        ),
        const Radius.circular(10),
      ),
      furniturePaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.36, size.height * 0.72),
      Offset(size.width * 0.64, size.height * 0.78),
      furniturePaint,
    );

    final scanY = lerpDouble(size.height * 0.18, size.height * 0.82, progress)!;
    final scanPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          theme.primary.withValues(alpha: 0),
          theme.primary.withValues(alpha: theme.isDark ? 0.52 : 0.38),
          theme.primary.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromLTWH(0, scanY - 18, size.width, 36));
    canvas.drawRect(Rect.fromLTWH(0, scanY - 18, size.width, 36), scanPaint);

    final orbitPaint = Paint()
      ..color = theme.accent.withValues(alpha: theme.isDark ? 0.58 : 0.42)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final orbitRect = Rect.fromCenter(
      center: center,
      width: size.width * 0.64,
      height: size.height * 0.34,
    );
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(progress * pi * 2);
    canvas.translate(-center.dx, -center.dy);
    canvas.drawArc(orbitRect, -0.2, pi * 1.15, false, orbitPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ThreeDRoomLoadingPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.theme != theme;
  }
}

class _ViewerOverlayButton extends StatefulWidget {
  final String label;
  final List<List<dynamic>> icon;
  final VoidCallback onTap;

  const _ViewerOverlayButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  State<_ViewerOverlayButton> createState() => _ViewerOverlayButtonState();
}

class _ViewerOverlayButtonState extends State<_ViewerOverlayButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) {
        HapticFeedback.lightImpact();
        setState(() => _isPressed = true);
      },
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
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: _isPressed
                ? context.appTheme.background.withValues(alpha: 0.1)
                : const Color(0x00000000),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              HugeIcon(
                icon: widget.icon,
                size: 20,
                color: context.appTheme.textPrimary,
              ),
              const SizedBox(width: 6),
              Text(
                widget.label,
                style: AppTextStyles.body.copyWith(
                  color: context.appTheme.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
