import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../core/constants/design_constants.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/status_bar.dart';
import '../../../data/design_taxonomy.dart';
import '../../../data/models/design.dart';
import '../../../data/models/furniture_item.dart';
import '../../../services/design_service.dart';
import '../../../services/model_cache_service.dart';
import '../../../services/original_room_image_cache.dart';
import '../../../services/room_service.dart';
import '../../../services/scan_activity_service.dart';
import '../../../services/scan_recovery_service.dart';
import '../../widgets/misc/slide_route.dart';
import '../../widgets/misc/app_state_widgets.dart';
import '../../widgets/misc/header_app.dart';
import '../../widgets/misc/screen_scaffold.dart';
import '../../widgets/modals/tracking_actions_menu.dart';
import 'design_result_screen.dart';
import 'design_tracking_theme.dart';

enum SelectedDetailIconKind {
  room,
  style,
  color,
  budget,
  scale,
  layout,
  furniture,
  lighting,
  finish,
  detail,
}

class DesignTrackingScreen extends StatefulWidget {
  final String loadingMessage;
  final int generationStageIndex;
  final double generationProgress;
  final DateTime? generationStartedAt;
  final String? submitError;
  final Uint8List? originalImageBytes;
  final String? originalImageUrl;
  final String? originalImageAssetPath;
  final ImageProvider? originalImageProvider;
  final Map<String, Object?>? selectedParameters;
  final VoidCallback? onClose;
  final VoidCallback? onContinueInBackground;
  final Future<void> Function()? onRetryGeneration;
  final Future<void> Function()? onCancelGeneration;
  final bool isCancellingGeneration;
  final bool embedded;
  final bool showContinueInBackground;
  final bool isOnboardingFlow;
  final String? liveDesignId;
  final ScanRecoveryState? initialLiveState;

  const DesignTrackingScreen({
    super.key,
    required this.loadingMessage,
    required this.generationStageIndex,
    this.generationProgress = 0,
    this.generationStartedAt,
    this.submitError,
    this.originalImageBytes,
    this.originalImageUrl,
    this.originalImageAssetPath,
    this.originalImageProvider,
    this.selectedParameters,
    this.onClose,
    this.onContinueInBackground,
    this.onRetryGeneration,
    this.onCancelGeneration,
    this.isCancellingGeneration = false,
    this.embedded = false,
    this.showContinueInBackground = false,
    this.isOnboardingFlow = false,
    this.liveDesignId,
    this.initialLiveState,
  });

  DesignTrackingScreen.live({
    Key? key,
    required ScanRecoveryState state,
    VoidCallback? onClose,
  }) : this(
         key: key,
         loadingMessage: state.message,
         generationStageIndex: state.generationStageIndex,
         generationProgress: state.progress,
         generationStartedAt: state.startedAt,
         submitError: state.errorMessage,
         selectedParameters: state.selectedParameters,
         showContinueInBackground: false,
         onClose: onClose,
         liveDesignId: state.designId,
         initialLiveState: state,
       );

  @override
  State<DesignTrackingScreen> createState() => _DesignTrackingScreenState();
}

class _DesignTrackingScreenState extends State<DesignTrackingScreen>
    with WidgetsBindingObserver {
  bool _isOpeningResult = false;
  bool _isCancellingLiveGeneration = false;
  bool _isLoadingLiveOriginalImage = false;
  bool _portraitUiLockApplied = false;
  String? _liveCancelError;
  String? _liveOriginalImageUrl;
  Uint8List? _liveOriginalImageBytes;

  String _ts() => DateTime.now().toIso8601String();

  void _trace(String event, {Map<String, Object?> fields = const {}}) {
    final payload = fields.entries
        .map((entry) => '${entry.key}=${entry.value}')
        .join(' ');
    debugPrint('[TrackingTrace] ${_ts()} event=$event $payload');
  }

  String? get _liveDesignId => widget.liveDesignId?.trim();

  ScanRecoveryState? get _liveState {
    final designId = _liveDesignId;
    if (designId == null || designId.isEmpty) return null;
    return ScanRecoveryService.stateForDesign(designId) ??
        widget.initialLiveState;
  }

  String get loadingMessage => _liveState?.message ?? widget.loadingMessage;
  int get generationStageIndex =>
      _liveState?.generationStageIndex ?? widget.generationStageIndex;
  double get generationProgress =>
      (_liveState?.progress ?? widget.generationProgress)
          .clamp(0.0, 1.0)
          .toDouble();
  DateTime? get generationStartedAt =>
      _liveState?.startedAt ?? widget.generationStartedAt;
  String? get submitError =>
      _liveCancelError ?? _liveState?.errorMessage ?? widget.submitError;
  Uint8List? get originalImageBytes =>
      widget.originalImageBytes ?? _liveOriginalImageBytes;
  String? get originalImageUrl {
    final selected = _liveState?.selectedParameters['OriginalImageUrl']
        ?.toString();
    if (selected != null && selected.trim().isNotEmpty) {
      return selected.trim();
    }
    if ((_liveOriginalImageUrl ?? '').trim().isNotEmpty) {
      return _liveOriginalImageUrl!.trim();
    }
    return widget.originalImageUrl;
  }

  String? get originalImageAssetPath => widget.originalImageAssetPath;
  ImageProvider? get originalImageProvider => widget.originalImageProvider;
  Map<String, Object?>? get selectedParameters =>
      _liveState?.selectedParameters ?? widget.selectedParameters;
  VoidCallback? get onClose => widget.onClose;
  VoidCallback? get onContinueInBackground => widget.onContinueInBackground;
  Future<void> Function()? get onRetryGeneration => widget.onRetryGeneration;
  Future<void> Function()? get onCancelGeneration {
    final liveState = _liveState;
    if (liveState != null) {
      return liveState.isPending ? _cancelLiveGeneration : null;
    }
    return widget.onCancelGeneration;
  }

  bool get isCancellingGeneration =>
      _isCancellingLiveGeneration || widget.isCancellingGeneration;
  bool get embedded => widget.embedded;
  bool get showContinueInBackground => widget.showContinueInBackground;
  bool get isOnboardingFlow => widget.isOnboardingFlow;

  @override
  void initState() {
    super.initState();
    unawaited(_lockUiOrientationToPortrait());
    _trace(
      'init',
      fields: {
        'liveDesignId': _liveDesignId,
        'isOnboardingFlow': isOnboardingFlow,
      },
    );
    if (_liveDesignId != null) {
      WidgetsBinding.instance.addObserver(this);
      ScanRecoveryService.notifier.addListener(_handleLiveStateChanged);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _trace('post_frame_sync_start', fields: {'designId': _liveDesignId});
        if (!mounted) return;
        _handleLiveStateChanged();
        unawaited(_loadLiveOriginalImageBytes());
        unawaited(_loadLiveOriginalImageUrl());
        unawaited(
          ScanRecoveryService.forceSynchronize(designId: _liveDesignId),
        );
      });
    }
  }

  /// Loads the locally cached "before" photo for a design reopened without
  /// its in-memory bytes (e.g. from Home's in-progress card) — the backend
  /// only surfaces a source image URL once generation has caught up, if
  /// ever, so this local copy is the only reliable source until then.
  Future<void> _loadLiveOriginalImageBytes() async {
    final designId = _liveDesignId;
    if (designId == null || designId.isEmpty) return;
    if (widget.originalImageBytes != null) return;
    if (_liveOriginalImageBytes != null) return;

    final bytes = await OriginalRoomImageCache.read(designId);
    if (!mounted || bytes == null) return;
    setState(() {
      _liveOriginalImageBytes = bytes;
    });
  }

  Future<void> _loadLiveOriginalImageUrl() async {
    final designId = _liveDesignId;
    if (designId == null || designId.isEmpty) {
      _trace('load_image_url_skip', fields: {'reason': 'no_design_id'});
      return;
    }
    if (_isLoadingLiveOriginalImage) {
      _trace('load_image_url_skip', fields: {'reason': 'already_loading'});
      return;
    }
    if ((_liveOriginalImageUrl ?? '').trim().isNotEmpty) {
      _trace(
        'load_image_url_skip',
        fields: {
          'reason': 'already_set_live',
          'url': _liveOriginalImageUrl!.substring(0, 40),
        },
      );
      return;
    }
    if ((widget.originalImageUrl ?? '').trim().isNotEmpty) {
      _trace('load_image_url_skip', fields: {'reason': 'widget_url_present'});
      return;
    }

    _trace('load_image_url_start', fields: {'designId': designId});
    _isLoadingLiveOriginalImage = true;
    Design? design;
    try {
      design = await DesignService.getAuthoritativeDesign(designId);
    } finally {
      _isLoadingLiveOriginalImage = false;
    }
    if (!mounted || design == null) {
      _trace(
        'load_image_url_skip',
        fields: {'reason': 'no_design_or_unmounted', 'designId': designId},
      );
      return;
    }

    _trace(
      'load_image_url_design_fetched',
      fields: {
        'designId': designId,
        'sourceImageUrl': design.sourceImageUrl ?? 'null',
        'threeDSourceImage': design.threeDSourceImage ?? 'null',
      },
    );

    final next = design.sourceImageUrl?.trim().isNotEmpty == true
        ? design.sourceImageUrl!.trim()
        : (design.threeDSourceImage?.trim().isNotEmpty == true
              ? design.threeDSourceImage!.trim()
              : null);
    if (next == null || next.isEmpty) {
      _trace(
        'load_image_url_skip',
        fields: {'reason': 'no_url_in_design', 'designId': designId},
      );
      return;
    }

    _trace(
      'load_image_url_resolved',
      fields: {
        'designId': designId,
        'url': next.substring(0, next.length.clamp(0, 60)),
      },
    );
    setState(() {
      _liveOriginalImageUrl = next;
    });
  }

  Future<void> _lockUiOrientationToPortrait() async {
    try {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
      _portraitUiLockApplied = true;
    } catch (_) {
      _portraitUiLockApplied = false;
    }
  }

  Future<void> _restoreUiOrientations() async {
    if (!_portraitUiLockApplied) return;
    try {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
    } catch (_) {}
  }

  @override
  void dispose() {
    _trace('dispose', fields: {'liveDesignId': _liveDesignId});
    if (_liveDesignId != null) {
      ScanRecoveryService.notifier.removeListener(_handleLiveStateChanged);
      WidgetsBinding.instance.removeObserver(this);
    }
    unawaited(_restoreUiOrientations());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _trace(
      'lifecycle',
      fields: {'state': state.name, 'liveDesignId': _liveDesignId},
    );
    if (state != AppLifecycleState.resumed || _liveDesignId == null) return;
    unawaited(ScanRecoveryService.forceSynchronize(designId: _liveDesignId));
  }

  void _handleLiveStateChanged() {
    if (!mounted) return;
    final state = _liveState;
    _trace(
      'live_state_changed',
      fields: {
        'designId': state?.designId,
        'status': state?.status.name,
        'isCompleted': state?.isCompleted,
        'isPending': state?.isPending,
      },
    );
    setState(() {});
    if ((_liveOriginalImageUrl ?? '').trim().isEmpty) {
      unawaited(_loadLiveOriginalImageUrl());
    }
    if (state != null && state.isCompleted) {
      _trace('live_state_completed', fields: {'designId': state.designId});
      unawaited(_openCompletedDesign(state.designId));
    }
  }

  Future<void> _cancelLiveGeneration() async {
    if (_isCancellingLiveGeneration) return;
    final designId = _liveState?.designId.trim();
    if (designId == null || designId.isEmpty) return;

    setState(() {
      _isCancellingLiveGeneration = true;
      _liveCancelError = null;
    });

    try {
      await ScanRecoveryService.cancelPendingJob(designId: designId);
      if (!mounted) return;
      await Navigator.of(context).maybePop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isCancellingLiveGeneration = false;
        _liveCancelError = 'Couldn\'t cancel right now. Please try again.';
      });
    }
  }

  Future<void> _openCompletedDesign(String designId) async {
    final trimmedDesignId = designId.trim();
    if (trimmedDesignId.isEmpty || _isOpeningResult) return;
    _trace(
      'open_completed_design_start',
      fields: {'designId': trimmedDesignId},
    );
    _isOpeningResult = true;

    try {
      final design = await DesignService.getAuthoritativeDesign(
        trimmedDesignId,
      );
      _trace(
        'open_completed_design_loaded',
        fields: {'designFound': design != null, 'designId': trimmedDesignId},
      );
      if (!mounted || design == null) return;

      await DesignService.precacheDesignImages(
        context,
        design: design,
        maxFurnitureImages: 4,
        conceptImageUrls: _conceptImageUrls(design),
      );
      if (!mounted) return;

      unawaited(ModelCacheService.warmUp(design.modelUrl));
      await ScanRecoveryService.clearTerminalState(designId: trimmedDesignId);
      _trace(
        'open_completed_design_cleared_terminal',
        fields: {'designId': trimmedDesignId},
      );
      if (!mounted) return;

      _trace(
        'open_completed_design_push_replacement',
        fields: {'designId': trimmedDesignId},
      );
      Navigator.of(
        context,
      ).pushReplacement(SlideRoute(page: _resultScreenForDesign(design)));
    } finally {
      _trace(
        'open_completed_design_end',
        fields: {'designId': trimmedDesignId},
      );
      _isOpeningResult = false;
    }
  }

  List<String?> _conceptImageUrls(Design design) {
    if (design.generatedConceptsData.isEmpty) return const [];
    return RoomService.parseGeneratedConcepts({
      'generatedConcepts': design.generatedConceptsData,
    }).map((concept) => concept.generatedImage).toList(growable: false);
  }

  DesignResultScreen _resultScreenForDesign(Design design) {
    final generatedConcepts = design.generatedConceptsData.isNotEmpty
        ? RoomService.parseGeneratedConcepts({
            'generatedConcepts': design.generatedConceptsData,
          })
        : const <GeneratedRoomConcept>[];

    return DesignResultScreen(
      designId: design.id,
      initialDesign: design,
      roomType: design.roomType,
      budget: design.budget,
      style: design.style,
      scaleOfChange: design.scaleOfChange,
      furniture: design.furniture.map(_furnitureItemFromDesign).toList(),
      modelUrl: design.modelUrl,
      thumbnailUrl: design.thumbnailUrl,
      generatedConcepts: generatedConcepts,
      threeDStatus: design.threeDStatus,
      threeDError: design.threeDLastError,
      threeDSourceImage: design.threeDSourceImage,
      isNewDesign: true,
    );
  }

  FurnitureItem _furnitureItemFromDesign(DesignFurnitureItem item) {
    return FurnitureItem(
      name: item.name,
      shortName: item.shortName,
      brand: item.brand,
      price: item.price,
      category: item.category,
      icon: HugeIcons.strokeRoundedSofa01,
      imageUrl: item.imageUrl,
      productUrl: item.url ?? item.originalUrl,
      instructions: item.instructions,
      images: item.imageUrls.isNotEmpty ? item.imageUrls : null,
    );
  }

  List<Widget>? _headerActions() {
    if (onCancelGeneration == null && onRetryGeneration == null) return null;
    return [
      _TrackingMoreButton(
        hasError: submitError != null,
        onRetryGeneration: onRetryGeneration,
        onCancelGeneration: onCancelGeneration,
        isCancelling: isCancellingGeneration,
      ),
    ];
  }

  void _quitCreatingScreen(BuildContext context) {
    unawaited(
      ScanActivityService.update(
        message: 'Generation continues in background...',
      ),
    );

    if (onContinueInBackground != null) {
      onContinueInBackground!();
      return;
    }

    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _closeScreen(BuildContext context) {
    if (submitError == null &&
        showContinueInBackground &&
        onContinueInBackground != null) {
      _quitCreatingScreen(context);
      return;
    }

    if (onClose != null) {
      onClose!();
      return;
    }

    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final scaffoldColor = theme.background;
    final backgroundDecoration = BoxDecoration(color: theme.background);
    final statusBarBrightness = scaffoldColor.computeLuminance() > 0.5
        ? Brightness.light
        : Brightness.dark;

    StatusBar.set(brightness: statusBarBrightness, color: scaffoldColor);
    final content = embedded
        ? ColoredBox(
            color: scaffoldColor,
            child: Column(
              children: [
                SafeArea(
                  bottom: false,
                  child: AppHeader(
                    title: 'Creating your design',
                    showBackButton: !isOnboardingFlow,
                    onBack: () => _closeScreen(context),
                    backgroundColor: scaffoldColor,
                    showBorder: false,
                    actions: _headerActions(),
                  ),
                ),
                Expanded(
                  child: SafeArea(
                    top: false,
                    bottom: false,
                    child: _buildContent(
                      context: context,
                      backgroundDecoration: backgroundDecoration,
                    ),
                  ),
                ),
              ],
            ),
          )
        : ScreenScaffold(
            header: AppHeader(
              title: 'Creating your design',
              showBackButton: !isOnboardingFlow,
              onBack: () => _closeScreen(context),
              backgroundColor: scaffoldColor,
              showBorder: false,
              actions: _headerActions(),
            ),
            bodyColor: scaffoldColor,
            statusBarColor: scaffoldColor,
            bottomSafeAreaColor: scaffoldColor,
            includeBottomSafeArea: false,
            children: [
              Expanded(
                child: _buildContent(
                  context: context,
                  backgroundDecoration: backgroundDecoration,
                ),
              ),
            ],
          );

    return StatusBar(
      brightness: statusBarBrightness,
      color: scaffoldColor,
      child: content,
    );
  }

  Widget _buildContent({
    required BuildContext context,
    required BoxDecoration backgroundDecoration,
  }) {
    final details = _normalizedDetails(selectedParameters);
    final imageProvider = _resolveOriginalImage();

    return Container(
      decoration: backgroundDecoration,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;
          final compact = width < 360 || height < 720;
          final contentMaxWidth = width > 860 ? 720.0 : width;
          final horizontalPadding = (width * 0.045)
              .clamp(14.0, 22.0)
              .toDouble();
          final bottomPadding = (height * 0.018).clamp(10.0, 16.0).toDouble();
          final gap = (height * 0.026).clamp(18.0, 28.0).toDouble();
          final heroHeight = (height * (compact ? 0.42 : 0.46))
              .clamp(280.0, 440.0)
              .toDouble();

          return SingleChildScrollView(
            padding: EdgeInsets.only(bottom: bottomPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _HeroPreview(
                  imageProvider: imageProvider,
                  compact: compact,
                  width: width,
                  height: heroHeight,
                ),
                SizedBox(height: gap),
                Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: contentMaxWidth),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: horizontalPadding,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // _PreviewCaption(
                          //   text: _previewDescription(imageProvider),
                          //   compact: compact,
                          // ),
                          // SizedBox(height: gap),
                          _StatusCard(
                            generationStageIndex: generationStageIndex,
                            generationProgress: generationProgress,
                            generationStartedAt: generationStartedAt,
                            submitError: submitError,
                            compact: compact,
                            isCancellingGeneration: isCancellingGeneration,
                          ),
                          SizedBox(height: gap),
                          _DetailsSummary(details: details, compact: compact),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  ImageProvider? _resolveOriginalImage() {
    if (originalImageProvider != null) return originalImageProvider;
    if (originalImageBytes != null && originalImageBytes!.isNotEmpty) {
      return MemoryImage(originalImageBytes!);
    }
    if (originalImageUrl != null && originalImageUrl!.trim().isNotEmpty) {
      return NetworkImage(originalImageUrl!.trim());
    }
    if (originalImageAssetPath != null &&
        originalImageAssetPath!.trim().isNotEmpty) {
      return AssetImage(originalImageAssetPath!.trim());
    }
    return null;
  }

  List<_TrackingDetail> _normalizedDetails(Map<String, Object?>? parameters) {
    if (parameters == null || parameters.isEmpty) return const [];

    final details = <_TrackingDetail>[];
    for (final entry in parameters.entries) {
      final value = _displayValue(entry.value);
      if (value == null) continue;
      final label = _detailLabelForGrid(entry.key);
      final normalizedValue = _detailValueForGrid(entry.key, value);
      final iconKind = _iconKindForKey(entry.key);
      details.add(
        _TrackingDetail(
          label: label,
          value: normalizedValue,
          iconKind: iconKind,
          customIcon: _customIconFor(entry.key, iconKind, value),
          backgroundImageAsset: _backgroundImageFor(iconKind, value),
        ),
      );
    }
    return details;
  }

  String? _backgroundImageFor(SelectedDetailIconKind iconKind, String value) {
    switch (iconKind) {
      case SelectedDetailIconKind.style:
        return DesignTaxonomy.optionFor(
          DesignTaxonomy.styleOptions,
          _firstSegment(value),
        )?.image;
      case SelectedDetailIconKind.room:
        return DesignTaxonomy.optionFor(
          DesignTaxonomy.roomOptions,
          _firstSegment(value),
        )?.image;
      case SelectedDetailIconKind.budget:
        final band = DesignTaxonomy.budgetBandFor(value);
        return _trackingBudgetImageFor(
          DesignTaxonomy.optionFor(DesignTaxonomy.budgetOptions, band)?.image,
        );
      case SelectedDetailIconKind.scale:
        final isReimagine = value.toLowerCase().contains('reimagine');
        return scaleOfChangeOptions
            .firstWhere(
              (option) =>
                  option.value ==
                  (isReimagine
                      ? ScaleOfChange.reimagine
                      : ScaleOfChange.refresh),
            )
            .image;
      default:
        return null;
    }
  }

  String? _trackingBudgetImageFor(String? taxonomyImage) {
    if (taxonomyImage == null || taxonomyImage.isEmpty) return taxonomyImage;
    return taxonomyImage.replaceFirst('-centered.png', '.png');
  }

  String _firstSegment(String value) {
    return value
        .split(RegExp(r'\s*[•,]\s*'))
        .map((part) => part.trim())
        .firstWhere((part) => part.isNotEmpty, orElse: () => value.trim());
  }

  List<List<dynamic>>? _customIconFor(
    String rawKey,
    SelectedDetailIconKind iconKind,
    String value,
  ) {
    if (iconKind == SelectedDetailIconKind.room) {
      return DesignIcons.forRoom(value);
    }
    if (iconKind == SelectedDetailIconKind.style) {
      return DesignIcons.forStyle(value);
    }
    final keyLower = rawKey.toLowerCase();
    if (keyLower.contains('change') || keyLower.contains('scale')) {
      return value.toLowerCase().contains('reimagine')
          ? HugeIcons.strokeRoundedSparkles
          : HugeIcons.strokeRoundedSofa01;
    }
    return null;
  }

  String _detailLabelForGrid(String rawKey) {
    final normalized = rawKey.toLowerCase();
    if (normalized.contains('change') || normalized.contains('scale')) {
      return 'Scale';
    }
    return _humanizeLabel(rawKey);
  }

  String _detailValueForGrid(String rawKey, String value) {
    final normalizedKey = rawKey.toLowerCase();
    if (!(normalizedKey.contains('change') ||
        normalizedKey.contains('scale'))) {
      return value;
    }

    final normalizedValue = value.trim().toLowerCase();
    if (normalizedValue.contains('reimagine')) {
      return 'Reimagine';
    }
    if (normalizedValue.contains('refresh')) {
      return 'Refresh';
    }

    final prettyValue = _humanizeLabel(value);
    if (prettyValue.length <= 12) {
      return prettyValue;
    }
    final firstWord = prettyValue.split(RegExp(r'\s+')).first;
    return firstWord.length <= 12 ? firstWord : prettyValue.substring(0, 12);
  }

  SelectedDetailIconKind _iconKindForKey(String rawKey) {
    final key = rawKey.toLowerCase();

    if (key.contains('room') || key.contains('space')) {
      return SelectedDetailIconKind.room;
    }
    if (key.contains('style') ||
        key.contains('theme') ||
        key.contains('mood')) {
      return SelectedDetailIconKind.style;
    }
    if (key.contains('color') || key.contains('palette')) {
      return SelectedDetailIconKind.color;
    }
    if (key.contains('budget') ||
        key.contains('price') ||
        key.contains('cost')) {
      return SelectedDetailIconKind.budget;
    }
    if (key.contains('change') || key.contains('scale')) {
      return SelectedDetailIconKind.scale;
    }
    if (key.contains('layout') ||
        key.contains('plan') ||
        key.contains('arrangement')) {
      return SelectedDetailIconKind.layout;
    }
    if (key.contains('furniture') || key.contains('decor')) {
      return SelectedDetailIconKind.furniture;
    }
    if (key.contains('light')) {
      return SelectedDetailIconKind.lighting;
    }
    if (key.contains('material') ||
        key.contains('finish') ||
        key.contains('texture')) {
      return SelectedDetailIconKind.finish;
    }

    return SelectedDetailIconKind.detail;
  }

  String? _displayValue(Object? value) {
    if (value == null) return null;
    if (value is String) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
    if (value is num) return value.toString();
    if (value is bool) return value ? 'Yes' : 'No';
    if (value is Enum) return _humanizeLabel(value.name);
    if (value is Iterable) {
      final items = value
          .map(_displayValue)
          .whereType<String>()
          .where((item) => item.trim().isNotEmpty)
          .toList();
      if (items.isEmpty) return null;
      return items.join(' • ');
    }
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  String _humanizeLabel(String raw) {
    final withSpaces = raw
        .replaceAllMapped(
          RegExp(r'([a-z0-9])([A-Z])'),
          (match) => '${match.group(1)} ${match.group(2)}',
        )
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .trim();
    if (withSpaces.isEmpty) return raw;

    final words = withSpaces.split(RegExp(r'\s+'));
    return words
        .map(
          (word) => word.isEmpty
              ? word
              : '${word[0].toUpperCase()}${word.substring(1)}',
        )
        .join(' ');
  }
}

/// Full-bleed hero: the room photo anchors the screen, with the section
/// title and "Original" tag floating on glass over the image instead of
/// stacking above it.
class _HeroPreview extends StatelessWidget {
  final ImageProvider? imageProvider;
  final bool compact;
  final double width;
  final double height;

  const _HeroPreview({
    required this.imageProvider,
    required this.compact,
    required this.width,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final inset = compact ? 14.0 : 16.0;

    final radius = BorderRadius.only(
      bottomLeft: Radius.circular(DesignTrackingTheme.heroRadius),
      bottomRight: Radius.circular(DesignTrackingTheme.heroRadius),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(
              alpha: theme.isDark ? 0.32 : 0.13,
            ),
            blurRadius: compact ? 18 : 24,
            spreadRadius: -8,
            offset: Offset(0, compact ? 9 : 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(DesignTrackingTheme.heroRadius),
          bottomRight: Radius.circular(DesignTrackingTheme.heroRadius),
        ),
        child: SizedBox(
          width: width,
          height: height,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [theme.surfaceAlt, theme.card],
              ),
            ),
            child: imageProvider == null
                ? _PreviewPlaceholder(compact: compact)
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      Image(image: imageProvider!, fit: BoxFit.cover),
                      // Scrim keeps the floating glass labels legible over a
                      // busy photo without flattening the image itself.
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0x99000000),
                              Color(0x00000000),
                              Color(0x00000000),
                              Color(0x8C000000),
                            ],
                            stops: [0, 0.24, 0.6, 1],
                          ),
                        ),
                      ),
                      Positioned(
                        left: inset,
                        top: inset,
                        child: _HeroGlassPill(
                          label: 'Your room',
                          icon: HugeIcons.strokeRoundedImage01,
                          compact: compact,
                          horizontalPadding: compact ? 11 : 13,
                          verticalPadding: compact ? 7 : 8,
                          iconSize: compact ? 13 : 14,
                          textStyle: AppTextStyles.label.copyWith(
                            fontWeight: FontWeight.w600,
                            fontSize: compact ? 12 : 13,
                          ),
                        ),
                      ),
                      Positioned(
                        left: inset,
                        bottom: inset,
                        child: _HeroGlassPill(
                          label: 'Original',
                          compact: compact,
                          horizontalPadding: compact ? 11 : 13,
                          verticalPadding: compact ? 6 : 7,
                          textStyle: AppTextStyles.caption.copyWith(
                            fontWeight: FontWeight.w600,
                            fontSize: compact ? 11 : 11.5,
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

class _HeroGlassPill extends StatelessWidget {
  final String label;
  final List<List<dynamic>>? icon;
  final bool compact;
  final double horizontalPadding;
  final double verticalPadding;
  final double? iconSize;
  final TextStyle textStyle;

  const _HeroGlassPill({
    required this.label,
    required this.compact,
    required this.horizontalPadding,
    required this.verticalPadding,
    required this.textStyle,
    this.icon,
    this.iconSize,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.18),
            blurRadius: 18,
            spreadRadius: -8,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: GlassContainer(
        useOwnLayer: true,
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: verticalPadding,
        ),
        shape: const LiquidRoundedSuperellipse(borderRadius: 999),
        settings: const LiquidGlassSettings(
          thickness: 18,
          blur: 16,
          glassColor: Color(0x42FFFFFF),
          lightIntensity: 1.35,
          ambientStrength: 0.24,
          saturation: 1,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null)
              HugeIcon(
                icon: icon!,
                size: iconSize ?? (compact ? 13 : 14),
                color: AppColors.white,
              ),
            if (icon != null) SizedBox(width: compact ? 6 : 7),
            Text(label, style: textStyle.copyWith(color: AppColors.white)),
          ],
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  final int generationStageIndex;
  final double generationProgress;
  final DateTime? generationStartedAt;
  final String? submitError;
  final bool compact;
  final bool isCancellingGeneration;

  const _StatusCard({
    required this.generationStageIndex,
    required this.generationProgress,
    required this.generationStartedAt,
    required this.submitError,
    required this.compact,
    this.isCancellingGeneration = false,
  });

  @override
  Widget build(BuildContext context) {
    final activeIndex = _normalizedStageIndex(generationStageIndex);
    final hasError = submitError != null;
    final isComplete = !hasError && activeIndex == _trackingStepCount - 1;

    return _MinimalTrackingCard(
      activeIndex: activeIndex,
      recoveredProgress: generationProgress,
      startedAt: generationStartedAt,
      hasError: hasError,
      isComplete: isComplete,
      errorMessage: submitError,
      compact: compact,
      isCancelling: isCancellingGeneration,
    );
  }

  int _normalizedStageIndex(int stageIndex) {
    if (stageIndex <= 0) return 0;
    if (stageIndex == 1) return 1;
    return 2;
  }
}

// Per-stage progress band the bar animates within. Real backend progress
// inside a stage (e.g. "queued" -> "processing") isn't surfaced to this
// screen, so each stage ramps toward a ceiling and then creeps the rest of
// the way (see _MinimalTrackingCardState) instead of snapping to one fixed
// percentage and sitting still — the "stuck at 50%" bug this replaces.
const List<double> _stageFloor = [0.04, 0.16, 0.82];
const List<double> _stageCeiling = [0.16, 0.80, 0.95];
const List<Duration> _stageRampDuration = [
  Duration(milliseconds: 500),
  Duration(seconds: 40),
  Duration(seconds: 10),
];

class _MinimalTrackingCard extends StatefulWidget {
  final int activeIndex;
  final double recoveredProgress;
  final DateTime? startedAt;
  final bool hasError;
  final bool isComplete;
  final String? errorMessage;
  final bool compact;
  final bool isCancelling;

  const _MinimalTrackingCard({
    required this.activeIndex,
    required this.recoveredProgress,
    required this.startedAt,
    required this.hasError,
    required this.isComplete,
    required this.errorMessage,
    required this.compact,
    this.isCancelling = false,
  });

  @override
  State<_MinimalTrackingCard> createState() => _MinimalTrackingCardState();
}

class _MinimalTrackingCardState extends State<_MinimalTrackingCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _creepTimer;
  double _rangeStart = 0;
  double _rangeEnd = 0;
  double _minimumProgress = 0;

  int get _effectiveStage =>
      widget.isComplete ? _trackingStepCount : widget.activeIndex;

  double get _clampedRecoveredProgress =>
      widget.recoveredProgress.clamp(0.0, 1.0).toDouble();

  double get _resumeProgressFloor {
    final startedAt = widget.startedAt;
    if (startedAt == null) return _clampedRecoveredProgress;
    if (widget.hasError || widget.isCancelling) {
      return _clampedRecoveredProgress;
    }

    final stage = _effectiveStage;
    if (stage >= _trackingStepCount) return 1.0;
    final clampedStage = stage.clamp(0, _stageFloor.length - 1);
    final elapsed = DateTime.now().difference(startedAt);
    if (elapsed <= Duration.zero) return _clampedRecoveredProgress;

    final floor = _stageFloor[clampedStage];
    var target = _stageCeiling[clampedStage];
    final ramp = _stageRampDuration[clampedStage];
    if (elapsed < ramp) {
      final t = elapsed.inMilliseconds / ramp.inMilliseconds;
      final curved = Curves.easeOutCubic.transform(t.clamp(0.0, 1.0));
      return math.max(
        _clampedRecoveredProgress,
        floor + (target - floor) * curved,
      );
    }

    final creepTicks =
        (elapsed - ramp).inSeconds ~/ const Duration(seconds: 3).inSeconds;
    for (var i = 0; i < creepTicks; i += 1) {
      final headroom = 0.99 - target;
      target = (target + headroom * 0.08).clamp(0.0, 0.99);
    }
    return math.max(_clampedRecoveredProgress, target);
  }

  @override
  void initState() {
    super.initState();
    _minimumProgress = _resumeProgressFloor;
    _controller = AnimationController(vsync: this)
      ..addListener(() => setState(() {}));
    _enterStage(_effectiveStage, fromZero: true);
    if (widget.hasError || widget.isCancelling) _controller.stop();
  }

  @override
  void didUpdateWidget(_MinimalTrackingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _minimumProgress = math.max(_minimumProgress, _resumeProgressFloor);
    if ((widget.hasError && !oldWidget.hasError) ||
        (widget.isCancelling && !oldWidget.isCancelling)) {
      _creepTimer?.cancel();
      _controller.stop();
      return;
    }
    final oldStage = oldWidget.isComplete
        ? _trackingStepCount
        : oldWidget.activeIndex;
    if (_effectiveStage != oldStage) {
      _enterStage(_effectiveStage);
    }
  }

  @override
  void dispose() {
    _creepTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _enterStage(int stage, {bool fromZero = false}) {
    _creepTimer?.cancel();
    final isFinal = stage >= _trackingStepCount;
    final floor = isFinal
        ? 1.0
        : _stageFloor[stage.clamp(0, _stageFloor.length - 1)];
    final effectiveFloor = math.max(floor, _minimumProgress);
    // Never let a stage transition visually regress: start from wherever the
    // bar already was, but at least at this stage's floor.
    _rangeStart = fromZero
        ? _minimumProgress
        : math.max(_currentValue(), effectiveFloor);
    final target = isFinal
        ? 1.0
        : _stageCeiling[stage.clamp(0, _stageCeiling.length - 1)];
    _rangeEnd = math.max(target, _rangeStart).clamp(0.0, isFinal ? 1.0 : 0.99);
    final duration = isFinal
        ? const Duration(milliseconds: 320)
        : _stageRampDuration[stage.clamp(0, _stageRampDuration.length - 1)];
    _controller.duration = duration;
    unawaited(
      _controller.forward(from: 0).whenComplete(() {
        if (!isFinal && mounted) _startCreep();
      }),
    );
  }

  void _startCreep() {
    // The ramp above reaches the stage's ceiling on a fixed clock, but the
    // backend can still be "queued"/"processing" well past that — nudge the
    // bar a little further every few seconds so it keeps reading as live
    // instead of freezing again once the ramp finishes.
    _creepTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      setState(() {
        final headroom = 0.99 - _rangeEnd;
        _rangeEnd = (_rangeEnd + headroom * 0.08).clamp(0.0, 0.99);
      });
    });
  }

  double _currentValue() {
    final curved = Curves.easeOutCubic.transform(_controller.value);
    return _rangeStart + (_rangeEnd - _rangeStart) * curved;
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final hasError = widget.hasError;
    final isComplete = widget.isComplete;
    final compact = widget.compact;
    final errorMessage = widget.errorMessage;
    final fillColor = theme.isDark ? AppColors.white : AppColors.black;
    final trackColor = theme.isDark
        ? const Color(0x24FFFFFF)
        : const Color(0x14000000);
    final progress = math.max(_currentValue(), _minimumProgress);
    final statusText = widget.isCancelling
        ? 'Stopping generation...'
        : (hasError
              ? 'Processing paused'
              : (isComplete
                    ? 'Processing complete'
                    : 'Processing your room design'));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            boxShadow: [
              BoxShadow(
                color: theme.shadow.withValues(
                  alpha: theme.isDark ? 0.2 : 0.08,
                ),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: GlassContainer(
            useOwnLayer: true,
            height: compact ? 30 : 32,
            padding: EdgeInsets.symmetric(horizontal: compact ? 9 : 10),
            shape: const LiquidRoundedSuperellipse(borderRadius: 999),
            settings: LiquidGlassSettings(
              thickness: 18,
              blur: 16,
              glassColor: theme.isDark
                  ? const Color(0x22000000)
                  : const Color(0x70FFFFFF),
              lightIntensity: theme.isDark ? 1.0 : 1.45,
              ambientStrength: theme.isDark ? 0.48 : theme.glassAmbientStrength,
              saturation: 1.0,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Center(
                  child: SizedBox(
                    width: constraints.maxWidth,
                    height: compact ? 7 : 8,
                    child: GlassProgressIndicator.linear(
                      value: progress.clamp(0.0, 1.0),
                      height: compact ? 7 : 8,
                      minWidth: 1,
                      color: fillColor,
                      backgroundColor: trackColor,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        SizedBox(height: compact ? 8 : 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!hasError && !isComplete) ...[
              GlassProgressIndicator.circular(
                useOwnLayer: true,
                size: compact ? 13 : 14,
                strokeWidth: compact ? 1.8 : 2,
                color: fillColor,
                backgroundColor: trackColor,
                settings: LiquidGlassSettings(
                  thickness: 10,
                  blur: 10,
                  glassColor: theme.isDark
                      ? const Color(0x22000000)
                      : const Color(0x50FFFFFF),
                  lightIntensity: theme.isDark ? 1.0 : 1.35,
                  ambientStrength: theme.isDark ? 0.42 : 0.3,
                  saturation: 1,
                ),
              ),
              SizedBox(width: compact ? 7 : 8),
            ],
            Flexible(
              child: Text(
                statusText,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption.copyWith(
                  color: theme.isDark
                      ? const Color(0xB3FFFFFF)
                      : const Color(0x99000000),
                  fontSize: compact ? 11.5 : 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        if (hasError && errorMessage != null) ...[
          SizedBox(height: compact ? 10 : 12),
          _ErrorCard(message: errorMessage, compact: compact),
        ],
      ],
    );
  }
}

const _trackingStepCount = 3;

/// 2x2 grid of detail cards. A single condensed row was tried here but it
/// clipped longer values (e.g. budget ranges, longer style names) — this
/// grid shows each label and value in full, including the per-style icon.
class _DetailsSummary extends StatelessWidget {
  final List<_TrackingDetail> details;
  final bool compact;

  const _DetailsSummary({required this.details, required this.compact});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final visibleDetails = details.take(4).toList();
    final hiddenCount = details.length - visibleDetails.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppSectionTitle(
          'Your picks',
          trailing: hiddenCount > 0
              ? Text(
                  '+$hiddenCount more',
                  style: AppTextStyles.caption.copyWith(
                    color: theme.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                )
              : null,
        ),
        SizedBox(height: compact ? 10 : 12),
        if (visibleDetails.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: theme.surfaceAlt,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: theme.borderLight, width: 1),
            ),
            child: Text(
              'No selected parameters available yet.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.caption.copyWith(
                color: theme.textSecondary,
                fontSize: 11.8,
              ),
            ),
          )
        else
          _DetailsGrid(details: visibleDetails, compact: compact),
      ],
    );
  }
}

class _DetailsGrid extends StatelessWidget {
  final List<_TrackingDetail> details;
  final bool compact;

  const _DetailsGrid({required this.details, required this.compact});

  @override
  Widget build(BuildContext context) {
    const spacing = 8.0;
    final rows = <Widget>[];
    for (var i = 0; i < details.length; i += 2) {
      if (rows.isNotEmpty) {
        rows.add(const SizedBox(height: spacing));
      }
      final isLastRowWithOneItem = i == details.length - 1;
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _DetailCard(detail: details[i], compact: compact),
              ),
              if (!isLastRowWithOneItem) ...[
                const SizedBox(width: spacing),
                Expanded(
                  child: _DetailCard(detail: details[i + 1], compact: compact),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}

class _DetailCard extends StatelessWidget {
  final _TrackingDetail detail;
  final bool compact;

  const _DetailCard({required this.detail, required this.compact});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final radius = compact ? 16.0 : 18.0;
    final backgroundImageAsset = detail.backgroundImageAsset;
    final hasImageBackground = backgroundImageAsset != null;
    final labelColor = hasImageBackground
        ? const Color(0xCFFFFFFF)
        : theme.textMuted;
    final valueColor = hasImageBackground ? AppColors.white : theme.textPrimary;
    final iconColor = hasImageBackground ? AppColors.white : theme.accent;
    final glassColor = hasImageBackground
        ? const Color(0x0FFFFFFF)
        : (theme.isDark ? const Color(0x26000000) : theme.glassControl);

    return Container(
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
      child: Stack(
        children: [
          // A neutral gradient backdrop behind the glass, the same for all
          // four cards, so the glass has something to refract without any
          // one card looking different from the rest. Positioned.fill so
          // it always matches the card's own size — it never drives it
          // (an unbounded image/gradient here is what overflowed before).
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Always-painted backdrop. Invisible under an opaque,
                  // full-scale image, but shows through as a themed letterbox
                  // when a per-kind zoom factor below 1.0 shrinks the image.
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [theme.surfaceAlt, theme.card],
                      ),
                    ),
                  ),
                  if (backgroundImageAsset != null)
                    Transform.scale(
                      scale: _imageScaleFor(detail.iconKind),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          image: DecorationImage(
                            image: AssetImage(backgroundImageAsset),
                            fit: BoxFit.cover,
                            alignment: _imageAlignmentFor(
                              detail.iconKind,
                              backgroundImageAsset,
                            ),
                          ),
                        ),
                        child: const DecoratedBox(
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
                      ),
                    ),
                ],
              ),
            ),
          ),
          GlassCard(
            useOwnLayer: true,
            height: compact ? 74 : 82,
            settings: LiquidGlassSettings(
              thickness: hasImageBackground ? 4 : 16,
              blur: hasImageBackground ? 0 : 14,
              glassColor: glassColor,
              lightIntensity: hasImageBackground
                  ? 1.0
                  : (theme.isDark ? 1.0 : theme.glassLightIntensity),
              ambientStrength: hasImageBackground
                  ? 0.1
                  : (theme.isDark ? 0.5 : theme.glassAmbientStrength),
              saturation: hasImageBackground
                  ? 1.1
                  : (theme.isDark ? 1.1 : 1.18),
            ),
            shape: LiquidRoundedSuperellipse(borderRadius: radius),
            padding: EdgeInsets.all(compact ? 9 : 10),
            clipBehavior: Clip.none,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    HugeIcon(
                      icon:
                          detail.customIcon ??
                          _iconForDetailKind(detail.iconKind),
                      size: compact ? 13 : 14,
                      color: iconColor,
                    ),
                    SizedBox(width: compact ? 6 : 8),
                    Expanded(
                      child: Text(
                        detail.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption.copyWith(
                          color: labelColor,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.35,
                          fontSize: compact ? 10.5 : 12.0,
                          shadows: hasImageBackground
                              ? const [
                                  Shadow(
                                    color: Color(0xE6000000),
                                    blurRadius: 1,
                                    offset: Offset(0, 0.5),
                                  ),
                                  Shadow(
                                    color: Color(0xB3000000),
                                    blurRadius: 8,
                                  ),
                                ]
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: compact ? 5 : 6),
                Text(
                  detail.value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.sectionTitle.copyWith(
                    color: valueColor,
                    height: 1.22,
                    fontSize: compact ? 12.5 : 14.0,
                    shadows: hasImageBackground
                        ? const [
                            Shadow(
                              color: Color(0xE6000000),
                              blurRadius: 1,
                              offset: Offset(0, 0.5),
                            ),
                            Shadow(color: Color(0xB3000000), blurRadius: 8),
                          ]
                        : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

List<List<dynamic>> _iconForDetailKind(SelectedDetailIconKind kind) {
  return switch (kind) {
    SelectedDetailIconKind.room => HugeIcons.strokeRoundedHome09,
    SelectedDetailIconKind.style => HugeIcons.strokeRoundedPaintBoard,
    SelectedDetailIconKind.color => HugeIcons.strokeRoundedColorPicker,
    SelectedDetailIconKind.budget => HugeIcons.strokeRoundedWallet02,
    SelectedDetailIconKind.scale => HugeIcons.strokeRoundedSofa01,
    SelectedDetailIconKind.layout => HugeIcons.strokeRoundedGridView,
    SelectedDetailIconKind.furniture => HugeIcons.strokeRoundedSofa01,
    SelectedDetailIconKind.lighting => HugeIcons.strokeRoundedLamp,
    SelectedDetailIconKind.finish => HugeIcons.strokeRoundedPaintBrush02,
    SelectedDetailIconKind.detail => HugeIcons.strokeRoundedNote,
  };
}

/// Per-image-kind vertical crop bias for [_DetailCard] backgrounds — each
/// source photo frames its subject differently, so a single shared
/// alignment doesn't suit all of them.
Alignment _imageAlignmentFor(SelectedDetailIconKind kind, String? imageAsset) {
  if (kind == SelectedDetailIconKind.scale &&
      imageAsset?.contains('refresh-card') == true) {
    return const Alignment(0, 0.06);
  }
  return switch (kind) {
    SelectedDetailIconKind.scale => const Alignment(0, 0.10),
    SelectedDetailIconKind.budget => const Alignment(0, 0.4),
    _ => Alignment.center,
  };
}

/// Header overflow button (top-right "...") replacing the old inline "Stop"
/// button — opens the same liquid-glass [GlassMenu] pattern used by
/// [RecentDesignCard]'s more button, with a single "Cancel" item. Sized and
/// styled to match [AppCloseButton]/[AppBackButton] (42px, GlassButton.custom)
/// rather than the smaller zoom-control icon buttons. The menu's only item
/// is a plain "Cancel" with no description text.
class _TrackingMoreButton extends StatelessWidget {
  static const double _size = 42;

  final Future<void> Function()? onCancelGeneration;
  final Future<void> Function()? onRetryGeneration;
  final bool hasError;
  final bool isCancelling;

  const _TrackingMoreButton({
    required this.hasError,
    required this.onRetryGeneration,
    required this.onCancelGeneration,
    required this.isCancelling,
  });

  Future<void> _openMenu(BuildContext context) async {
    final box = context.findRenderObject() as RenderBox?;
    final anchor = box == null
        ? Offset.zero
        : box.localToGlobal(Offset(box.size.width, box.size.height + 8));
    final canRetry = hasError && onRetryGeneration != null && !isCancelling;
    final canCancel = onCancelGeneration != null && !isCancelling;
    final action = await showTrackingActionsMenu(
      context,
      anchor: anchor,
      showRetry: canRetry,
      showCancel: canCancel,
    );
    switch (action) {
      case TrackingMenuAction.retry:
        unawaited(onRetryGeneration?.call());
        break;
      case TrackingMenuAction.cancel:
        unawaited(onCancelGeneration?.call());
        break;
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final enabled =
        !isCancelling &&
        ((hasError && onRetryGeneration != null) || onCancelGeneration != null);

    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: theme.shadow.withValues(alpha: theme.isDark ? 0.26 : 0.055),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: GlassButton.custom(
        width: _size,
        height: _size,
        label: 'More actions',
        enabled: enabled,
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
        onTap: enabled ? () => _openMenu(context) : () {},
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: theme.glassControlOverlay,
            border: Border.all(color: theme.glassControlBorder, width: 0.75),
          ),
          child: Center(
            child: HugeIcon(
              icon: HugeIcons.strokeRoundedMoreHorizontal,
              size: 20,
              color: theme.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Per-image-kind zoom factor for [_DetailCard] backgrounds. 1.0 leaves the
/// cover-fit image untouched; below 1.0 shrinks it slightly so more of the
/// source photo is visible, with the themed gradient showing as a letterbox.
double _imageScaleFor(SelectedDetailIconKind kind) {
  return switch (kind) {
    _ => 1.0,
  };
}

class _PreviewPlaceholder extends StatelessWidget {
  final bool compact;

  const _PreviewPlaceholder({required this.compact});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Container(
      padding: EdgeInsets.all(compact ? 18 : 22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            theme.surfaceAlt,
            Color.lerp(
                  theme.surface,
                  theme.accent,
                  theme.isDark ? 0.08 : 0.05,
                ) ??
                theme.surface,
          ],
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: compact ? 52 : 58,
            height: compact ? 52 : 58,
            decoration: BoxDecoration(
              color: theme.card.withValues(alpha: theme.isDark ? 0.6 : 0.82),
              borderRadius: BorderRadius.circular(compact ? 16 : 18),
              border: Border.all(color: theme.border, width: 1),
            ),
            child: Icon(
              CupertinoIcons.photo_on_rectangle,
              color: theme.accent,
              size: compact ? 22 : 26,
            ),
          ),
          SizedBox(height: compact ? 10 : 12),
          Text(
            'Room preview unavailable',
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionTitle.copyWith(
              color: theme.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: compact ? 6 : 8),
          Text(
            'We will still generate your design once the image input is available.',
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption.copyWith(
              color: theme.textSecondary,
              fontSize: compact ? 11.5 : 12.0,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  final String message;
  final bool compact;

  const _ErrorCard({required this.message, required this.compact});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 10 : 12),
      decoration: BoxDecoration(
        color: theme.destructiveMuted,
        borderRadius: BorderRadius.circular(compact ? 16 : 18),
        border: Border.all(
          color: theme.destructive.withValues(
            alpha: theme.isDark ? 0.72 : 0.28,
          ),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            CupertinoIcons.exclamationmark_circle_fill,
            color: theme.destructive,
            size: compact ? 16 : 18,
          ),
          SizedBox(width: compact ? 8 : 10),
          Expanded(
            child: Text(
              message,
              maxLines: compact ? 3 : 4,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.body.copyWith(
                color: theme.destructive,
                fontWeight: FontWeight.w600,
                height: 1.32,
                fontSize: compact ? 12.5 : 14.0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackingDetail {
  final String label;
  final String value;
  final SelectedDetailIconKind iconKind;
  final List<List<dynamic>>? customIcon;
  final String? backgroundImageAsset;

  const _TrackingDetail({
    required this.label,
    required this.value,
    required this.iconKind,
    this.customIcon,
    this.backgroundImageAsset,
  });
}
