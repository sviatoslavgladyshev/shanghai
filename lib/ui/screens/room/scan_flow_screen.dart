import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:hugeicons/hugeicons.dart';
import '../../widgets/misc/slide_route.dart';
import '../../../core/theme/theme.dart';
import '../../widgets/buttons/back_button.dart';
import '../../widgets/buttons/liquid_glass_cta_button.dart';
import '../../widgets/misc/action_footer.dart';
import '../../widgets/misc/screen_scaffold.dart';
import '../../widgets/misc/chip_selection.dart';
import '../../widgets/misc/grid_options.dart';
import '../../widgets/navigation/step_indicator.dart';
import '../../widgets/media/camera_view.dart';
import '../../widgets/cards/scale_image_card.dart';
import '../../widgets/cards/style_image_card.dart';
import '../../widgets/misc/badge_pro.dart';
import '../design/design_tracking_screen.dart';
import '../../../services/room_generation_orchestrator.dart';
import '../../../services/design_service.dart';
import '../../../services/model_cache_service.dart';
import '../../../services/original_room_image_cache.dart';
import '../../../services/room_service.dart';
import '../../../services/usage_service.dart';
import '../../../core/constants/design_constants.dart';
import '../../../services/scan_activity_service.dart';
import '../../../services/scan_recovery_service.dart';
import '../../../data/models/design.dart';
import '../../../data/models/furniture_item.dart';
import '../../../data/onboarding_data.dart';
import '../design/design_result_screen.dart';
import '../paywall/paywall_screen.dart';
import '../../../core/utils/utils.dart';

part 'scan_flow_content.dart';

/// Multi-step scan flow: Room Type → Budget → Style → Scale → Camera → Result
class ScanFlowScreen extends StatefulWidget {
  const ScanFlowScreen({super.key});

  @override
  State<ScanFlowScreen> createState() => _ScanFlowScreenState();
}

class _ScanFlowScreenState extends State<ScanFlowScreen>
    with WidgetsBindingObserver {
  static const double _kQuestionSwipeVelocityThreshold = 220;
  static const int _cameraStepIndex = 4;
  int _currentStep = 0;
  String? _selectedRoom;
  String? _selectedBudget;
  String? _selectedStyle;
  ScaleOfChange? _selectedScaleOfChange;
  Uint8List? _capturedImageBytes;
  bool _isSubmitting = false;
  String? _submitError;
  String _loadingMessage = 'Analyzing your room...';
  int _generationStageIndex = 0;
  String? _recoveringDesignId;
  String? _activeGenerationDesignId;
  bool _isCancellingGeneration = false;
  bool _canContinueInBackground = false;
  UsageStats? _usageStats;
  Timer? _submitErrorDismissTimer;
  final Set<String> _cancelledGenerationIds = <String>{};
  bool _portraitUiLockApplied = false;

  /// Path to the sample room image bundled in sample_data/.
  static const _sampleImageAsset = 'sample_data/test_image2.jpeg';

  static const _totalSteps = 5;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_lockUiOrientationToPortrait());
    _usageStats = UsageService.cachedStats;
    UsageService.notifier.addListener(_onUsageUpdated);
    unawaited(_refreshUsageAccess());
    ScanRecoveryService.notifier.addListener(_handleRecoveryStateChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _applyRecoveryState(_recoveryStateForUi());
    });
  }

  void _onUsageUpdated() {
    final stats = UsageService.cachedStats;
    if (!mounted || stats == null || identical(stats, _usageStats)) return;
    setState(() {
      _usageStats = stats;
      if (!stats.canReimagine &&
          _selectedScaleOfChange == ScaleOfChange.reimagine) {
        _selectedScaleOfChange = ScaleOfChange.refresh;
      }
    });
  }

  Future<void> _refreshUsageAccess() async {
    try {
      final stats = await UsageService.fetchUsageStats();
      if (!mounted || stats == null) return;
      setState(() {
        _usageStats = stats;
        if (!stats.canReimagine &&
            _selectedScaleOfChange == ScaleOfChange.reimagine) {
          _selectedScaleOfChange = ScaleOfChange.refresh;
        }
      });
    } catch (_) {
      // The backend remains authoritative if local access refresh fails.
    }
  }

  @override
  void dispose() {
    _submitErrorDismissTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_restoreUiOrientations());
    UsageService.notifier.removeListener(_onUsageUpdated);
    ScanRecoveryService.notifier.removeListener(_handleRecoveryStateChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    debugPrint(
      '[NetworkTrace] ${DateTime.now().toIso8601String()} '
      'component=ScanFlow event=lifecycle state=${state.name} '
      'step=$_currentStep isSubmitting=$_isSubmitting '
      'activeDesignId=$_activeGenerationDesignId '
      'recoveringDesignId=$_recoveringDesignId '
      'hasCapturedImage=${_capturedImageBytes != null}',
    );
    if (state == AppLifecycleState.resumed) {
      unawaited(_lockUiOrientationToPortrait());
    }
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

  bool get _canProceed {
    switch (_currentStep) {
      case 0:
        return _selectedRoom != null;
      case 1:
        return _selectedBudget != null;
      case 2:
        return _selectedStyle != null;
      case 3:
        return _selectedScaleOfChange != null;
      case 4:
        return true; // Camera step - handled by capture
      default:
        return false;
    }
  }

  void _nextStep() {
    if (_currentStep < _totalSteps - 1) {
      setState(() {
        _currentStep++;
      });
    }
  }

  void _prevStep() {
    if (_currentStep <= 0) return;
    setState(() {
      _currentStep--;
    });
  }

  void _handleBackNavigation() {
    if (_isSubmitting) return;
    if (_currentStep == 0) {
      _goHome();
      return;
    }
    _prevStep();
  }

  void _goHome() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _onQuestionSwipeEnd(DragEndDetails details) {
    if (_isSubmitting || _currentStep >= _cameraStepIndex) return;
    final vx = details.velocity.pixelsPerSecond.dx;
    if (vx <= -_kQuestionSwipeVelocityThreshold) {
      if (_canProceed) {
        HapticFeedback.mediumImpact();
        _nextStep();
      } else {
        HapticFeedback.selectionClick();
      }
      return;
    }
    if (vx >= _kQuestionSwipeVelocityThreshold && _currentStep > 0) {
      HapticFeedback.lightImpact();
      _prevStep();
    }
  }

  int? _budgetToAnalyzeMax(String? label) =>
      BudgetUtils.labelToAnalyzeMaxBudget(label);

  String _buildSearchQuery() {
    final parts = <String>[?_selectedRoom, ?_selectedStyle];
    return parts.join(' ').trim().toLowerCase();
  }

  Map<String, Object?> _selectedParametersMap() {
    return {
      'Room': _selectedRoom,
      'Budget': _selectedBudget,
      'Style': _selectedStyle,
      'Change level': _selectedScaleLabel,
    };
  }

  String _createPendingDesignId() {
    final random = Random.secure().nextInt(1 << 32);
    return 'scan_${DateTime.now().microsecondsSinceEpoch}_${random.toRadixString(16)}';
  }

  bool _isGenerationCancelled(String designId) {
    return _cancelledGenerationIds.contains(designId);
  }

  int get _requestedConceptCount =>
      (_selectedScaleOfChange ?? ScaleOfChange.refresh).usesFullyMode ? 3 : 1;

  String get _designLoadingLabel => _requestedConceptCount == 1
      ? 'Creating your room design...'
      : 'Generating $_requestedConceptCount room concepts...';

  String get _designReadyLabel => _requestedConceptCount == 1
      ? 'Design ready. Opening results...'
      : '$_requestedConceptCount concepts ready. Choose one for 3D.';

  String? get _selectedScaleLabel {
    final selected = _selectedScaleOfChange;
    if (selected == null) return null;
    for (final option in scaleOfChangeOptions) {
      if (option.value == selected) return option.label;
    }
    return selected.name;
  }

  bool get _canUseReimagine => _usageStats?.canReimagine == true;

  bool _isScaleOptionLocked(ScaleOfChange option) {
    return option == ScaleOfChange.reimagine &&
        _usageStats != null &&
        !_canUseReimagine;
  }

  Future<void> _openProFeaturePaywall() {
    return _openPaywall(reason: PaywallReason.proFeature);
  }

  Future<void> _onCameraCapture([Uint8List? imageBytes]) async {
    if (_isSubmitting) return;
    final designId = _createPendingDesignId();
    _cancelledGenerationIds.remove(designId);
    setState(() {
      _activeGenerationDesignId = designId;
      _capturedImageBytes = imageBytes;
      _isSubmitting = true;
      _isCancellingGeneration = false;
      _canContinueInBackground = false;
      _clearSubmitErrorValue();
      _loadingMessage = _designLoadingLabel;
      _generationStageIndex = 1;
    });
    await ScanRecoveryService.startPendingJob(
      designId: designId,
      selectedParameters: _selectedParametersMap(),
      message: _designLoadingLabel,
      generationStageIndex: 1,
      progress: 0.08,
    );
    if (imageBytes != null) {
      unawaited(OriginalRoomImageCache.save(designId, imageBytes));
    }

    RoomGenerationSession? generationSession;
    try {
      // Use captured image bytes or fall back to the bundled sample image.
      final String imageBase64;
      if (imageBytes != null) {
        imageBase64 = base64Encode(imageBytes);
      } else {
        final assetBytes = await rootBundle.load(_sampleImageAsset);
        imageBase64 = base64Encode(
          assetBytes.buffer.asUint8List(
            assetBytes.offsetInBytes,
            assetBytes.lengthInBytes,
          ),
        );
      }

      generationSession =
          await RoomGenerationOrchestrator.startChainedGeneration(
            RoomGenerationRequest(
              designId: designId,
              roomImageBase64: imageBase64,
              roomType: _selectedRoom,
              style: _selectedStyle,
              budget: _budgetToAnalyzeMax(_selectedBudget),
              scaleOfChange:
                  _isScaleOptionLocked(
                    _selectedScaleOfChange ?? ScaleOfChange.refresh,
                  )
                  ? ScaleOfChange.refresh
                  : (_selectedScaleOfChange ?? ScaleOfChange.refresh),
              searchQuery: _buildSearchQuery(),
              productLimit: 10,
            ),
            onSubmissionAccepted: (acceptance) {
              final acceptedDesignId = acceptance.designId.trim();
              _activeGenerationDesignId = acceptedDesignId;
              unawaited(
                ScanRecoveryService.markPendingJobAccepted(
                  submittingDesignId: designId,
                  acceptedDesignId: acceptedDesignId,
                  jobId: acceptance.jobId,
                  message:
                      acceptance.generationStatus?.trim().toLowerCase() ==
                          'queued'
                      ? 'Your design request was accepted and queued.'
                      : 'Your design request was accepted.',
                ),
              );
            },
            onProgress: (msg) {
              if (_isGenerationCancelled(designId)) return;
              final parsedProgress = ScanActivityService.progressFromMessage(
                msg,
              );
              unawaited(
                ScanRecoveryService.updatePendingJob(
                  designId: designId,
                  message: msg,
                  progress: parsedProgress,
                ),
              );
              if (mounted) setState(() => _loadingMessage = msg);
            },
            onStageChanged: (stage) {
              if (_isGenerationCancelled(designId)) return;
              unawaited(
                ScanRecoveryService.updatePendingJob(
                  designId: designId,
                  generationStageIndex: switch (stage) {
                    RoomGenerationStage.generating2D => 1,
                    RoomGenerationStage.generating3DBackground => 2,
                    RoomGenerationStage.generated2D ||
                    RoomGenerationStage.done3D => 3,
                    RoomGenerationStage.failed2D ||
                    RoomGenerationStage.failed3DNonBlocking ||
                    RoomGenerationStage.idle => null,
                  },
                  message: switch (stage) {
                    RoomGenerationStage.generating2D => _designLoadingLabel,
                    RoomGenerationStage.generated2D => _designReadyLabel,
                    RoomGenerationStage.generating3DBackground =>
                      'Generating 3D spatial view...',
                    RoomGenerationStage.done3D => 'Design is ready.',
                    RoomGenerationStage.failed2D ||
                    RoomGenerationStage.failed3DNonBlocking ||
                    RoomGenerationStage.idle => null,
                  },
                ),
              );
              if (!mounted) return;
              setState(() {
                switch (stage) {
                  case RoomGenerationStage.generating2D:
                    _generationStageIndex = 1;
                    _loadingMessage = _designLoadingLabel;
                    break;
                  case RoomGenerationStage.generated2D:
                    _generationStageIndex = 3;
                    _loadingMessage = _designReadyLabel;
                    break;
                  case RoomGenerationStage.generating3DBackground:
                    _generationStageIndex = 2;
                    _loadingMessage = 'Generating 3D spatial view...';
                    break;
                  case RoomGenerationStage.done3D:
                    _generationStageIndex = 3;
                    _loadingMessage = 'Design is ready.';
                    break;
                  case RoomGenerationStage.failed2D:
                  case RoomGenerationStage.failed3DNonBlocking:
                  case RoomGenerationStage.idle:
                    break;
                }
              });
            },
          );

      if (_isGenerationCancelled(designId)) {
        return;
      }

      _activeGenerationDesignId = generationSession.designId?.trim();
      await ScanRecoveryService.updatePendingJob(
        designId: generationSession.designId ?? designId,
        jobId: generationSession.jobId,
        backendAccepted: true,
      );
      unawaited(_warmUpModelIfPresent(generationSession.modelUrl));
    } catch (error, stackTrace) {
      if (_isGenerationCancelled(designId)) {
        return;
      }
      debugPrint('[ScanFlow] ERROR: $error\n$stackTrace');
      if (_shouldOpenPaywall(error)) {
        if (mounted) {
          setState(() => _isSubmitting = false);
        }
        // The server rejected the request outright (quota/plan gate) before
        // any design or job was created — nothing is actually generating in
        // the background, so the local pending pointer must be cleared here.
        // Otherwise it lingers as a ghost "processing" entry that reopens
        // the tracking screen on the next app resume and sits there forever.
        await ScanRecoveryService.failPendingJob(
          designId: _activeRecoveryDesignId(designId),
          reason: 'Blocked by usage limit.',
          retainTerminalState: false,
        );
        await _openPaywall(
          reason: _paywallReasonForError(error),
          replaceScanFlow: true,
        );
        return;
      }
      if (_isTransientNetworkFailure(error)) {
        final recoveryDesignId = _activeRecoveryDesignId(designId);
        final recoveryState =
            ScanRecoveryService.stateForDesign(recoveryDesignId) ??
            ScanRecoveryService.stateForDesign(designId);
        final wasAccepted =
            recoveryState?.backendAccepted == true ||
            recoveryDesignId != designId;
        final message = wasAccepted
            ? 'Connection dropped, but your design is still processing in the background.'
            : 'Checking whether your scan reached the server...';

        await ScanRecoveryService.updatePendingJob(
          designId: recoveryDesignId,
          message: message,
          progress: wasAccepted ? 0.6 : 0.18,
          backendAccepted: wasAccepted ? true : null,
        );
        unawaited(
          ScanRecoveryService.forceSynchronize(designId: recoveryDesignId),
        );

        final nextState =
            ScanRecoveryService.stateForDesign(recoveryDesignId) ??
            ScanRecoveryService.stateForDesign(designId);
        if (!mounted) return;
        if (nextState != null && nextState.isPending) {
          _applyRecoveryState(nextState);
          return;
        }

        _setSubmitErrorValue(RoomService.userFacingErrorMessage(error));
      } else if (_isRecoverableAnalyzeFailure(error)) {
        await ScanRecoveryService.updatePendingJob(
          designId: designId,
          message: 'Connection dropped. Checking backend status...',
          progress: 0.6,
        );
        final recoveredDesign = await ScanRecoveryService.forceSynchronize(
          designId: designId,
        );
        if (recoveredDesign != null) {
          unawaited(_warmUpModelIfPresent(recoveredDesign.modelUrl));
          if (!mounted) return;
          setState(() => _isSubmitting = false);
          _openRecoveredDesign(recoveredDesign);
          return;
        }
        final recoveredState = ScanRecoveryService.stateForDesign(designId);
        if (recoveredState?.isPending == true) {
          if (!mounted) return;
          _applyRecoveryState(recoveredState!);
          return;
        }
      }

      _setSubmitErrorValue(
        RoomService.userFacingErrorMessage(
          error,
          afterRecoveryAttempt: _isRecoverableAnalyzeFailure(error),
        ),
      );
      await ScanRecoveryService.failPendingJob(
        designId: designId,
        reason: _submitError ?? 'Generation failed',
        retainTerminalState: false,
      );
    }

    if (_isGenerationCancelled(designId)) {
      return;
    }

    if (mounted) {
      setState(() => _isSubmitting = false);
    }

    // If the API failed, stay on camera step so the user can retry.
    if (_submitError != null) return;

    // Use the service-layer helpers to extract structured data.
    if (generationSession == null) {
      _setSubmitErrorValue(_submitError ?? 'Unknown generation error');
      return;
    }

    final session = generationSession;
    final furniture = session.furniture;
    final modelUrl = session.modelUrl;
    final thumbnailUrl = session.thumbnailUrl;

    // Precache images before navigating so they appear instantly. Only
    // meaningful while this screen is still around to navigate from.
    if (mounted) {
      await DesignService.precacheDesignImages(
        context,
        thumbnailUrl: thumbnailUrl,
        furniture: furniture,
        maxFurnitureImages: 4,
        conceptImageUrls: session.generatedConcepts
            .map((concept) => concept.generatedImage)
            .toList(),
      );
    }
    if (!mounted) return;
    // Must run even after the user has continued in the background and this
    // screen is gone — otherwise the Home screen's tracking card and the
    // native Live Activity stay stuck on the last in-progress stage forever,
    // since nothing else ever marks this job complete.
    await ScanRecoveryService.completePendingJob(
      designId: session.designId ?? designId,
      message: _designReadyLabel,
      retainTerminalState: false,
    );

    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      SlideRoute(
        page: DesignResultScreen(
          designId: session.designId,
          roomType: _selectedRoom!,
          budget: _selectedBudget!,
          style: _selectedStyle!,
          scaleOfChange: (_selectedScaleOfChange ?? ScaleOfChange.refresh).name,
          furniture: furniture,
          modelUrl: modelUrl,
          thumbnailUrl: thumbnailUrl,
          generatedConcepts: session.generatedConcepts,
          threeDStatus: session.threeDStatus,
          isNewDesign: true,
        ),
      ),
    );
  }

  Future<void> _cancelActiveGeneration() async {
    if (_isCancellingGeneration) return;
    final designId = _activeGenerationDesignId?.trim();
    if (designId == null || designId.isEmpty) {
      return;
    }

    setState(() {
      _isCancellingGeneration = true;
      _clearSubmitErrorValue();
    });
    _cancelledGenerationIds.add(designId);

    try {
      await ScanRecoveryService.cancelPendingJob(designId: designId);
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _isCancellingGeneration = false;
        _canContinueInBackground = false;
        _clearSubmitErrorValue();
        _loadingMessage = _designLoadingLabel;
        _generationStageIndex = 0;
      });
    } catch (_) {
      _cancelledGenerationIds.remove(designId);
      if (!mounted) return;
      setState(() {
        _isCancellingGeneration = false;
        _setSubmitErrorValue('Couldn\'t cancel right now. Please try again.');
      });
    }
  }

  bool _isRecoverableAnalyzeFailure(Object error) {
    if (_isTransientNetworkFailure(error)) return false;
    if (error is ApiException) {
      final statusCode = error.statusCode;
      if (statusCode != null && statusCode >= 400 && statusCode < 500) {
        return statusCode == 408 || statusCode == 429;
      }
    }
    return RoomService.isRetriable3DError(error);
  }

  String _activeRecoveryDesignId(String fallbackDesignId) {
    final active = _activeGenerationDesignId?.trim();
    return active == null || active.isEmpty ? fallbackDesignId : active;
  }

  void _dismissSubmitError() {
    if (_submitError == null || !mounted) return;
    setState(_clearSubmitErrorValue);
  }

  void _clearSubmitErrorValue() {
    _submitErrorDismissTimer?.cancel();
    _submitErrorDismissTimer = null;
    _submitError = null;
  }

  void _setSubmitErrorValue(String message) {
    _submitErrorDismissTimer?.cancel();
    _submitError = message;
    _submitErrorDismissTimer = Timer(const Duration(seconds: 10), () {
      if (!mounted || _submitError != message) return;
      setState(_clearSubmitErrorValue);
    });
  }

  bool _isTransientNetworkFailure(Object error) {
    if (error is FirebaseAuthException &&
        error.code.trim().toLowerCase() == 'network-request-failed') {
      return true;
    }
    return RoomService.isTransientNetworkError(error) ||
        DesignService.isTransientNetworkError(error);
  }

  bool _shouldOpenPaywall(Object error) {
    return error is ApiException &&
        (error.statusCode == 402 || error.code == 'PRO_REQUIRED');
  }

  PaywallReason _paywallReasonForError(Object error) {
    if (error is ApiException) {
      if (error.code == 'PRO_REQUIRED') return PaywallReason.proFeature;
      if (error.code == 'MONTHLY_QUOTA_EXHAUSTED') {
        return PaywallReason.monthlyLimitReached;
      }
      if (error.code == 'PAYWALL_REQUIRED') {
        return PaywallReason.freeLimitReached;
      }
    }
    return PaywallReason.freeLimitReached;
  }

  // [replaceScanFlow] is used when the limit was hit by a real submission
  // (server rejected with a quota error): the gated action (camera capture)
  // must not still be live underneath, or back-navigation out of the
  // paywall would land the user on a fully usable, unlocked scan flow.
  Future<void> _openPaywall({
    PaywallReason reason = PaywallReason.freeLimitReached,
    bool replaceScanFlow = false,
  }) async {
    final route = PaywallRoute(
      // Use the builder's own context, not the enclosing scan flow screen's:
      // when replaceScanFlow is true this route replaces (and disposes) that
      // screen the moment it's pushed, so by the time onComplete actually
      // fires later (the user tapping back/close on the paywall) the outer
      // context is already defunct and Navigator.of(context) throws.
      builder: (paywallContext) => PaywallScreen(
        reason: reason,
        onComplete: () => Navigator.of(paywallContext).pop(),
      ),
    );
    if (replaceScanFlow) {
      await Navigator.of(context).pushReplacement(route);
      return;
    }
    await Navigator.of(context).push(route);
    unawaited(_refreshUsageAccess());
  }

  void _handleRecoveryStateChanged() {
    if (!mounted) return;
    _applyRecoveryState(_recoveryStateForUi());
  }

  void _applyRecoveryState(ScanRecoveryState state) {
    if (state.isPending) {
      final restoredRoom = state.selectedParameters['Room']?.toString();
      final restoredBudget = state.selectedParameters['Budget']?.toString();
      final restoredStyle = state.selectedParameters['Style']?.toString();
      final restoredScale = state.selectedParameters['Change level']
          ?.toString();

      setState(() {
        _activeGenerationDesignId = state.designId;
        _currentStep = _cameraStepIndex;
        _selectedRoom ??= restoredRoom;
        _selectedBudget ??= restoredBudget;
        _selectedStyle ??= restoredStyle;
        _selectedScaleOfChange ??= _scaleOfChangeFromLabel(restoredScale);
        _isSubmitting = true;
        _clearSubmitErrorValue();
        _canContinueInBackground = state.canContinueInBackground;
        _loadingMessage = state.message.isEmpty
            ? _designLoadingLabel
            : state.message;
        _generationStageIndex = state.generationStageIndex;
      });
      return;
    }

    if (state.isFailed && _isSubmitting) {
      setState(() {
        _isSubmitting = false;
        _canContinueInBackground = false;
        _setSubmitErrorValue(state.errorMessage ?? state.message);
      });
      return;
    }

    if (state.isCompleted) {
      unawaited(_openRecoveredDesignById(state.designId));
    }
  }

  ScaleOfChange? _scaleOfChangeFromLabel(String? label) {
    final normalized = label?.trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) return null;
    for (final option in scaleOfChangeOptions) {
      if (option.label.trim().toLowerCase() == normalized) {
        return option.value;
      }
    }
    return null;
  }

  Future<void> _openRecoveredDesignById(String? designId) async {
    final trimmedId = designId?.trim();
    if (trimmedId == null || trimmedId.isEmpty) return;
    if (_recoveringDesignId == trimmedId) return;
    _recoveringDesignId = trimmedId;
    try {
      final design = await DesignService.getAuthoritativeDesign(trimmedId);
      if (!mounted || design == null) return;
      await ScanRecoveryService.clearTerminalState(designId: trimmedId);
      _openRecoveredDesign(design);
    } finally {
      _recoveringDesignId = null;
    }
  }

  Future<void> _openRecoveredDesign(Design design) async {
    unawaited(ScanRecoveryService.clearTerminalState(designId: design.id));
    final furniture = design.furniture
        .map(
          (item) => FurnitureItem(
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
          ),
        )
        .toList();

    final generatedConcepts = _recoveredConceptsFromDesign(design, furniture);

    await DesignService.precacheDesignImages(
      context,
      thumbnailUrl: design.thumbnailUrl,
      furniture: furniture,
      maxFurnitureImages: 4,
      conceptImageUrls: generatedConcepts
          .map((concept) => concept.generatedImage)
          .toList(),
    );
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      FadeRoute(
        builder: (_) => DesignResultScreen(
          designId: design.id,
          initialDesign: design,
          roomType: design.roomType,
          budget: design.budget,
          style: design.style,
          scaleOfChange: design.scaleOfChange,
          furniture: furniture,
          modelUrl: design.modelUrl,
          thumbnailUrl: design.thumbnailUrl,
          generatedConcepts: generatedConcepts,
          threeDStatus: design.threeDStatus,
          threeDError: design.threeDLastError,
          threeDSourceImage: design.threeDSourceImage,
          isNewDesign: true,
        ),
      ),
    );
  }

  List<GeneratedRoomConcept> _recoveredConceptsFromDesign(
    Design design,
    List<FurnitureItem> furniture,
  ) {
    if (design.generatedConceptsData.isNotEmpty) {
      final persistedConcepts = RoomService.parseGeneratedConcepts({
        'generatedConcepts': design.generatedConceptsData,
      });
      if (persistedConcepts.isNotEmpty) {
        return persistedConcepts;
      }
    }

    JsonMap? decodeRawJson(String? raw) {
      final normalized = raw?.trim();
      if (normalized == null || normalized.isEmpty) return null;
      try {
        final decoded = jsonDecode(normalized);
        if (decoded is Map) {
          return Map<String, dynamic>.from(decoded);
        }
      } catch (_) {
        // Ignore non-JSON persisted fields and fall back below.
      }
      return null;
    }

    final rawCandidates = [
      decodeRawJson(design.analysisResult),
      decodeRawJson(design.summary),
    ];
    for (final candidate in rawCandidates) {
      if (candidate == null) continue;
      final concepts = RoomService.parseGeneratedConcepts(candidate);
      if (concepts.isNotEmpty) {
        return concepts;
      }
    }

    final image = design.thumbnailUrl?.trim();
    if ((image ?? '').isEmpty && furniture.isEmpty) {
      return const [];
    }

    return [
      GeneratedRoomConcept(
        index: 1,
        generatedImage: image,
        furniture: furniture,
      ),
    ];
  }

  Future<void> _warmUpModelIfPresent(String? modelUrl) async {
    if (modelUrl == null || modelUrl.isEmpty) return;
    await ModelCacheService.warmUp(modelUrl);
  }

  String get _stepTitle {
    switch (_currentStep) {
      case 0:
        return 'Select Room Type';
      case 1:
        return 'Set Your Budget';
      case 2:
        return 'Choose a Style';
      case 3:
        return 'Scale of Change';
      case 4:
        return 'Scan Your Room';
      default:
        return '';
    }
  }

  String get _stepSubtitle {
    switch (_currentStep) {
      case 0:
        return 'What room would you like to redesign?';
      case 1:
        return 'How much are you looking to spend?';
      case 2:
        return 'What aesthetic speaks to you?';
      case 3:
        return 'How much transformation do you want?';
      case 4:
        return 'Point your camera at the room and capture';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final metrics = _ScanFlowLayoutMetrics.fromSize(MediaQuery.sizeOf(context));
    final isCameraStep = _currentStep == _cameraStepIndex;

    return PopScope(
      canPop: !_isSubmitting && _currentStep == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleBackNavigation();
      },
      child: ScreenScaffold(
        bodyColor: theme.background,
        statusBarColor: theme.background,
        bottomSafeAreaColor: theme.background,
        includeTopSafeArea: !isCameraStep,
        includeBottomSafeArea: false,
        footer: isCameraStep
            ? null
            : _ScanFlowFooter(
                canGoBack: !_isSubmitting,
                canProceed: _canProceed,
                onBack: _handleBackNavigation,
                onContinue: _nextStep,
              ),
        children: [
          Expanded(
            child: isCameraStep
                ? _buildCameraStep()
                : GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onHorizontalDragEnd: _onQuestionSwipeEnd,
                    child: _ScanFlowQuestionShell(
                      metrics: metrics,
                      currentStep: _currentStep,
                      totalSteps: _totalSteps,
                      title: _stepTitle,
                      subtitle: _stepSubtitle,
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey(_currentStep),
                        tween: Tween<double>(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        child: _buildSelectionStep(),
                        builder: (context, value, child) => Transform.translate(
                          offset: Offset((1 - value) * 14, 0),
                          child: child,
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  void _quitCreatingScreen() {
    final designId = _activeGenerationDesignId?.trim();
    if (designId != null && designId.isNotEmpty) {
      unawaited(
        ScanRecoveryService.updatePendingJob(
          designId: designId,
          message: 'Generation continues in background...',
        ),
      );
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _retryActiveGeneration() async {
    if (_isSubmitting) return;
    if (_capturedImageBytes != null) {
      await _onCameraCapture(_capturedImageBytes);
      return;
    }
    await _onCameraCapture();
  }

  Widget _buildSelectionStep() {
    return switch (_currentStep) {
      0 => _buildRoomSelection(),
      1 => _buildBudgetSelection(),
      2 => _buildStyleSelection(),
      3 => _buildScaleOfChangeSelection(),
      _ => const SizedBox(),
    };
  }

  Widget _buildCameraStep() {
    return _ScanCameraStep(
      isSubmitting: _isSubmitting,
      loadingMessage: _loadingMessage,
      generationStageIndex: _generationStageIndex,
      submitError: _submitError,
      originalImageBytes: _capturedImageBytes,
      selectedParameters: _selectedParametersMap(),
      onClose: _goHome,
      onContinueInBackground: _quitCreatingScreen,
      onRetryGeneration: _retryActiveGeneration,
      onCancelGeneration: _cancelActiveGeneration,
      isCancellingGeneration: _isCancellingGeneration,
      showContinueInBackground: _canContinueInBackground,
      onDismissError: _dismissSubmitError,
      onCapture: (bytes) async => _onCameraCapture(bytes),
      onCaptureMock: () async => _onCameraCapture(),
    );
  }

  ScanRecoveryState _recoveryStateForUi() {
    final targeted = ScanRecoveryService.stateForDesign(
      _activeGenerationDesignId,
    );
    return targeted ?? ScanRecoveryService.currentState;
  }

  Widget _buildRoomSelection() {
    final theme = context.appTheme;
    return SingleChildScrollView(
      child: OptionGrid(
        crossAxisCount: _questionGridColumns(context),
        children: roomOptions.map((room) {
          final image = room.image;
          if (image != null && image.isNotEmpty) {
            return ImageCard(
              imageAssetPath: image,
              label: room.label,
              isSelected: _selectedRoom == room.label,
              onTap: () => setState(() => _selectedRoom = room.label),
            );
          }

          return SelectionChip(
            label: room.label,
            icon: HugeIcon(
              icon: room.icon!,
              size: 28,
              color: _selectedRoom == room.label
                  ? theme.background
                  : theme.primary,
            ),
            isSelected: _selectedRoom == room.label,
            onTap: () => setState(() => _selectedRoom = room.label),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildBudgetSelection() {
    return SingleChildScrollView(
      child: OptionGrid(
        crossAxisCount: _questionGridColumns(context),
        children: budgetOptions.map((budget) {
          return ImageCard(
            imageAssetPath: budget.image!,
            imageScale: 1.32,
            imageAlignment: Alignment.bottomCenter,
            aspectRatio: 1.08,
            label: budget.label,
            isSelected: _selectedBudget == budget.label,
            onTap: () => setState(() => _selectedBudget = budget.label),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildStyleSelection() {
    return SingleChildScrollView(
      child: OptionGrid(
        crossAxisCount: _styleGridColumns(context),
        spacing: AppDimens.gapS,
        children: interiorStyles.map((style) {
          return ImageCard(
            imageAssetPath: style.image!,
            imageFit: BoxFit.contain,
            imageScale: 1.18,
            aspectRatio: 1.12,
            label: style.label,
            isSelected: _selectedStyle == style.label,
            onTap: () => setState(() => _selectedStyle = style.label),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildScaleOfChangeSelection() {
    return SingleChildScrollView(
      child: OptionGrid(
        crossAxisCount: 1,
        children: scaleOfChangeOptions.map((option) {
          final isLocked = _isScaleOptionLocked(option.value);
          final isSelected = _selectedScaleOfChange == option.value;
          return Stack(
            children: [
              ScaleImageCard(
                imageAssetPath: option.image,
                label: option.label,
                subtitle: option.subtitle,
                isSelected: isSelected,
                onTap: isLocked
                    ? _openProFeaturePaywall
                    : () =>
                          setState(() => _selectedScaleOfChange = option.value),
              ),
              if (isLocked)
                Positioned(top: 10, right: 10, child: ProBadge(fontSize: 11)),
            ],
          );
        }).toList(),
      ),
    );
  }

  int _questionGridColumns(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= 860) return 3;
    if (width < 360) return 1;
    return 2;
  }

  int _styleGridColumns(BuildContext context) {
    return 2;
  }
}
