import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import '../../../core/constants/design_constants.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/status_bar.dart';
import '../../../core/utils/utils.dart';
import '../../../data/models/design.dart';
import '../../../data/models/furniture_item.dart';
import '../../../data/onboarding_data.dart';
import '../../../services/design_service.dart';
import '../../../services/model_cache_service.dart';
import '../../../services/auth_service.dart';
import '../../../services/onboarding_progress_service.dart';
import '../../../services/original_room_image_cache.dart';
import '../../../services/room_generation_orchestrator.dart';
import '../../../services/room_service.dart';
import '../../../services/scan_recovery_service.dart';
import '../../widgets/grids/dynamic_grid.dart';
import '../../widgets/cards/option_card.dart';
import '../../widgets/cards/palette_card.dart';
import '../../widgets/cards/scale_image_card.dart';
import '../../widgets/cards/style_image_card.dart';
import '../../widgets/media/camera_view.dart';
import '../../widgets/buttons/back_button.dart';
import '../../widgets/buttons/liquid_glass_cta_button.dart';
import '../../widgets/misc/action_footer.dart';
import '../../widgets/misc/header_app.dart';
import '../../widgets/misc/screen_scaffold.dart';
import '../../widgets/misc/slide_route.dart';
import '../../widgets/misc/slider_satisfaction.dart';
import '../../widgets/misc/badge_pro.dart';
import '../design/design_tracking_screen.dart';
import '../design/design_result_screen.dart';
import '../auth/auth_welcome_screen.dart';
import '../auth/auth_required_prompt.dart';
import '../paywall/paywall_screen.dart';
import 'onboarding_comparison_screen.dart';
import 'onboarding_scan_setup_screen.dart';
import 'onboarding_social_proof_screen.dart';

part 'post_signup_onboarding_flow_content.dart';

// ── Phase enum ──────────────────────────────────────────────────────────────

enum _Phase {
  welcomeIntro,
  intro,
  scan,
  questionnaire,
  socialProof,
  comparison,
  processing,
  results,
  welcome,
}

// ── Screen ──────────────────────────────────────────────────────────────────
class PostSignupOnboardingFlowScreen extends StatefulWidget {
  final VoidCallback onComplete;

  /// Dev-preview only: jumps straight to a given phase instead of restoring
  /// real progress. Must match a [_Phase] name (e.g. 'questionnaire',
  /// 'socialProof', 'comparison', 'processing', 'welcome'). Leave null for
  /// normal app behavior.
  final String? debugInitialPhase;

  /// Dev-preview only: when [debugInitialPhase] is 'questionnaire', selects
  /// which question (0-based) to land on.
  final int? debugInitialQuestionStep;

  const PostSignupOnboardingFlowScreen({
    super.key,
    required this.onComplete,
    this.debugInitialPhase,
    this.debugInitialQuestionStep,
  });

  @override
  State<PostSignupOnboardingFlowScreen> createState() =>
      _PostSignupOnboardingFlowScreenState();
}

class _PostSignupOnboardingFlowScreenState
    extends State<PostSignupOnboardingFlowScreen> {
  // ── Phase & questionnaire step state ──────────────────────────────────────
  _Phase _phase = _Phase.welcomeIntro;
  int _questionStep = 0;

  // ── Questionnaire selections ──────────────────────────────────────────────
  String? _selectedOrganizeStyle;
  String? _selectedRoom;
  String? _selectedBudget;
  String? _selectedGoal;
  ScaleOfChange? _selectedScaleOfChange = ScaleOfChange.reimagine;
  final Set<String> _selectedStyles = {};
  String? _selectedPalette;
  final Set<String> _selectedPriorities = {};
  final Set<String> _selectedShops = {};
  double _satisfactionRating = 3.0;

  bool _restoringProgress = true;
  // Guards against pushing DesignResultScreen twice for the same generation:
  // the orchestrator's own success callback and ScanRecoveryService's
  // notifier (which that same success path also updates) can both observe
  // "generation completed" and each independently call _navigateToResults.
  bool _hasNavigatedToResults = false;
  @override
  void initState() {
    super.initState();
    ScanRecoveryService.notifier.addListener(_handleRecoveryStateChanged);
    if (widget.debugInitialPhase != null) {
      _applyDebugInitialState();
    } else {
      _restoreProgress();
    }
  }

  /// Dev-preview only: seeds mock selections and jumps to
  /// [PostSignupOnboardingFlowScreen.debugInitialPhase] instead of restoring
  /// real progress from disk/network.
  void _applyDebugInitialState() {
    _phase = _parsePhase(widget.debugInitialPhase) ?? _Phase.intro;
    _questionStep = (widget.debugInitialQuestionStep ?? 0).clamp(
      0,
      onboardingQuestions.length - 1,
    );
    _selectedRoom = 'Living Room';
    _selectedBudget = '\$1k - \$5k';
    _selectedStyles.add('Scandinavian');
    _selectedScaleOfChange = ScaleOfChange.reimagine;
    _selectedOrganizeStyle = organizeOptions.first.value;
    _selectedPalette = colorPalettes.first.label;
    _selectedPriorities.add(priorityOptions.first.value);
    _selectedGoal = goalOptions.first.value;
    _restoringProgress = false;
  }

  @override
  void dispose() {
    _submissionRestoreTimer?.cancel();
    ScanRecoveryService.notifier.removeListener(_handleRecoveryStateChanged);
    super.dispose();
  }

  bool _isScaleOptionLocked(ScaleOfChange option) => false;

  Future<void> _openProFeaturePaywall() async {
    await Navigator.of(context).push(
      PaywallRoute(
        builder: (_) => PaywallScreen(
          reason: PaywallReason.proFeature,
          showCloseButton: false,
          onComplete: () {
            if (!mounted) return;
            Navigator.of(context).pop();
          },
        ),
      ),
    );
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

  // Uses pushReplacement: this fires after a real submission was rejected
  // for hitting the usage limit, so the in-flight onboarding flow underneath
  // (which would otherwise still have a re-triggerable "Continue" /
  // capture action) must not survive behind the paywall — otherwise
  // back-navigation out of the paywall re-arms it and bypasses the limit.
  Future<void> _openPaywallForError(Object error) async {
    await Navigator.of(context).pushReplacement(
      PaywallRoute(
        builder: (_) => PaywallScreen(
          reason: _paywallReasonForError(error),
          showCloseButton: false,
          onComplete: () {
            if (!mounted) return;
            Navigator.of(context).pop();
          },
        ),
      ),
    );
  }

  @override
  void setState(VoidCallback fn) {
    if (!mounted) return;
    super.setState(fn);
    _persistProgressIfNeeded();
  }

  // ── Scan / API state ──────────────────────────────────────────────────────
  bool _isProcessing = false;
  bool _apiFinished = false;
  String? _processError;
  String _loadingMessage = 'Analysing your room…';
  int _generationStageIndex = 0;
  bool _submissionAccepted = false;
  DateTime? _submissionStartedAt;
  Timer? _submissionRestoreTimer;

  List<FurnitureItem> _furniture = [];
  List<GeneratedRoomConcept> _generatedConcepts = const [];
  String? _modelUrl;
  String? _thumbnailUrl;
  String? _designId;
  String? _recoveryNotice;
  bool _isCancellingGeneration = false;

  /// Stores the image bytes captured during the scan phase.
  Uint8List? _capturedImageBytes;

  static const _sampleImageAsset = 'sample_data/test_image2.jpeg';

  // ── Helpers ───────────────────────────────────────────────────────────────

  bool get _canProceedQuestion {
    switch (_questionStep) {
      case 0:
        return _selectedRoom != null;
      case 1:
        return _selectedBudget != null;
      case 2:
        return _selectedStyles.isNotEmpty;
      case 3:
        return _selectedScaleOfChange != null;
      case 4:
        return _selectedOrganizeStyle != null;
      case 5:
        return _selectedPalette != null;
      case 6:
        return _selectedPriorities.isNotEmpty;
      case 7:
        return true; // optional
      case 8:
        return true; // slider always has value
      case 9:
        return _selectedGoal != null;
      default:
        return false;
    }
  }

  int? _budgetToAnalyzeMax(String? label) =>
      BudgetUtils.labelToAnalyzeMaxBudget(label);

  String _buildAnalyzeSearchQuery() {
    final tokens = <String>{};
    if (_selectedRoom != null && _selectedRoom!.isNotEmpty) {
      tokens.add(_selectedRoom!);
    }
    for (final style in _selectedStyles) {
      if (style.isNotEmpty) tokens.add(style);
    }
    if (_selectedGoal != null && _selectedGoal!.isNotEmpty) {
      tokens.add(_selectedGoal!);
    }
    return tokens.join(' ').trim().toLowerCase();
  }

  int get _requestedConceptCount =>
      (_selectedScaleOfChange ?? ScaleOfChange.refresh).usesFullyMode ? 3 : 1;

  String get _designLoadingLabel => _requestedConceptCount == 1
      ? 'Creating your room design…'
      : 'Generating $_requestedConceptCount room concepts…';

  String get _designReadyLabel => _requestedConceptCount == 1
      ? 'Design ready. Opening results…'
      : '$_requestedConceptCount concepts ready. Choose one for 3D.';

  Map<String, Object?> _selectedParametersMap() => {
    'Room': _selectedRoom,
    'Budget': _selectedBudget,
    'Style': _selectedStyles.isNotEmpty ? _selectedStyles.first : null,
    'Change level': _selectedScaleOfChange?.name,
  };

  /// The question index after which we fire the API in the background.
  static const _apiFireAfterStep = 3; // room, budget, style, scale done

  void _nextQuestionStep() {
    if (_questionStep == _apiFireAfterStep) {
      // Fire API with captured image + the first 3 answers.
      _fireApiInBackground();
    }
    if (_questionStep < onboardingQuestions.length - 1) {
      setState(() => _questionStep++);
    } else {
      // All questions answered → social proof page.
      setState(() => _phase = _Phase.socialProof);
    }
  }

  void _prevQuestionStep() {
    if (_questionStep > 0) {
      setState(() => _questionStep--);
    }
  }

  // ── Multi-Select Logic Handlers ───────────────────────────────────────────

  void _handleStyleSelection(String label) {
    setState(() {
      if (_selectedStyles.contains(label)) {
        _selectedStyles.remove(label);
        HapticFeedback.selectionClick();
      } else if (_selectedStyles.length < 3) {
        _selectedStyles.add(label);
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.vibrate();
      }
    });
  }

  void _handlePrioritySelection(String label) {
    setState(() {
      if (_selectedPriorities.contains(label)) {
        _selectedPriorities.remove(label);
        HapticFeedback.selectionClick();
      } else if (_selectedPriorities.length < 3) {
        _selectedPriorities.add(label);
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.vibrate();
      }
    });
  }

  void _handleShopSelection(String label) {
    setState(() {
      if (_selectedShops.contains(label)) {
        _selectedShops.remove(label);
        HapticFeedback.selectionClick();
      } else if (_selectedShops.length < 6) {
        _selectedShops.add(label);
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.vibrate();
      }
    });
  }

  // ── Scan / API ────────────────────────────────────────────────────────────

  /// Called when the camera captures an image. Just stores bytes and moves on
  /// to the questionnaire; the actual API call is deferred until the first 3
  /// questions (room, budget, style) are answered.
  void _onCameraCapture([Uint8List? imageBytes]) {
    setState(() {
      _capturedImageBytes = imageBytes;
      _resetGenerationState();
      _phase = _Phase.questionnaire;
    });

    if (_questionStep >= _apiFireAfterStep) {
      _fireApiInBackground();
    }
  }

  /// Fires the API asynchronously after room/budget/style are selected.
  void _fireApiInBackground() {
    if (_isProcessing || _apiFinished) return;
    final designId = _ensureDesignId();
    debugPrint('[OnboardingGeneration] submission_started designId=$designId');
    setState(() {
      _isProcessing = true;
      _processError = null;
      _recoveryNotice = null;
      _loadingMessage = _designLoadingLabel;
      _generationStageIndex = 1;
      _submissionAccepted = false;
      _submissionStartedAt = DateTime.now();
    });
    unawaited(
      ScanRecoveryService.startPendingJob(
        designId: designId,
        selectedParameters: _selectedParametersMap(),
        message: _designLoadingLabel,
        generationStageIndex: 1,
      ),
    );
    final capturedBytes = _capturedImageBytes;
    if (capturedBytes != null) {
      unawaited(OriginalRoomImageCache.save(designId, capturedBytes));
    }
    _runProcessing(designId, capturedBytes);
  }

  Future<void> _runProcessing(String designId, [Uint8List? imageBytes]) async {
    late final RoomGenerationSession generationSession;
    try {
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
              style: _selectedStyles.isNotEmpty ? _selectedStyles.first : null,
              budget: _budgetToAnalyzeMax(_selectedBudget),
              scaleOfChange:
                  _isScaleOptionLocked(
                    _selectedScaleOfChange ?? ScaleOfChange.refresh,
                  )
                  ? ScaleOfChange.refresh
                  : (_selectedScaleOfChange ?? ScaleOfChange.refresh),
              searchQuery: _buildAnalyzeSearchQuery(),
              productLimit: 10,
            ),
            onSubmissionAccepted: (acceptance) {
              debugPrint(
                '[OnboardingGeneration] submission_accepted '
                'designId=${acceptance.designId} '
                'jobId=${acceptance.jobId ?? 'null'} '
                'generationStatus=${acceptance.generationStatus ?? 'null'}',
              );
              if (!mounted) return;
              setState(() {
                _designId = acceptance.designId;
                _submissionAccepted = true;
              });
              unawaited(
                ScanRecoveryService.markPendingJobAccepted(
                  submittingDesignId: designId,
                  acceptedDesignId: acceptance.designId,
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
              unawaited(
                ScanRecoveryService.updatePendingJob(
                  designId: designId,
                  message: msg,
                ),
              );
              if (mounted) setState(() => _loadingMessage = msg);
            },
            onStageChanged: (stage) {
              if (!mounted) return;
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
                      'Generating 3D spatial view…',
                    RoomGenerationStage.done3D => 'Design is ready.',
                    RoomGenerationStage.failed2D ||
                    RoomGenerationStage.failed3DNonBlocking ||
                    RoomGenerationStage.idle => null,
                  },
                ),
              );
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
                    _loadingMessage = 'Generating 3D spatial view…';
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

      unawaited(_warmUpModelIfPresent(generationSession.modelUrl));
    } catch (e) {
      if (_shouldOpenPaywall(e)) {
        // The server rejected the request outright (quota/plan gate) before
        // any design or job was created — clear the local pending pointer so
        // it doesn't linger as a ghost "processing" entry that reopens the
        // tracking screen on a later app resume.
        unawaited(
          ScanRecoveryService.failPendingJob(
            designId: designId,
            reason: 'Blocked by usage limit.',
            retainTerminalState: false,
          ),
        );
        if (mounted) {
          setState(() {
            _isProcessing = false;
            _processError = null;
          });
          await _openPaywallForError(e);
        }
        return;
      }
      final errorMessage = RoomService.userFacingErrorMessage(
        e,
        afterRecoveryAttempt: false,
      );
      unawaited(
        ScanRecoveryService.failPendingJob(
          designId: designId,
          reason: errorMessage,
          retainTerminalState: false,
        ),
      );
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _processError = errorMessage;
        });
      }
      return;
    }

    if (!mounted) return;

    final furniture = generationSession.furniture;
    final generatedConcepts = generationSession.generatedConcepts;
    final modelUrl = generationSession.modelUrl;
    final thumbnailUrl = generationSession.thumbnailUrl;

    if (!mounted) return;
    setState(() {
      _isProcessing = false;
      _apiFinished = true;
      _recoveryNotice = null;
      _furniture = furniture;
      _generatedConcepts = generatedConcepts;
      _modelUrl = modelUrl;
      _thumbnailUrl = thumbnailUrl;
      _designId = generationSession.designId ?? designId;
    });
    unawaited(
      ScanRecoveryService.completePendingJob(
        designId: _designId ?? designId,
        retainTerminalState: false,
      ),
    );
    // If the user is already waiting on the processing screen, navigate.
    if (_phase == _Phase.processing) {
      _navigateToResults();
    }
  }

  // ── Comparison actions ────────────────────────────────────────────────────

  Future<void> _handleComparisonContinue() async {
    if (AuthService.isGuestSession) {
      await showAuthRequiredPrompt(
        context,
        title: 'Create an account to generate your design',
        message:
            'Create an account to save your design progress and sync it across your devices.',
      );
      return;
    }

    if (_apiFinished) {
      _navigateToResults();
      return;
    }

    if (_isProcessing) {
      setState(() {
        _phase = _Phase.processing;
        _recoveryNotice = null;
      });
      return;
    }

    final designId = _trimmedDesignId;
    if (designId != null) {
      setState(() {
        _phase = _Phase.processing;
        _processError = null;
        _recoveryNotice = null;
        _loadingMessage = _loadingMessage.trim().isEmpty
            ? _designLoadingLabel
            : _loadingMessage;
        _generationStageIndex = _generationStageIndex <= 0
            ? 1
            : _generationStageIndex;
      });
      unawaited(
        _restoreGenerationStateIfNeeded(
          restoredPhase: _Phase.processing,
          forceRouteToRecovery: true,
        ),
      );
      return;
    }

    if (_capturedImageBytes == null) {
      setState(() {
        _phase = _Phase.scan;
        _processError =
            'We need to recapture your room before continuing onboarding.';
        _recoveryNotice = null;
      });
      return;
    }

    _fireApiInBackground();
    setState(() => _phase = _Phase.processing);
  }

  Future<void> _restoreProgress() async {
    final state = await OnboardingProgressService.load();
    if (!mounted) return;

    if (state != null) {
      final rawPhase = state['phase'];
      setState(() {
        _phase = _parsePhase(rawPhase) ?? _Phase.intro;
        final restoredStep = _readInt(state['questionStep']) ?? 0;
        _questionStep = restoredStep.clamp(0, onboardingQuestions.length - 1);

        _selectedOrganizeStyle = _readString(state['selectedOrganizeStyle']);
        _selectedRoom = _readString(state['selectedRoom']);
        _selectedBudget = _readString(state['selectedBudget']);
        _selectedGoal = _readString(state['selectedGoal']);
        _selectedPalette = _readString(state['selectedPalette']);
        _selectedScaleOfChange =
            _readScaleOfChange(state['selectedScaleOfChange']) ??
            ScaleOfChange.reimagine;

        _selectedStyles
          ..clear()
          ..addAll(_readStringList(state['selectedStyles']));
        _selectedPriorities
          ..clear()
          ..addAll(_readStringList(state['selectedPriorities']));
        _selectedShops
          ..clear()
          ..addAll(_readStringList(state['selectedShops']));

        final savedSatisfaction = _readDouble(state['satisfactionRating']);
        if (savedSatisfaction != null) {
          _satisfactionRating = savedSatisfaction.clamp(1.0, 5.0);
        }

        _designId = _readString(state['designId']);
        _submissionAccepted = state['submissionAccepted'] == true;
        final rawSubmissionStartedAt = state['submissionStartedAtMs'];
        if (rawSubmissionStartedAt is int) {
          _submissionStartedAt = DateTime.fromMillisecondsSinceEpoch(
            rawSubmissionStartedAt,
          );
        } else if (rawSubmissionStartedAt is num) {
          _submissionStartedAt = DateTime.fromMillisecondsSinceEpoch(
            rawSubmissionStartedAt.toInt(),
          );
        }
      });
    }

    final restoredPhase = _phase;
    if (_trimmedDesignId != null || restoredPhase == _Phase.processing) {
      await _restoreGenerationStateIfNeeded(restoredPhase: restoredPhase);
    }

    _restoringProgress = false;
    _persistProgressIfNeeded();
  }

  void _persistProgressIfNeeded() {
    if (_restoringProgress || widget.debugInitialPhase != null) return;

    unawaited(
      OnboardingProgressService.save({
        'phase': _phase.name,
        'questionStep': _questionStep,
        'selectedOrganizeStyle': _selectedOrganizeStyle,
        'selectedRoom': _selectedRoom,
        'selectedBudget': _selectedBudget,
        'selectedGoal': _selectedGoal,
        'selectedPalette': _selectedPalette,
        'selectedScaleOfChange': _selectedScaleOfChange?.name,
        'selectedStyles': _selectedStyles.toList(),
        'selectedPriorities': _selectedPriorities.toList(),
        'selectedShops': _selectedShops.toList(),
        'satisfactionRating': _satisfactionRating,
        'designId': _designId,
        'submissionAccepted': _submissionAccepted,
        'submissionStartedAtMs': _submissionStartedAt?.millisecondsSinceEpoch,
      }),
    );
  }

  _Phase? _parsePhase(dynamic value) {
    if (value is! String) return null;
    for (final phase in _Phase.values) {
      if (phase.name == value) return phase;
    }
    return null;
  }

  int? _readInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return null;
  }

  double? _readDouble(dynamic value) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    return null;
  }

  String? _readString(dynamic value) {
    return value is String ? value : null;
  }

  ScaleOfChange? _readScaleOfChange(dynamic value) {
    if (value is! String || value.isEmpty) return null;
    for (final option in ScaleOfChange.values) {
      if (option.name == value) return option;
    }
    return null;
  }

  List<String> _readStringList(dynamic value) {
    if (value is List) {
      return value.whereType<String>().toList();
    }
    return const <String>[];
  }

  String? get _trimmedDesignId {
    final value = _designId?.trim();
    if (value == null || value.isEmpty) return null;
    return value;
  }

  String _ensureDesignId() {
    final existing = _trimmedDesignId;
    if (existing != null) return existing;
    final created = 'onboarding_${DateTime.now().microsecondsSinceEpoch}';
    _designId = created;
    return created;
  }

  void _resetGenerationState({
    bool clearDesignId = true,
    bool clearResults = true,
  }) {
    _isProcessing = false;
    _apiFinished = false;
    _isCancellingGeneration = false;
    _processError = null;
    _recoveryNotice = null;
    _loadingMessage = _designLoadingLabel;
    _generationStageIndex = 0;
    _submissionAccepted = false;
    _submissionStartedAt = null;
    _hasNavigatedToResults = false;
    _submissionRestoreTimer?.cancel();
    _submissionRestoreTimer = null;
    if (clearDesignId) {
      _designId = null;
    }
    if (clearResults) {
      _furniture = [];
      _generatedConcepts = const [];
      _modelUrl = null;
      _thumbnailUrl = null;
    }
  }

  Future<void> _restoreGenerationStateIfNeeded({
    required _Phase restoredPhase,
    bool forceRouteToRecovery = false,
  }) async {
    _submissionRestoreTimer?.cancel();
    _submissionRestoreTimer = null;
    if (restoredPhase == _Phase.processing) {
      setState(() {
        _isProcessing = true;
        _apiFinished = false;
        _processError = null;
        _loadingMessage = 'Restoring your design status…';
        _generationStageIndex = 0;
      });
    }

    final designId = _trimmedDesignId;
    if (designId == null) {
      if (restoredPhase == _Phase.processing) {
        _routeToScanRecovery(
          'We could not restore your previous design request. Please recapture your room to continue onboarding.',
        );
      }
      return;
    }

    if (!_submissionAccepted) {
      final submissionStartedAt = _submissionStartedAt;
      final withinGracePeriod =
          submissionStartedAt != null &&
          DateTime.now().difference(submissionStartedAt) <
              ScanRecoveryService.acceptanceGracePeriod;
      if (withinGracePeriod) {
        _scheduleSubmissionRestoreRetry(
          restoredPhase: restoredPhase,
          forceRouteToRecovery: forceRouteToRecovery,
          submissionStartedAt: submissionStartedAt,
        );
        if (restoredPhase == _Phase.processing || forceRouteToRecovery) {
          setState(() {
            _isProcessing = true;
            _apiFinished = false;
            _processError = null;
            _recoveryNotice = null;
            _loadingMessage = 'Waiting for your design request to be accepted…';
            _generationStageIndex = 1;
          });
        }
        return;
      }
    }

    final lookup = await DesignService.getDesignStatusLookup(designId);
    if (!mounted) return;

    if (lookup.isAuthoritativeUnavailable) {
      if (restoredPhase == _Phase.processing || forceRouteToRecovery) {
        setState(() {
          _phase = _Phase.comparison;
          _isProcessing = false;
          _processError = null;
          _recoveryNotice =
              'We could not reconnect to restore your design. Reconnect and tap Get Started again.';
        });
      }
      return;
    }

    final snapshot = lookup.snapshot;
    if (snapshot == null) {
      if (!_submissionAccepted && lookup.notFound) {
        debugPrint(
          '[OnboardingGeneration] pre_acceptance_404_ignored designId=$designId',
        );
      } else if (_submissionAccepted && lookup.notFound) {
        debugPrint(
          '[OnboardingGeneration] post_acceptance_404_error designId=$designId',
        );
      }
      if (restoredPhase == _Phase.processing || forceRouteToRecovery) {
        _routeToScanRecovery(
          _submissionAccepted
              ? 'Your request was accepted, but the saved design status is missing. Please recapture your room to continue.'
              : 'We could not confirm that your previous design request reached the server. Please recapture your room to continue.',
        );
      } else {
        setState(() {
          _resetGenerationState();
        });
      }
      return;
    }

    if (snapshot.isCompleted && snapshot.hasPreview) {
      final design = await DesignService.getAuthoritativeDesign(designId);
      if (!mounted) return;
      if (design == null || !design.hasRenderablePreview) {
        if (restoredPhase == _Phase.processing || forceRouteToRecovery) {
          setState(() {
            _phase = _Phase.comparison;
            _apiFinished = false;
            _isProcessing = false;
            _processError = null;
            _recoveryNotice =
                'We found your design, but it is not ready to reopen yet. Please tap Get Started again in a moment.';
          });
        }
        return;
      }

      setState(() {
        _applyRecoveredDesign(design);
        if (restoredPhase != _Phase.processing) {
          _recoveryNotice = 'Your design is ready. Tap Get Started to open it.';
        }
      });

      if (restoredPhase == _Phase.processing) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _phase != _Phase.processing) return;
          _navigateToResults();
        });
      }
      return;
    }

    if (snapshot.isFailed) {
      final message = snapshot.isCancelled
          ? 'Your previous design was cancelled. Please recapture your room to continue.'
          : (snapshot.generationError ??
                'Your previous design failed. Please recapture your room to continue.');
      if (restoredPhase == _Phase.processing || forceRouteToRecovery) {
        _routeToScanRecovery(message);
      } else {
        setState(() {
          _resetGenerationState();
          _recoveryNotice = message;
        });
      }
      return;
    }

    if (snapshot.isProcessing || snapshot.generationRecordExists) {
      setState(() {
        _isProcessing = true;
        _apiFinished = false;
        _processError = null;
        _recoveryNotice = null;
        _submissionAccepted = true;
        _loadingMessage = snapshot.isQueued
            ? 'Your onboarding design is queued…'
            : _designLoadingLabel;
        _generationStageIndex = 1;
        if (restoredPhase == _Phase.processing) {
          _phase = _Phase.processing;
        }
      });
      return;
    }

    if (restoredPhase == _Phase.processing || forceRouteToRecovery) {
      final message = snapshot.isCancelled
          ? 'Your previous design was cancelled. Please recapture your room to continue.'
          : 'We could not safely reopen your previous design. Please recapture your room to continue.';
      _routeToScanRecovery(message);
      return;
    }

    setState(() {
      _resetGenerationState();
    });
  }

  void _applyRecoveredDesign(Design design) {
    final generatedConcepts = design.generatedConceptsData.isNotEmpty
        ? RoomService.parseGeneratedConcepts({
            'generatedConcepts': design.generatedConceptsData,
          })
        : const <GeneratedRoomConcept>[];

    _designId = design.id;
    _isProcessing = false;
    _apiFinished = true;
    _processError = null;
    _loadingMessage = _designReadyLabel;
    _generationStageIndex = 3;
    _modelUrl = design.modelUrl;
    _thumbnailUrl = design.thumbnailUrl;
    _generatedConcepts = generatedConcepts;
    _furniture = design.furniture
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
        .toList(growable: false);
  }

  void _routeToScanRecovery(String message) {
    if (!mounted) return;
    setState(() {
      _resetGenerationState();
      _phase = _Phase.scan;
      _processError = message;
    });
  }

  void _scheduleSubmissionRestoreRetry({
    required _Phase restoredPhase,
    required bool forceRouteToRecovery,
    required DateTime submissionStartedAt,
  }) {
    final retryAt = submissionStartedAt.add(
      ScanRecoveryService.acceptanceGracePeriod,
    );
    var delay = retryAt.difference(DateTime.now());
    if (delay.isNegative || delay == Duration.zero) {
      delay = const Duration(seconds: 1);
    }
    _submissionRestoreTimer = Timer(delay, () {
      if (!mounted) return;
      unawaited(
        _restoreGenerationStateIfNeeded(
          restoredPhase: restoredPhase,
          forceRouteToRecovery: forceRouteToRecovery,
        ),
      );
    });
  }

  /// Re-syncs the in-flight onboarding generation with `ScanRecoveryService`
  /// when its background poll learns of a status change (e.g. the app was
  /// backgrounded long enough for iOS to suspend it, then resumed while this
  /// screen was still mounted, so the in-process orchestrator callbacks may
  /// not fire again on their own).
  void _handleRecoveryStateChanged() {
    if (!mounted || _phase != _Phase.processing) return;
    final designId = _trimmedDesignId;
    if (designId == null) return;
    final state = ScanRecoveryService.stateForDesign(designId);
    if (state == null) return;

    if (state.isPending) {
      setState(() {
        if (state.message.isNotEmpty) _loadingMessage = state.message;
        _generationStageIndex = state.generationStageIndex;
        if (state.backendAccepted) _submissionAccepted = true;
      });
      return;
    }

    if (state.hasTerminalState) {
      unawaited(
        _restoreGenerationStateIfNeeded(restoredPhase: _Phase.processing),
      );
    }
  }

  Future<void> _cancelOnboardingGeneration() async {
    if (_isCancellingGeneration) return;

    final designId = _trimmedDesignId;
    setState(() {
      _isCancellingGeneration = true;
      _processError = null;
    });

    try {
      if (designId != null) {
        await DesignService.cancelDesignGeneration(designId, scope: '2d');
      }
    } catch (_) {
      // Keep the recovery path deterministic even if remote cancellation fails.
    }

    if (designId != null) {
      unawaited(
        ScanRecoveryService.failPendingJob(
          designId: designId,
          reason: 'Cancelled by user.',
          retainTerminalState: false,
        ),
      );
    }

    if (!mounted) return;
    setState(() {
      _capturedImageBytes = null;
      _resetGenerationState();
      _phase = _Phase.scan;
      _processError =
          'Design generation was cancelled. Recapture your room to continue onboarding.';
    });
  }

  Future<void> _navigateToResults() async {
    if (_hasNavigatedToResults) return;
    _hasNavigatedToResults = true;
    // Wait for the concept/thumbnail images to decode before pushing the
    // result screen so they're already in the image cache and appear
    // instantly instead of popping in — generation already took tens of
    // seconds, so a short, bounded wait here is worth it.
    await DesignService.precacheDesignImages(
      context,
      thumbnailUrl: _thumbnailUrl,
      furniture: _furniture,
      maxFurnitureImages: 4,
      conceptImageUrls: _generatedConcepts
          .map((concept) => concept.generatedImage)
          .toList(),
    );
    if (!mounted) return;
    Navigator.of(context).push(
      FadeRoute<void>(
        builder: (_) => DesignResultScreen(
          designId: _designId,
          roomType: _selectedRoom!,
          budget: _selectedBudget ?? 'Medium',
          style: _selectedStyles.isNotEmpty ? _selectedStyles.first : 'Modern',
          furniture: _furniture,
          modelUrl: _modelUrl,
          thumbnailUrl: _thumbnailUrl,
          generatedConcepts: _generatedConcepts,
          isNewDesign: true,
          onDone: () {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) setState(() => _phase = _Phase.welcome);
            });
          },
        ),
      ),
    );
  }

  Future<void> _warmUpModelIfPresent(String? modelUrl) async {
    if (modelUrl == null || modelUrl.isEmpty) return;
    await ModelCacheService.warmUp(modelUrl);
  }

  Future<void> _retryProcessingGeneration() async {
    if (_isProcessing) return;
    setState(() {
      _resetGenerationState();
      _phase = _Phase.processing;
    });
    _fireApiInBackground();
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  Widget _buildPhaseContent() {
    switch (_phase) {
      case _Phase.welcomeIntro:
        return WelcomeOnboarding(
          onComplete: () => setState(() => _phase = _Phase.intro),
        );
      case _Phase.intro:
        return StartScanOnboarding(
          onOpenCamera: () => setState(() => _phase = _Phase.scan),
        );
      case _Phase.scan:
        return _buildScan();
      case _Phase.questionnaire:
        return _buildQuestionnaire();
      case _Phase.socialProof:
        return SocialProofOnboarding(
          isProcessing: _isProcessing,
          onContinue: () => setState(() => _phase = _Phase.comparison),
        );
      case _Phase.comparison:
        return ComparisonOnboarding(
          onContinue: () => unawaited(_handleComparisonContinue()),
          noticeMessage: _recoveryNotice,
        );
      case _Phase.processing:
        return DesignTrackingScreen(
          loadingMessage: _loadingMessage,
          generationStageIndex: _generationStageIndex,
          submitError: _processError,
          originalImageBytes: _capturedImageBytes,
          selectedParameters: {
            'Room': _selectedRoom,
            'Budget': _selectedBudget,
            'Styles': _selectedStyles.toList(),
            'Change level': _selectedScaleOfChange?.name,
            'Organization': _selectedOrganizeStyle,
            'Palette': _selectedPalette,
            'Priorities': _selectedPriorities.toList(),
            'Goal': _selectedGoal,
          },
          isOnboardingFlow: true,
          onRetryGeneration: _retryProcessingGeneration,
          onCancelGeneration: _cancelOnboardingGeneration,
          isCancellingGeneration: _isCancellingGeneration,
          showContinueInBackground: false,
        );
      case _Phase.results:
        return const SizedBox.shrink();
      case _Phase.welcome:
        return WelcomeOnboarding(
          onComplete: () {
            unawaited(OnboardingProgressService.clear());
            widget.onComplete();
          },
        );
    }
  }

  /// Returns the correct status-bar brightness for the current phase.
  /// Scan uses a near-black camera background → white icons (Brightness.dark).
  /// All other phases follow the active app theme.
  Brightness _statusBarBrightnessFor(BuildContext context) {
    if (_phase == _Phase.scan) return Brightness.dark;
    return context.appTheme.isDark ? Brightness.dark : Brightness.light;
  }

  @override
  Widget build(BuildContext context) {
    final statusBarBrightness = _statusBarBrightnessFor(context);
    // Belt-and-suspenders: also set imperatively so iOS scene delegates
    // pick up the correct status-bar style immediately on phase changes.
    StatusBar.set(brightness: statusBarBrightness);

    // Use declarative AnnotatedRegion so the style is correctly restored
    // whenever a pushed route (e.g. DesignResultScreen) is popped.
    return StatusBar(
      brightness: statusBarBrightness,
      child: AnimatedSwitcher(
        duration: AppMotion.medium,
        switchInCurve: AppMotion.emphasize,
        switchOutCurve: AppMotion.exit,
        layoutBuilder: (currentChild, previousChildren) => Stack(
          alignment: Alignment.topCenter,
          children: [...previousChildren, ?currentChild],
        ),
        transitionBuilder: AppTransitions.fadeSwitcher(),
        child: KeyedSubtree(key: ValueKey(_phase), child: _buildPhaseContent()),
      ),
    );
  }
}
