import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';
import 'dev_preview.dart';
import '../core/theme/theme.dart';
import '../data/models/furniture_item.dart';
import '../data/models/design.dart';
import '../data/onboarding_data.dart';
import '../services/room_service.dart';
import '../services/scan_activity_service.dart';
import '../services/notification_permission_service.dart';
import '../services/usage_service.dart';

// ── All screens ──────────────────────────────────────────────
import '../ui/screens/design/furniture_detail_screen.dart';
import '../ui/screens/design/design_result_screen.dart';
import '../ui/screens/design/designs_gallery_screen.dart';
import '../ui/screens/room/scan_flow_screen.dart';
import '../ui/screens/profile/profile_screen.dart';
import '../ui/screens/profile/settings_screen.dart';
import '../ui/screens/profile/edit_profile_screen.dart';
import '../ui/screens/home/home_screen.dart';
import '../ui/screens/shared/main_host.dart';
import '../ui/screens/shared/privacy_policy_screen.dart';
import '../ui/screens/shared/terms_of_service_screen.dart';
import '../ui/screens/shared/usage_limit_detail_screen.dart';
import '../ui/screens/auth/auth_intro_screen.dart';
import '../ui/screens/auth/auth_welcome_screen.dart';
import '../ui/screens/onboarding/post_signup_onboarding_flow_screen.dart';
import '../ui/screens/onboarding/onboarding_social_proof_screen.dart';
import '../ui/screens/onboarding/onboarding_completed_screen.dart';
import '../ui/screens/onboarding/onboarding_processing_screen.dart';
import '../ui/screens/onboarding/onboarding_comparison_screen.dart';
import '../ui/screens/design/design_tracking_screen.dart';
import '../ui/screens/paywall/paywall_screen.dart';
import '../ui/screens/paywall/paywall_onboarding_screen.dart';
import '../ui/widgets/cards/style_image_card.dart';
import '../ui/widgets/misc/grid_options.dart';
import '../ui/widgets/misc/app_state_widgets.dart';
import '../ui/widgets/misc/immersive_loading_scene.dart';

// ── Mock data ────────────────────────────────────────────────

final _mockFurniture = [
  FurnitureItem(
    name: 'Soderhamn Sectional Sofa',
    shortName: 'Cloudy modular sofa',
    brand: 'IKEA',
    price: '\$1,299',
    category: 'Seating',
    icon: HugeIcons.strokeRoundedSofa01,
    imageUrl:
        'https://storage.googleapis.com/oyola-ai.firebasestorage.app/room_generations/furniture/1771146147151_9pp56l4qruk_furniture_0_0.jpg',
    productUrl: 'https://www.amazon.com/dp/B0F37JHQYN',
    instructions:
        'Anchor the seating wall and keep the chaise open toward the window.',
    images: [
      'https://storage.googleapis.com/oyola-ai.firebasestorage.app/room_generations/furniture/1771146147151_9pp56l4qruk_furniture_0_0.jpg',
      'https://storage.googleapis.com/oyola-ai.firebasestorage.app/room_generations/furniture/1771146147158_8eqvg9rob1h_furniture_4_0.jpg',
      'https://storage.googleapis.com/oyola-ai.firebasestorage.app/room_generations/furniture/1771146147366_s8q8ok5ujp_furniture_4_1.jpg',
      'https://storage.googleapis.com/oyola-ai.firebasestorage.app/room_generations/furniture/1771146147532_uwmtkzs07zb_furniture_4_2.jpg',
      'https://storage.googleapis.com/oyola-ai.firebasestorage.app/room_generations/furniture/1771146147706_fywdp7tfoec_furniture_4_3.jpg',
      'https://storage.googleapis.com/oyola-ai.firebasestorage.app/room_generations/furniture/1771146147886_j87p6jnn7x_furniture_4_4.jpg',
      'https://storage.googleapis.com/oyola-ai.firebasestorage.app/room_generations/furniture/1771146148069_36gx01jfban_furniture_4_5.jpg',
      'https://storage.googleapis.com/oyola-ai.firebasestorage.app/room_generations/furniture/1771146148255_hkg4kjgvnpg_furniture_4_6.jpg',
    ],
  ),
  FurnitureItem(
    name: 'Round Oak Coffee Table',
    shortName: 'Round oak table',
    brand: 'West Elm',
    price: '\$499',
    category: 'Tables',
    icon: HugeIcons.strokeRoundedTableRound,
    imageUrl:
        'https://storage.googleapis.com/oyola-ai.firebasestorage.app/room_generations/furniture/1771146147158_8eqvg9rob1h_furniture_4_0.jpg',
    productUrl: 'https://www.westelm.com/products/round-coffee-table',
    instructions:
        'Use a round profile to soften the traffic path between sofa and media wall.',
  ),
  FurnitureItem(
    name: 'Arched Linen Floor Lamp',
    shortName: 'Arched floor lamp',
    brand: 'CB2',
    price: '\$189',
    category: 'Lighting',
    icon: HugeIcons.strokeRoundedLamp,
    imageUrl:
        'https://storage.googleapis.com/oyola-ai.firebasestorage.app/room_generations/furniture/1771146147366_s8q8ok5ujp_furniture_4_1.jpg',
    productUrl: 'https://www.cb2.com/floor-lamps',
    instructions:
        'Place behind the sofa corner for warm evening light without crowding the table.',
  ),
  FurnitureItem(
    name: 'Low Walnut Media Console',
    shortName: 'Walnut media console',
    brand: 'Article',
    price: '\$849',
    category: 'Storage',
    icon: HugeIcons.strokeRoundedTv01,
    imageUrl:
        'https://storage.googleapis.com/oyola-ai.firebasestorage.app/room_generations/furniture/1771146147532_uwmtkzs07zb_furniture_4_2.jpg',
    productUrl: 'https://www.article.com/browse/53/storage-media-units',
    instructions:
        'Keep the console low so the artwork and wall texture stay visible.',
  ),
  FurnitureItem(
    name: 'Handwoven Wool Area Rug',
    shortName: 'Textured wool rug',
    brand: 'Ruggable',
    price: '\$429',
    category: 'Decor',
    icon: HugeIcons.strokeRoundedDiamond,
    imageUrl:
        'https://storage.googleapis.com/oyola-ai.firebasestorage.app/room_generations/furniture/1771146147706_fywdp7tfoec_furniture_4_3.jpg',
    productUrl: 'https://ruggable.com/products/area-rugs',
    instructions:
        'Size up so the front sofa legs and lounge chair sit fully on the rug.',
  ),
];

// The furniture_0_0..4_6 sample URLs above (reused across every _mockFurniture
// entry) are actually crops of a rug and a shelving unit, not real per-item
// product photos — fine for a furniture *list* thumbnail, but wrong up close
// on the detail screen. This dedicated item skips imageUrl/images entirely so
// FurnitureDetailScreen falls back to its icon placeholder instead of
// confidently showing the wrong product.
final _mockFurnitureDetailItem = FurnitureItem(
  name: 'Soderhamn Sectional Sofa',
  shortName: 'Cloudy modular sofa',
  brand: 'IKEA',
  price: '\$1,299',
  category: 'Seating',
  icon: HugeIcons.strokeRoundedSofa01,
  productUrl: 'https://www.amazon.com/dp/B0F37JHQYN',
  instructions:
      'Anchor the seating wall and keep the chaise open toward the window.',
);

const _mockThumbnail =
    'https://storage.googleapis.com/oyola-ai.firebasestorage.app/room_generations/1771146146921_3czni94hnhg_room_generated.png';

const _mockThumbnail2 =
    'https://storage.googleapis.com/oyola-ai.firebasestorage.app/room_generations/furniture/1771146147151_9pp56l4qruk_furniture_0_0.jpg';

const _mockTrackingDesignId = 'dev-preview-design';
const _mockResultModelUrl =
    'https://storage.googleapis.com/oyola-ai.firebasestorage.app/uploads/session_1771149047478/Scene.glb';

final _mockResultGeneratedAt = DateTime.now().subtract(
  const Duration(hours: 2, minutes: 18),
);

final _mockResultConcepts = [
  GeneratedRoomConcept(
    index: 1,
    generatedImage: _mockThumbnail,
    furniture: _mockFurniture,
  ),
  GeneratedRoomConcept(
    index: 2,
    generatedImage: _mockThumbnail2,
    furniture: [_mockFurniture[0], _mockFurniture[2], _mockFurniture[4]],
  ),
  GeneratedRoomConcept(
    index: 3,
    generatedImage:
        'https://storage.googleapis.com/oyola-ai.firebasestorage.app/room_generations/furniture/1771146147706_fywdp7tfoec_furniture_4_3.jpg',
    furniture: [_mockFurniture[1], _mockFurniture[3]],
  ),
];

DesignFurnitureItem _designFurnitureFromMock(FurnitureItem item) {
  return DesignFurnitureItem(
    name: item.name,
    shortName: item.shortName,
    brand: item.brand,
    price: item.price,
    category: item.category,
    imageUrl: item.imageUrl,
    imageUrls: item.allImages,
    url: item.productUrl,
    instructions: item.instructions,
  );
}

Map<String, dynamic> _conceptFurnitureMap(FurnitureItem item) {
  return {
    'name': item.name,
    'shortName': item.shortName,
    'brand': item.brand,
    'price': item.price,
    'category': item.category,
    'imageUrl': item.imageUrl,
    'imageUrls': item.allImages,
    'productUrl': item.productUrl,
    'instructions': item.instructions,
  };
}

Map<String, dynamic> _conceptData(GeneratedRoomConcept concept) {
  return {
    'designIndex': concept.index,
    'generatedImage': concept.generatedImage,
    'furniture': concept.furniture.map(_conceptFurnitureMap).toList(),
  };
}

final _mockResultDesign = Design(
  id: _mockTrackingDesignId,
  roomType: 'Living Room',
  style: 'Scandinavian',
  budget: '\$1,000 - \$5,000',
  generationStatus: 'completed',
  modelUrl: _mockResultModelUrl,
  threeDStatus: 'ready',
  threeDSourceImage: _mockThumbnail,
  customName: 'Warm Scandinavian Living Room',
  createdAt: _mockResultGeneratedAt,
  furniture: _mockFurniture.map(_designFurnitureFromMock).toList(),
  generatedConceptsData: _mockResultConcepts.map(_conceptData).toList(),
  thumbnailUrl: _mockThumbnail,
  summary:
      'A bright Scandinavian refresh with soft seating, warm oak accents, and low storage to keep the room open.',
  scaleOfChange: 'refresh',
  aspectRatio: '4:3',
  resolution: '1536x1152',
  isFavorite: true,
);

final _mockDesigns = [
  Design(
    id: 'mock-1',
    roomType: 'Living Room',
    style: 'Scandinavian',
    budget: '\$2,500',
    scaleOfChange: 'refresh',
    createdAt: DateTime.now().subtract(const Duration(days: 1)),
    thumbnailUrl: _mockThumbnail,
    modelUrl:
        'https://storage.googleapis.com/oyola-ai.firebasestorage.app/uploads/session_1771149047478/Scene.glb',
    furniture: const [
      DesignFurnitureItem(
        name: 'Scandinavian Sofa',
        brand: 'IKEA',
        price: '\$1,299',
        category: 'Seating',
      ),
      DesignFurnitureItem(
        name: 'Oak Coffee Table',
        brand: 'West Elm',
        price: '\$499',
        category: 'Tables',
      ),
      DesignFurnitureItem(
        name: 'Floor Lamp',
        brand: 'CB2',
        price: '\$189',
        category: 'Lighting',
      ),
    ],
  ),
  Design(
    id: 'mock-2',
    roomType: 'Bedroom',
    style: 'Modern',
    budget: '\$8,500',
    scaleOfChange: 'reimagine',
    createdAt: DateTime.now().subtract(const Duration(days: 5)),
    thumbnailUrl: _mockThumbnail2,
    furniture: const [
      DesignFurnitureItem(
        name: 'Platform Bed',
        brand: 'Article',
        price: '\$1,200',
        category: 'Beds',
      ),
      DesignFurnitureItem(
        name: 'Nightstand',
        brand: 'IKEA',
        price: '\$149',
        category: 'Tables',
      ),
    ],
  ),
  Design(
    id: 'mock-3',
    roomType: 'Office',
    style: 'Minimalist',
    budget: '\$850',
    scaleOfChange: 'refresh',
    createdAt: DateTime.now().subtract(const Duration(days: 12)),
    thumbnailUrl: null,
    furniture: const [
      DesignFurnitureItem(
        name: 'Standing Desk',
        brand: 'Uplift',
        price: '\$900',
        category: 'Desks',
      ),
      DesignFurnitureItem(
        name: 'Ergonomic Chair',
        brand: 'Herman Miller',
        price: '\$700',
        category: 'Seating',
      ),
      DesignFurnitureItem(
        name: 'Bookshelf',
        brand: 'Article',
        price: '\$799',
        category: 'Storage',
      ),
    ],
  ),
  Design(
    id: 'mock-4',
    roomType: 'Dining Room',
    style: 'Industrial',
    budget: '\$18,000',
    scaleOfChange: 'reimagine',
    createdAt: DateTime.now().subtract(const Duration(days: 30)),
    thumbnailUrl: _mockThumbnail,
    furniture: const [
      DesignFurnitureItem(
        name: 'Dining Table',
        brand: 'Crate & Barrel',
        price: '\$1,800',
        category: 'Tables',
      ),
      DesignFurnitureItem(
        name: 'Dining Chair x4',
        brand: 'CB2',
        price: '\$1,200',
        category: 'Seating',
      ),
      DesignFurnitureItem(
        name: 'Pendant Light',
        brand: 'West Elm',
        price: '\$320',
        category: 'Lighting',
      ),
    ],
  ),
  Design(
    id: 'mock-5',
    roomType: 'Living Room',
    style: 'Bohemian',
    budget: '\$1,500',
    scaleOfChange: 'refresh',
    createdAt: DateTime.now().subtract(const Duration(days: 60)),
    thumbnailUrl: _mockThumbnail2,
    furniture: const [
      DesignFurnitureItem(
        name: 'Rattan Sofa',
        brand: 'World Market',
        price: '\$850',
        category: 'Seating',
      ),
      DesignFurnitureItem(
        name: 'Woven Rug',
        brand: 'Anthropologie',
        price: '\$450',
        category: 'Decor',
      ),
    ],
  ),
];

final _mockUsageStats = UsageStats(
  roomsScanned: 2,
  designsCreated: 4,
  productsSaved: 7,
  streakDays: 3,
  scanLimit: 3,
  scansUsed: 3,
  scansRemaining: 0,
  usagePeriodKey: 'dev-preview',
  usageResetAt: DateTime.now().add(const Duration(days: 18)),
  freeAttemptsLimit: 3,
  freeAttemptsUsed: 3,
  freeAttemptsRemaining: 0,
  isSubscribed: false,
  subscriptionStatus: 'free',
  subscriptionPlan: null,
  entitlementSource: 'dev_preview',
  trialActive: false,
  fetchedAt: DateTime.now(),
);

const _mockScanActivityState = ScanActivityState(
  isActive: true,
  title: 'Creating your room design',
  message: 'Preparing your design...',
  progress: 0.2,
  stage: ScanActivityStage.generating2D,
  designId: _mockTrackingDesignId,
  designName: 'Scandinavian Living Room',
  progressReliable: true,
);

const _mockScan3DActivityState = ScanActivityState(
  isActive: true,
  title: 'Finalizing your room design',
  message: 'Building the 3D room preview...',
  progress: 0.78,
  stage: ScanActivityStage.generating3D,
  designId: _mockTrackingDesignId,
  designName: 'Scandinavian Living Room',
  progressReliable: true,
);

const _mockFailedScanActivityState = ScanActivityState(
  isActive: true,
  title: 'Design generation failed',
  message: 'Something went wrong while creating this design.',
  progress: 0.45,
  stage: ScanActivityStage.failed,
  designId: _mockTrackingDesignId,
  designName: 'Scandinavian Living Room',
  progressReliable: true,
);

HomeScreen _buildHomeTrackingPreview(ScanActivityState state) {
  return HomeScreen(
    previewDesigns: _mockDesigns,
    previewUsageStats: _mockUsageStats,
    previewScanActivityState: state,
  );
}

void _mockOnComplete() {
  debugPrint('PostSignupOnboardingFlowScreen complete!');
}

// ── Registry ─────────────────────────────────────────────────

Widget? buildDevPreview(String name) {
  switch (name.replaceAll('.dart', '').trim().toLowerCase()) {
    case 'furniture_detail_screen':
      return FurnitureDetailScreen(item: _mockFurnitureDetailItem);

    case 'design_result_screen':
      return DesignResultScreen(
        designId: _mockResultDesign.id,
        initialDesign: _mockResultDesign,
        roomType: _mockResultDesign.roomType,
        budget: _mockResultDesign.budget,
        style: _mockResultDesign.style,
        scaleOfChange: _mockResultDesign.scaleOfChange,
        furniture: _mockFurniture,
        modelUrl: _mockResultDesign.modelUrl,
        thumbnailUrl: _mockResultDesign.thumbnailUrl,
        generatedConcepts: _mockResultConcepts,
        threeDStatus: _mockResultDesign.threeDStatus,
        threeDSourceImage: _mockResultDesign.threeDSourceImage,
        isNewDesign: true,
      );

    case 'design_result_screen_generating':
      return DesignResultScreen(
        roomType: 'Living Room',
        budget: 'Medium',
        style: 'Scandinavian',
        furniture: _mockFurniture,
        thumbnailUrl: _mockThumbnail,
        isNewDesign: true,
        previewShow3DGenerating: true,
      );

    case 'all_designs_screen':
      return AllDesignsScreen(mockDesigns: _mockDesigns);

    case 'scan_flow_screen':
      return const ScanFlowScreen();

    case 'style_selection_preview':
      return const _StyleSelectionPreviewScreen();

    case 'profile_screen':
      return const ProfileScreen();

    case 'settings_screen':
      return const SettingsScreen();

    case 'edit_profile_screen':
      return const EditProfileScreen();

    case 'usage_limit_detail_screen':
    case 'access_screen':
      return const UsageLimitDetailScreen(used: 3, total: 5);

    case 'main_host':
    case 'tabs_view':
      return MainHost(
        previewDesigns: _mockDesigns,
        previewUsageStats: _mockUsageStats,
        previewScanActivityState: _mockScanActivityState,
      );

    case 'home_screen':
      return HomeScreen(
        previewDesigns: _mockDesigns,
        previewUsageStats: _mockUsageStats,
        previewScanActivityState: _mockScanActivityState,
      );

    case 'home_tracking_widget':
    case 'home_tracking_scan_widget':
      return _buildHomeTrackingPreview(_mockScanActivityState);

    case 'home_tracking_3d_widget':
      return _buildHomeTrackingPreview(_mockScan3DActivityState);

    case 'home_tracking_failed_widget':
      return _buildHomeTrackingPreview(_mockFailedScanActivityState);

    case 'privacy_policy_screen':
      return const PrivacyPolicyScreen();

    case 'terms_of_service_screen':
      return const TermsOfServiceScreen();

    case 'onboarding_screen':
    case 'auth_intro_screen':
      return const AuthIntroScreen();

    case 'loading_scene':
      return const AtenoLoadingScene(title: 'Ateno');

    case 'post_sign_up_onboarding_screen':
    case 'post_signup_onboarding_flow_screen':
      return PostSignupOnboardingFlowScreen(
        onComplete: _mockOnComplete,
        debugInitialPhase: devPreviewOnboardingPhase,
        debugInitialQuestionStep: devPreviewOnboardingQuestionStep,
      );

    case 'design_tracking_screen':
      return DesignTrackingScreen(
        loadingMessage: 'Generating your design...',
        generationStageIndex: 1,
        originalImageAssetPath: 'sample_data/test_image2.jpeg',
        selectedParameters: {
          'Room': 'Living Room',
          'Budget': '\$1k - \$5k',
          'Style': 'Scandinavian',
          'Change level': 'Refresh',
        },
        isOnboardingFlow: true,
      );

    case 'live_activity_preview':
    case 'dynamic_island_preview':
    case 'android_generation_notification_preview':
      return const _LiveActivityPreviewScreen();

    case 'welcome_onboarding':
      return WelcomeOnboarding(onComplete: _mockOnComplete);

    case 'social_proof_onboarding':
      return SocialProofOnboarding(
        isProcessing: true,
        onContinue: _mockOnComplete,
      );

    case 'almost_done_onboarding':
      return AlmostDoneOnboarding(onScanTap: _mockOnComplete);

    case 'processing_onboarding':
      return const ProcessingOnboarding();

    case 'designs_gallery_screen':
      return const AllDesignsScreen();

    case 'comparison_onboarding':
      return ComparisonOnboarding(onContinue: () {});

    case 'paywall_screen':
      return PaywallScreen(onComplete: _mockOnComplete);

    case 'paywall_onboarding_screen':
      return PaywallOnboardingScreen(onComplete: _mockOnComplete);

    default:
      return null;
  }
}

class _LiveActivityPreviewScreen extends StatefulWidget {
  const _LiveActivityPreviewScreen();

  @override
  State<_LiveActivityPreviewScreen> createState() =>
      _LiveActivityPreviewScreenState();
}

class _LiveActivityPreviewScreenState
    extends State<_LiveActivityPreviewScreen> {
  static const _designId = _mockTrackingDesignId;
  static const _designName = 'Scandinavian Living Room';
  static const _selectedParameters = {
    'Room': 'Living Room',
    'Budget': '\$1k - \$5k',
    'Style': 'Scandinavian',
    'Change level': 'Reimagine',
  };
  static const _timeline = [
    (
      message: 'Creating your room design',
      progress: 0.08,
      stageIndex: 0,
      nativeStage: ScanActivityStage.generating2D,
    ),
    (
      message: 'Preparing your concept',
      progress: 0.28,
      stageIndex: 1,
      nativeStage: ScanActivityStage.generating2D,
    ),
    (
      message: 'Generating your new look',
      progress: 0.62,
      stageIndex: 2,
      nativeStage: ScanActivityStage.generating2D,
    ),
    (
      message: 'Finalizing your design',
      progress: 0.88,
      stageIndex: 3,
      nativeStage: ScanActivityStage.generating3D,
    ),
  ];

  String _lastAction = 'Ready to test native progress.';
  String _trackingMessage = _timeline.first.message;
  int _trackingStageIndex = _timeline.first.stageIndex;
  bool _isTimelineRunning = false;
  int _timelineIndex = 0;
  Timer? _timelineTimer;

  @override
  void dispose() {
    _timelineTimer?.cancel();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, String label) async {
    await action();
    if (!mounted) return;
    setState(() => _lastAction = label);
  }

  void _setTracking({
    required String message,
    required int stageIndex,
    String? label,
  }) {
    if (!mounted) return;
    setState(() {
      _trackingMessage = message;
      _trackingStageIndex = stageIndex;
      if (label != null) _lastAction = label;
    });
  }

  Future<void> _requestPermission() {
    return _run(
      NotificationPermissionService.requestOnFirstLaunch,
      'Requested notification permission.',
    );
  }

  Future<void> _start() {
    return _run(() async {
      _timelineTimer?.cancel();
      _isTimelineRunning = false;
      _timelineIndex = 0;
      final step = _timeline.first;
      _setTracking(message: step.message, stageIndex: step.stageIndex);
      await ScanActivityService.start(
        title: 'Creating your room design',
        message: step.message,
        progress: step.progress,
        designId: _designId,
        designName: _designName,
        progressReliable: true,
      );
    }, 'Started native generation progress.');
  }

  Future<void> _prepare() {
    return _run(() => _applyTimelineStep(1), 'Updated to preparing.');
  }

  Future<void> _generate() {
    return _run(() => _applyTimelineStep(2), 'Updated to generating.');
  }

  Future<void> _finalize() {
    return _run(() => _applyTimelineStep(3), 'Updated to finalizing.');
  }

  Future<void> _complete() {
    return _run(() async {
      _timelineTimer?.cancel();
      _isTimelineRunning = false;
      _setTracking(message: 'Open your new room design.', stageIndex: 3);
      await ScanActivityService.complete(message: 'Open your new room design.');
    }, 'Sent completion update.');
  }

  Future<void> _fail() {
    return _run(() async {
      _timelineTimer?.cancel();
      _isTimelineRunning = false;
      _setTracking(message: 'Open Ateno to try again.', stageIndex: 2);
      await ScanActivityService.fail(message: 'Open Ateno to try again.');
    }, 'Sent failure update.');
  }

  Future<void> _clear() {
    return _run(() async {
      _timelineTimer?.cancel();
      _isTimelineRunning = false;
      _timelineIndex = 0;
      final step = _timeline.first;
      _setTracking(message: step.message, stageIndex: step.stageIndex);
      await ScanActivityService.restore(
        const ScanActivityState.idle(),
        syncNative: true,
      );
    }, 'Cleared native progress.');
  }

  Future<void> _applyTimelineStep(int index) async {
    final step = _timeline[index.clamp(0, _timeline.length - 1)];
    _timelineIndex = index;
    _setTracking(message: step.message, stageIndex: step.stageIndex);
    if (!ScanActivityService.notifier.value.isActive) {
      await ScanActivityService.start(
        title: 'Creating your room design',
        message: step.message,
        progress: step.progress,
        designId: _designId,
        designName: _designName,
        progressReliable: true,
      );
      return;
    }
    await ScanActivityService.update(
      message: step.message,
      progress: step.progress,
      stage: step.nativeStage,
      progressReliable: true,
    );
  }

  Future<void> _runTimeline() async {
    _timelineTimer?.cancel();
    await _requestPermission();
    await _start();
    if (!mounted) return;
    setState(() {
      _isTimelineRunning = true;
      _lastAction = 'Running staged native timeline...';
    });

    _timelineTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      final nextIndex = _timelineIndex + 1;
      if (nextIndex >= _timeline.length) {
        timer.cancel();
        unawaited(_complete());
        if (mounted) {
          setState(() => _isTimelineRunning = false);
        }
        return;
      }
      unawaited(_applyTimelineStep(nextIndex));
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return ColoredBox(
      color: theme.background,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppDimens.gapL),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Native Activity Preview', style: theme.text.screenTitle),
              const SizedBox(height: AppDimens.gapS),
              Text(
                'Use these controls to test iOS Live Activity/Dynamic Island and Android design-generation notifications.',
                style: theme.text.body.copyWith(color: theme.textSecondary),
              ),
              const SizedBox(height: AppDimens.gapL),
              ValueListenableBuilder<ScanActivityState>(
                valueListenable: ScanActivityService.notifier,
                builder: (context, state, _) {
                  return AppSurface(
                    radius: 24,
                    padding: const EdgeInsets.all(AppDimens.gapL),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(state.title, style: theme.text.sectionTitle),
                        const SizedBox(height: AppDimens.gapS),
                        Text(
                          state.message.isEmpty ? _lastAction : state.message,
                          style: theme.text.body.copyWith(
                            color: theme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: AppDimens.gapM),
                        Text(
                          '${state.statusLabel} • ${(state.progress * 100).round()}%',
                          style: theme.text.caption.copyWith(
                            color: theme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: AppDimens.gapL),
              Expanded(
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: AppDimens.gapS,
                    runSpacing: AppDimens.gapS,
                    children: [
                      _PreviewAction(
                        label: 'Permission',
                        onTap: _requestPermission,
                      ),
                      _PreviewAction(
                        label: _isTimelineRunning
                            ? 'Running...'
                            : 'Run timeline',
                        onTap: _isTimelineRunning ? _clear : _runTimeline,
                      ),
                      _PreviewAction(label: 'Start', onTap: _start),
                      _PreviewAction(label: 'Prepare', onTap: _prepare),
                      _PreviewAction(label: 'Generate', onTap: _generate),
                      _PreviewAction(label: 'Finalize', onTap: _finalize),
                      _PreviewAction(label: 'Complete', onTap: _complete),
                      _PreviewAction(label: 'Fail', onTap: _fail),
                      _PreviewAction(label: 'Clear', onTap: _clear),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppDimens.gapM),
              Expanded(
                flex: 2,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: DesignTrackingScreen(
                    loadingMessage: _trackingMessage,
                    generationStageIndex: _trackingStageIndex,
                    originalImageAssetPath: 'sample_data/test_image2.jpeg',
                    selectedParameters: _selectedParameters,
                    embedded: true,
                    isOnboardingFlow: true,
                    showContinueInBackground: true,
                    onContinueInBackground: () {
                      setState(() {
                        _lastAction =
                            'Tracking hidden. Native activity keeps running.';
                      });
                    },
                    onCancelGeneration: _clear,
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

class _PreviewAction extends StatelessWidget {
  final String label;
  final Future<void> Function() onTap;

  const _PreviewAction({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 104),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: theme.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.border),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: theme.text.button.copyWith(color: theme.textPrimary),
        ),
      ),
    );
  }
}

class _StyleSelectionPreviewScreen extends StatefulWidget {
  const _StyleSelectionPreviewScreen();

  @override
  State<_StyleSelectionPreviewScreen> createState() =>
      _StyleSelectionPreviewScreenState();
}

class _StyleSelectionPreviewScreenState
    extends State<_StyleSelectionPreviewScreen> {
  String? _selectedStyle;

  int _gridColumns(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= 860) return 3;
    if (width < 360) return 1;
    return 2;
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return ColoredBox(
      color: theme.background,
      child: SafeArea(
        child: LiquidGlassLayer(
          settings: LiquidGlassSettings(
            thickness: 22,
            blur: 18,
            glassColor: theme.isDark
                ? const Color(0x24000000)
                : const Color(0x48FFFFFF),
            lightIntensity: theme.isDark ? 1.08 : 1.46,
            ambientStrength: theme.isDark ? 0.48 : 0.34,
            saturation: 1.1,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: OptionGrid(
              crossAxisCount: _gridColumns(context),
              children: interiorStyles.map((style) {
                return ImageCard(
                  imageAssetPath: style.image!,
                  label: style.label,
                  isSelected: _selectedStyle == style.label,
                  liquidGlass: true,
                  sharedGlassLayer: true,
                  onTap: () => setState(() => _selectedStyle = style.label),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}

class DevPreviewHost extends StatelessWidget {
  final Widget child;

  const DevPreviewHost({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Navigator(
        onGenerateRoute: (_) => PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => child,
        ),
      ),
    );
  }
}
