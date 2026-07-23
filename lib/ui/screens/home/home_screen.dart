import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../core/theme/theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/storage_url_utils.dart';
import '../../../data/models/design.dart';
import '../../../data/models/furniture_item.dart';
import '../../../services/auth_service.dart';
import '../../../services/design_share_service.dart';
import '../../../services/design_service.dart';
import '../../../services/home_initial_data_service.dart';
import '../../../services/model_cache_service.dart';
import '../../../services/room_service.dart';
import '../../../services/scan_activity_service.dart';
import '../../../services/scan_recovery_service.dart';
import '../../../services/three_d_generation_recovery_service.dart';
import '../../../services/usage_service.dart';
import '../../widgets/cards/recent_design_card.dart';
import '../../widgets/cards/section_card.dart';
import '../../widgets/cards/usage_limit_card.dart';
import '../../widgets/loaders/glass_linear_progress_bar.dart';
import '../../widgets/misc/app_state_widgets.dart';
import '../../widgets/misc/slide_route.dart';
import '../../widgets/modals/confirm_dialog.dart';
import '../../widgets/modals/design_context_menu.dart';
import '../../widgets/navigation/header_section.dart';
import '../design/design_result_screen.dart';
import '../design/design_tracking_screen.dart';
import '../design/designs_gallery_screen.dart';
import '../onboarding/post_signup_onboarding_flow_screen.dart';
import '../paywall/paywall_screen.dart';
import '../room/scan_activity_screen.dart';
import '../room/scan_flow_screen.dart';
import '../auth/auth_required_prompt.dart';
import '../shared/usage_limit_detail_screen.dart';

part 'home_screen_widgets.dart';
part 'home_screen_actions.dart';

final List<Design> _guestPreviewDesigns = [
  Design(
    id: 'guest-preview-living',
    roomType: 'Living Room',
    style: 'Scandinavian',
    budget: '\$2,400',
    createdAt: DateTime.now().subtract(const Duration(days: 1)),
    customName: 'Guest Preview One',
  ),
  Design(
    id: 'guest-preview-bedroom',
    roomType: 'Bedroom',
    style: 'Japandi',
    budget: '\$1,900',
    createdAt: DateTime.now().subtract(const Duration(days: 3)),
    customName: 'Guest Preview Two',
  ),
];

class HomeScreen extends StatefulWidget {
  final ValueChanged<bool>? onCarouselInteractionChanged;
  final bool animateOnMount;

  /// Dev preview only.
  /// If provided, the home screen renders these designs instead of loading
  /// account data from the design services.
  final List<Design>? previewDesigns;

  /// Dev preview only.
  /// If provided, the usage card renders from this fixed usage snapshot.
  final UsageStats? previewUsageStats;

  /// Dev preview only.
  /// If provided, the home screen will render this activity card instead of
  /// listening to the live ScanActivityService notifier.
  final ScanActivityState? previewScanActivityState;

  const HomeScreen({
    super.key,
    this.onCarouselInteractionChanged,
    this.animateOnMount = false,
    this.previewDesigns,
    this.previewUsageStats,
    this.previewScanActivityState,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with AutomaticKeepAliveClientMixin<HomeScreen> {
  static const int _homeDesignLimit = 10;

  List<Design> _designs = [];
  bool _isLoadingDesigns = true;
  bool _hasLoadedDesignsOnce = false;
  bool _isLoadingUsage = true;
  bool _isOpeningPaywall = false;
  int _currentUsage = 0;
  UsageStats? _usageStats;
  int _designsRevision = 0;
  String? _designsSignature;
  StreamSubscription<List<Design>>? _designsSubscription;
  bool _isCancellingThreeD = false;
  String? _threeDCancelError;
  bool get _isGuest => AuthService.isGuestSession;
  List<Design> get _displayDesigns =>
      widget.previewDesigns ?? (_isGuest ? _guestPreviewDesigns : _designs);

  @override
  bool get wantKeepAlive => true;

  // Recent designs on Home always render as wide RecentDesignCards — match
  // their resize key exactly so a precache here actually warms the cache
  // entry the card will request, instead of decoding a differently-sized
  // image that gets thrown away.
  int _recentCardCacheWidth() =>
      RecentDesignCard.imageCacheWidthFor(context, isWide: true);

  // Swaps the default Cupertino activity spinner for the app's liquid-glass
  // loader so pull-to-refresh matches the glass treatment used elsewhere
  // (e.g. GlassProgressIndicator.circular in design_tracking_screen.dart).
  Widget _buildPullToRefreshIndicator(
    BuildContext context,
    RefreshIndicatorMode refreshState,
    double pulledExtent,
    double refreshTriggerPullDistance,
    double refreshIndicatorExtent,
  ) {
    final theme = context.appTheme;
    final isSpinning =
        refreshState == RefreshIndicatorMode.armed ||
        refreshState == RefreshIndicatorMode.refresh;
    final dragProgress = (pulledExtent / refreshTriggerPullDistance).clamp(
      0.0,
      1.0,
    );

    return SizedBox(
      height: pulledExtent,
      child: Center(
        child: Opacity(
          opacity: dragProgress,
          child: GlassProgressIndicator.circular(
            useOwnLayer: true,
            size: 26,
            strokeWidth: 2.2,
            value: isSpinning ? null : dragProgress,
            color: theme.primary,
          ),
        ),
      ),
    );
  }

  Widget _withInitialReveal(Widget child) {
    if (!widget.animateOnMount) return child;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 1, end: 0),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, value, child) {
        return Transform.translate(offset: Offset(0, 28 * value), child: child);
      },
    );
  }

  bool get _isSubscribed => _usageStats?.isSubscribed == true;
  bool get _shouldShowUpgradeCta => !_isGuest && !_isSubscribed;
  int get _currentUsageLimit => _displayUsageTotal;
  bool get _isUsageExceeded => _usageStats?.shouldShowPaywall == true;

  int get _displayUsageTotal {
    final stats = _usageStats;
    if (stats == null) return 0;
    if (stats.isSubscribed) return stats.activeGenerationLimit;
    final limit = stats.freeAttemptsLimit;
    return limit > 0 ? limit : UsageStats.freeDesignLimit;
  }

  int get _displayUsageUsed {
    final stats = _usageStats;
    if (stats == null) return _currentUsage;
    if (stats.isSubscribed) return stats.activeGenerationsUsed;
    final limit = _displayUsageTotal;
    final remaining = stats.freeAttemptsRemaining.clamp(0, limit).toInt();
    final inferredUsed = limit - remaining;
    final used = stats.freeAttemptsUsed > 0
        ? stats.freeAttemptsUsed
        : inferredUsed;
    return used.clamp(0, limit).toInt();
  }

  int get _displayFreeRemaining {
    final stats = _usageStats;
    if (stats == null) return 0;
    return stats.freeAttemptsRemaining.clamp(0, _displayUsageTotal).toInt();
  }

  String get _usageCardTitle {
    if (_usageStats?.isAdmin == true) return 'Ateno Admin';
    if (_isSubscribed) return 'Ateno Pro';
    if (_isUsageExceeded) return "You've used your free designs";
    return 'Your free designs';
  }

  String get _usageCardSubtitle {
    final stats = _usageStats;
    if (_isLoadingUsage && stats == null) {
      return 'Checking your available designs…';
    }
    if (stats == null) return 'Checking your available designs…';
    if (stats.isAdmin) {
      return 'Unlimited scans enabled for this admin account.';
    }
    if (stats.isSubscribed) {
      return '${stats.activeGenerationsRemaining} of ${stats.activeGenerationLimit} Pro generations remaining';
    }
    if (_isUsageExceeded) return 'Unlock Pro to keep creating room ideas.';
    return '$_displayFreeRemaining designs left';
  }

  // Avoids stacking a second "X of Y used" trailing badge on top of states
  // that already say everything in the title/subtitle (loading, exhausted).
  String? get _usageCardTrailingLabel {
    if (_isSubscribed) return _usageStats?.accessLabel;
    if (_usageStats == null || _isUsageExceeded) return '';
    return '$_displayUsageUsed of $_displayUsageTotal used';
  }

  PaywallReason get _upgradePaywallReason => PaywallReason.proFeature;

  @override
  void initState() {
    super.initState();
    UsageService.notifier.addListener(_onUsageCacheUpdated);

    final previewUsage = widget.previewUsageStats;
    if (previewUsage != null) {
      _currentUsage = previewUsage.activeGenerationsUsed;
      _usageStats = previewUsage;
      _isLoadingUsage = false;
    } else {
      final cachedUsage = UsageService.cachedStats;
      if (cachedUsage != null) {
        _currentUsage = cachedUsage.activeGenerationsUsed;
        _usageStats = cachedUsage;
        _isLoadingUsage = false;
      }
    }

    final previewDesigns = widget.previewDesigns;
    if (previewDesigns != null) {
      _designs = previewDesigns.take(_homeDesignLimit).toList();
      _designsSignature = _designListSignature(_designs);
      _isLoadingDesigns = false;
      _hasLoadedDesignsOnce = true;
      _isLoadingUsage = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          DesignService.precacheDesignThumbnailsInContext(
            context,
            _designs,
            maxCount: 4,
            cacheWidth: _recentCardCacheWidth(),
          ),
        );
      });
      return;
    }

    final cached = DesignService.cachedDesigns;
    if (cached != null) {
      _designs = cached
          .where((design) => design.hasRenderablePreview)
          .take(_homeDesignLimit)
          .toList();
      _designsSignature = _designListSignature(_designs);
      _isLoadingDesigns = false;
      _hasLoadedDesignsOnce = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          DesignService.precacheDesignThumbnailsInContext(
            context,
            _designs,
            maxCount: 4,
            cacheWidth: _recentCardCacheWidth(),
          ),
        );
      });
    }

    if (_isGuest) {
      _isLoadingUsage = false;
      _isLoadingDesigns = false;
      _hasLoadedDesignsOnce = true;
      return;
    }

    final shouldFetchInitial =
        !DesignService.hasFreshCache(minItems: 0) ||
        !UsageService.hasFreshCache();

    if (shouldFetchInitial) {
      unawaited(_bootstrapHomeData());
    } else {
      _listenToDesignStream();
    }
  }

  @override
  void dispose() {
    UsageService.notifier.removeListener(_onUsageCacheUpdated);
    _designsSubscription?.cancel();
    super.dispose();
  }

  void _onUsageCacheUpdated() {
    final stats = UsageService.notifier.value;
    if (!mounted || stats == null || stats == _usageStats) return;
    debugPrint(
      '[HomeScreen] usage notifier fired: '
      'used ${_usageStats?.activeGenerationsUsed}→${stats.activeGenerationsUsed} '
      'of ${_usageStats?.activeGenerationLimit}→${stats.activeGenerationLimit}',
    );
    setState(() {
      _usageStats = stats;
      _currentUsage = stats.activeGenerationsUsed;
      _isLoadingUsage = false;
    });
  }

  void _listenToDesignStream({bool skipInitialFetch = false}) {
    _designsSubscription?.cancel();
    _designsSubscription =
        DesignService.watchUserDesigns(
          limit: _homeDesignLimit,
          skipInitialFetch: skipInitialFetch,
        ).listen(
          (designs) {
            if (!mounted) return;
            unawaited(_applyDesignsWithPreload(designs));
          },
          onError: (_) {
            if (!mounted) return;
            setState(() {
              _isLoadingDesigns = false;
              _hasLoadedDesignsOnce = true;
            });
          },
        );
  }

  Future<void> _bootstrapHomeData() async {
    await _warmFromDisk();
    final loaded = await _loadInitialHomeData();
    if (!mounted) return;
    _listenToDesignStream(skipInitialFetch: loaded);
  }

  /// Shows last-known content from disk immediately so the user never sees a
  /// blank skeleton on cold start. Does not populate the in-memory service
  /// caches so the subsequent network fetch always runs and refreshes data.
  Future<void> _warmFromDisk() async {
    if (_hasLoadedDesignsOnce && _usageStats != null) return;

    final data = await HomeInitialDataService.loadFromDisk();
    if (data == null || !mounted) return;

    final visibleDesigns = data.designs
        .where((d) => d.hasRenderablePreview)
        .take(_homeDesignLimit)
        .toList();

    setState(() {
      if (visibleDesigns.isNotEmpty) {
        _designs = visibleDesigns;
        _designsSignature = _designListSignature(visibleDesigns);
        _isLoadingDesigns = false;
        _hasLoadedDesignsOnce = true;
      }
      final usage = data.usage;
      if (usage != null) {
        _usageStats = usage;
        _currentUsage = usage.activeGenerationsUsed;
        _isLoadingUsage = false;
      }
    });

    if (visibleDesigns.isNotEmpty) {
      unawaited(
        DesignService.precacheDesignThumbnailsInContext(
          context,
          visibleDesigns,
          maxCount: 4,
          cacheWidth: _recentCardCacheWidth(),
        ),
      );
    }
  }

  Future<bool> _loadInitialHomeData({bool forceRefresh = false}) async {
    if (AuthService.currentUser == null) {
      if (!mounted) return false;
      setState(() {
        _isLoadingUsage = false;
        _isLoadingDesigns = false;
        _usageStats = null;
        _currentUsage = 0;
        _hasLoadedDesignsOnce = true;
      });
      return false;
    }

    final shouldFetchInitial =
        forceRefresh ||
        !DesignService.hasFreshCache(minItems: 0) ||
        !UsageService.hasFreshCache();
    if (!shouldFetchInitial) {
      if (!mounted) return false;
      setState(() {
        _isLoadingUsage = false;
        _isLoadingDesigns = false;
      });
      return false;
    }

    try {
      final initialData = await HomeInitialDataService.fetchAndCache(
        designsLimit: _homeDesignLimit,
        forceRefresh: forceRefresh,
      );
      if (initialData == null) return false;
      final usage = initialData.usage;
      final designs = initialData.designs;
      final visibleDesigns = designs
          .where((design) => design.hasRenderablePreview)
          .take(_homeDesignLimit)
          .toList();
      final signature = _designListSignature(visibleDesigns);
      final designsChanged = signature != _designsSignature;
      debugPrint(
        '[HomeScreen] _loadInitialHomeData: designsChanged=$designsChanged'
        '${designsChanged ? ' — ${_designDiffSummary(_designs, visibleDesigns)}' : ''}',
      );

      if (!mounted) return false;

      // Background refresh should be invisible unless something actually
      // changed: decode the new thumbnails before swapping the list in, so
      // cards never show a blank/placeholder frame for an instant, and skip
      // replacing the list entirely when nothing changed so unrelated
      // widgets (e.g. the usage card) don't get a pointless rebuild either.
      if (designsChanged) {
        await DesignService.precacheDesignThumbnailsInContext(
          context,
          visibleDesigns,
          maxCount: 4,
          cacheWidth: _recentCardCacheWidth(),
        );
        if (!mounted) return false;
      }

      setState(() {
        _currentUsage = usage?.activeGenerationsUsed ?? 0;
        _usageStats = usage;
        if (designsChanged) {
          _designs = visibleDesigns;
          _designsSignature = signature;
        }
        _isLoadingDesigns = false;
        _hasLoadedDesignsOnce = true;
        _isLoadingUsage = false;
      });

      return true;
    } catch (_) {
      if (!mounted) return false;
      setState(() {
        _isLoadingUsage = false;
        _isLoadingDesigns = false;
        _hasLoadedDesignsOnce = true;
      });
      return false;
    }
  }

  Future<void> _handlePullToRefresh() async {
    await _loadInitialHomeData(forceRefresh: true);
  }

  Future<void> _applyDesignsWithPreload(List<Design> incoming) async {
    final revision = ++_designsRevision;
    final visible = incoming
        .where((design) => design.hasRenderablePreview)
        .take(_homeDesignLimit)
        .toList();
    final signature = _designListSignature(visible);

    if (!mounted || revision != _designsRevision) return;
    if (_hasLoadedDesignsOnce &&
        !_isLoadingDesigns &&
        signature == _designsSignature) {
      debugPrint(
        '[HomeScreen] design stream poll: no-op (signature unchanged, '
        '${visible.length} designs)',
      );
      return;
    }

    debugPrint(
      '[HomeScreen] design stream poll: CHANGE detected — ${_designDiffSummary(_designs, visible)}',
    );

    // Decode the incoming thumbnails before swapping the list in so cards
    // never show a blank/placeholder frame for an instant when the live
    // design stream pushes an update while Home is visible.
    await DesignService.precacheDesignThumbnailsInContext(
      context,
      visible,
      maxCount: 4,
      cacheWidth: _recentCardCacheWidth(),
    );
    if (!mounted || revision != _designsRevision) return;

    setState(() {
      _designs = visible;
      _designsSignature = signature;
      _isLoadingDesigns = false;
      _hasLoadedDesignsOnce = true;
    });
  }

  String _designListSignature(List<Design> designs) {
    return designs
        .map(
          (design) => [
            design.id,
            design.thumbnailUrl ?? '',
            design.customName ?? '',
            design.generationStatus ?? '',
            design.threeDStatus ?? '',
            design.modelUrl ?? '',
            design.furniture.length.toString(),
            design.generatedConceptsData.length.toString(),
          ].join('\u001f'),
        )
        .join('\u001e');
  }

  // setState is @protected, so _HomeScreenActions (an extension, not a real
  // subclass) can't call it directly — this gives it a way to apply an
  // optimistic local update (e.g. after a rename/delete) without waiting for
  // the next background poll.
  void applyDesignsLocally(List<Design> designs) {
    setState(() {
      _designs = designs;
      _designsSignature = _designListSignature(designs);
    });
  }

  // Debug-only: pinpoints exactly which field changed between two design
  // list snapshots so a logcat capture can show *why* a background refresh
  // decided to swap the list in, instead of just "something changed."
  String _designDiffSummary(List<Design> oldList, List<Design> newList) {
    final oldById = {for (final d in oldList) d.id: d};
    final parts = <String>[];
    if (oldList.length != newList.length) {
      parts.add('count ${oldList.length}\u2192${newList.length}');
    }
    for (final design in newList) {
      final old = oldById[design.id];
      if (old == null) {
        parts.add('+new(${design.id})');
        continue;
      }
      if (old.thumbnailUrl != design.thumbnailUrl) {
        parts.add(
          'thumbnailUrl(${design.id}) '
          '${old.thumbnailUrl} \u2192 ${design.thumbnailUrl}',
        );
      }
      if (old.generationStatus != design.generationStatus) {
        parts.add(
          'generationStatus(${design.id}) '
          '${old.generationStatus} \u2192 ${design.generationStatus}',
        );
      }
      if (old.threeDStatus != design.threeDStatus) {
        parts.add(
          'threeDStatus(${design.id}) ${old.threeDStatus} \u2192 ${design.threeDStatus}',
        );
      }
      if (old.modelUrl != design.modelUrl) {
        parts.add('modelUrl(${design.id}) changed');
      }
    }
    return parts.isEmpty ? 'unidentified diff' : parts.join('; ');
  }

  Future<void> _openScanFlow(BuildContext context) async {
    debugPrint(
      '[NavTrace] ${DateTime.now().toIso8601String()} event=home.open_scan_flow_start isGuest=$_isGuest usageExceeded=$_isUsageExceeded',
    );
    if (_isGuest) {
      await Navigator.of(context).push(
        SlideRoute(
          page: const PostSignupOnboardingFlowScreen(
            onComplete: _noopOnboardingComplete,
          ),
        ),
      );
      return;
    }
    if (_isUsageExceeded) {
      await _openPaywall(context);
      debugPrint(
        '[NavTrace] ${DateTime.now().toIso8601String()} event=home.open_scan_flow_blocked_paywall',
      );
      return;
    }
    await Navigator.of(context).push(SlideRoute(page: const ScanFlowScreen()));
    debugPrint(
      '[NavTrace] ${DateTime.now().toIso8601String()} event=home.open_scan_flow_returned',
    );
    if (mounted) {
      unawaited(_loadInitialHomeData());
    }
  }

  Future<void> _promptForSignIn({
    required String title,
    required String message,
  }) {
    return showAuthRequiredPrompt(context, title: title, message: message);
  }

  Future<void> _openPaywall(
    BuildContext context, {
    PaywallReason reason = PaywallReason.freeLimitReached,
  }) async {
    if (_isOpeningPaywall) return;
    _isOpeningPaywall = true;
    try {
      await Navigator.of(context).push(
        PaywallRoute(
          builder: (_) => PaywallScreen(
            reason: reason,
            onComplete: () {
              Navigator.of(context).pop();
            },
          ),
        ),
      );
    } finally {
      _isOpeningPaywall = false;
      if (mounted) {
        unawaited(_loadInitialHomeData());
      }
    }
  }

  Future<void> cancelThreeDFromHome(ThreeDGenerationRecoveryState state) async {
    if (_isCancellingThreeD) return;
    final designId = state.designId.trim();
    if (designId.isEmpty) return;

    if (mounted) {
      setState(() {
        _isCancellingThreeD = true;
        _threeDCancelError = null;
      });
    }

    try {
      await ThreeDGenerationRecoveryService.cancelPendingGeneration(
        designId: designId,
      );
      if (!mounted) return;
      setState(() {
        _isCancellingThreeD = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isCancellingThreeD = false;
        _threeDCancelError = 'Could not cancel 3D generation right now.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = context.appTheme;

    return ColoredBox(
      color: theme.background,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;
          final horizontalPadding = (width * 0.042)
              .clamp(AppDimens.gapM, 20.0)
              .toDouble();
          final sectionGap = (height * 0.09).clamp(12.0, 22.0).toDouble();
          final topGap =
              MediaQuery.viewPaddingOf(context).top +
              (height * 0.02).clamp(6.0, 12.0).toDouble();
          final bottomGap =
              AppDimens.bottomNavHeight +
              (height * 0.012).clamp(8.0, 14.0).toDouble();

          return _withInitialReveal(
            CustomScrollView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                CupertinoSliverRefreshControl(
                  onRefresh: _handlePullToRefresh,
                  builder: _buildPullToRefreshIndicator,
                ),
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(height: topGap),
                      _buildScanCta(
                        context,
                        horizontalPadding: horizontalPadding,
                      ),
                      SizedBox(height: sectionGap),
                      _buildScanLiveActivity(
                        horizontalPadding: horizontalPadding,
                        bottomSpacing: sectionGap,
                      ),
                      if (_isGuest || _usageStats != null) ...[
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontalPadding,
                          ),
                          child: _isGuest
                              ? _HomeGuestModeCard(
                                  key: const ValueKey('guest_mode_card'),
                                  onTap: () => _promptForSignIn(
                                    title: 'Create an account for more designs',
                                    message:
                                        'Guest mode includes 2 preview designs. Create an account to save your own designs and keep a full gallery.',
                                  ),
                                )
                              : UsageLimitCard(
                                  key: const ValueKey('usage_limit_card'),
                                  used: _displayUsageUsed,
                                  total: _currentUsageLimit,
                                  title: _usageCardTitle,
                                  subtitle: _usageCardSubtitle,
                                  trailingLabel: _usageCardTrailingLabel,
                                  showProgress: true,
                                  actionLabel: _shouldShowUpgradeCta
                                      ? 'Unlock Pro'
                                      : null,
                                  actionIcon: _shouldShowUpgradeCta
                                      ? HugeIcons.strokeRoundedCrown
                                      : null,
                                  onActionTap: _shouldShowUpgradeCta
                                      ? () => _openPaywall(
                                          context,
                                          reason: _upgradePaywallReason,
                                        )
                                      : null,
                                  onTap: _isUsageExceeded
                                      ? () => _openPaywall(
                                          context,
                                          reason: _upgradePaywallReason,
                                        )
                                      : () => _openUsageLimitDetails(context),
                                ),
                        ),
                        SizedBox(height: sectionGap),
                      ],
                      SectionHeader(
                        title: _isGuest ? 'Guest Previews' : 'Recent designs',
                        actionLabel: _isGuest ? 'Create account' : 'See all',
                        onAction: _isGuest
                            ? () => _promptForSignIn(
                                title: 'Create an account for more designs',
                                message:
                                    'Guest mode includes 2 preview designs. Create an account to save your own designs and keep a full gallery.',
                              )
                            : () => _openAllDesigns(context),
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          AppDimens.gapS,
                          horizontalPadding,
                          0,
                        ),
                      ),
                      _buildRecentDesigns(horizontalPadding: horizontalPadding),
                      SizedBox(height: bottomGap),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

void _noopOnboardingComplete() {}
