import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../core/theme/theme.dart';
import '../../../features/discovery/discovery_preferences.dart';
import '../../../features/discovery/discovery_screens.dart';
import '../../../features/platform/platform_screens.dart';
import '../../../l10n/app_strings.dart';
import '../../../services/conversation_unread_service.dart';
import '../../../services/push_notification_service.dart';
import '../../widgets/grids/tabs_list.dart';
import '../../widgets/navigation/nav_bottom.dart';
import '../../widgets/navigation/shell_app.dart';
import 'main_tab_controller.dart';

class MainHost extends StatefulWidget {
  final bool animateHomeOnMount;
  final Object? previewDesigns;
  final Object? previewUsageStats;
  final Object? previewScanActivityState;

  /// Home / Places / Trips / Profile
  static const int homeTab = MainTabController.home;
  static const int placesTab = MainTabController.places;
  static const int tripsTab = MainTabController.trips;
  static const int profileTab = MainTabController.profile;

  const MainHost({
    super.key,
    this.animateHomeOnMount = false,
    this.previewDesigns,
    this.previewUsageStats,
    this.previewScanActivityState,
  });

  static void resetPersistedNavigation() {
    _MainHostState.resetPersistedNavigation();
  }

  /// Switch the primary shell tab without pushing another [MainHost].
  static void selectTab(int index) {
    MainTabController.selectTab(index);
  }

  @override
  State<MainHost> createState() => _MainHostState();
}

class _MainHostState extends State<MainHost> with WidgetsBindingObserver {
  static const double _kNavSwipeVelocityThreshold = 240;
  static int _lastSelectedIndex = 0;
  static bool _homeRevealConsumed = false;

  static void resetPersistedNavigation() {
    _lastSelectedIndex = 0;
    _homeRevealConsumed = false;
    MainTabController.reset();
  }

  late int _index;
  late final bool _animateHomeOnMount;
  late final PageController _pageController;

  final List<Widget> _pages = const [
    DiscoveryHomeScreen(),
    DiscoveryPlacesScreen(),
    TripsScreen(),
    DiscoveryProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    MainTabController.addListener(_consumePendingTab);
    _index = _lastSelectedIndex.clamp(0, 3).toInt();
    _animateHomeOnMount =
        widget.animateHomeOnMount && !_homeRevealConsumed && _index == 0;
    if (_animateHomeOnMount) {
      _homeRevealConsumed = true;
    }
    _pageController = PageController(initialPage: _index);
    PushNotificationService.instance.onForegroundMessage = _onForegroundMessage;
    PushNotificationService.instance.onNotificationTap = _openNotification;
    ConversationUnreadService.instance.start();
    WidgetsBinding.instance.addPostFrameCallback((_) => _consumePendingTab());
  }

  @override
  void dispose() {
    MainTabController.removeListener(_consumePendingTab);
    WidgetsBinding.instance.removeObserver(this);
    if (PushNotificationService.instance.onForegroundMessage ==
        _onForegroundMessage) {
      PushNotificationService.instance.onForegroundMessage = null;
    }
    if (PushNotificationService.instance.onNotificationTap ==
        _openNotification) {
      PushNotificationService.instance.onNotificationTap = null;
    }
    ConversationUnreadService.instance.stop();
    _pageController.dispose();
    super.dispose();
  }

  void _consumePendingTab() {
    final pending = MainTabController.takePendingTab();
    if (pending == null || !mounted) return;
    _onNavTap(pending);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ConversationUnreadService.instance.refresh());
    }
  }

  void _onForegroundMessage(Map<String, dynamic> notification) {
    PushNotificationService.instance.latestForeground.value = notification;
    final data = notification['data_json'];
    final conversationId = data is Map
        ? data['conversationId']?.toString()
        : null;
    final deepLink = data is Map ? data['deepLink']?.toString() : null;
    final looksLikeMessage =
        (conversationId != null && conversationId.isNotEmpty) ||
        (deepLink != null && deepLink.contains('/messages/'));
    if (looksLikeMessage) {
      unawaited(ConversationUnreadService.instance.refresh());
    }
  }

  void _openNotification(Map<String, dynamic> notification) {
    PushNotificationService.instance.clearToast();
    final data = notification['data_json'];
    final deepLink = data is Map ? data['deepLink']?.toString() : null;
    final conversationId = data is Map
        ? data['conversationId']?.toString()
        : null;
    if (conversationId != null && conversationId.isNotEmpty) {
      Navigator.of(
        context,
      ).push(platformRoute(ConversationScreen(conversationId)));
      return;
    }
    if (deepLink != null && deepLink.contains('/messages/')) {
      final id = deepLink.split('/messages/').last;
      if (id.isNotEmpty) {
        Navigator.of(context).push(platformRoute(ConversationScreen(id)));
        return;
      }
    }
    Navigator.of(context).push(platformRoute(const NotificationCenterScreen()));
  }

  void _onNavTap(int i) {
    if (_index == i) return;

    _pageController.animateToPage(
      i,
      duration: AppMotion.medium,
      curve: AppMotion.standard,
    );
  }

  void _onNavDragEnd(DragEndDetails details) {
    final vx = details.velocity.pixelsPerSecond.dx;
    if (vx <= -_kNavSwipeVelocityThreshold && _index < _pages.length - 1) {
      _onNavTap(_index + 1);
      return;
    }
    if (vx >= _kNavSwipeVelocityThreshold && _index > 0) {
      _onNavTap(_index - 1);
    }
  }

  void _onNavDragUpdateIndex(int index) {
    if (index == _index) return;
    _pageController.jumpToPage(index);
    setState(() {
      _index = index;
      _lastSelectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return ValueListenableBuilder<int>(
      valueListenable: ConversationUnreadService.instance.totalUnread,
      builder: (context, unread, _) {
        return AnimatedBuilder(
          animation: DiscoveryPreferences.instance,
          builder: (context, _) {
            final strings = AppStrings.forCode(
              DiscoveryPreferences.instance.language.code,
            );
            final titles = [
              strings.home,
              strings.places,
              strings.trips,
              strings.profile,
            ];

            final bottomNav = CustomBottomNav(
              currentIndex: _index,
              onTap: _onNavTap,
              onHorizontalDragEnd: _onNavDragEnd,
              onHorizontalDragUpdateIndex: _onNavDragUpdateIndex,
              labels: titles,
              badgeCounts: [0, 0, unread, 0],
              semanticLabels: [
                titles[0],
                titles[1],
                strings.tripsUnreadSemantics(unread),
                titles[3],
              ],
              backgroundColor: theme.card,
              icons: [
                TabBuilders.home,
                TabBuilders.search,
                TabBuilders.trips,
                TabBuilders.profile,
              ],
            );

            return AppShell(
              body: Stack(
                children: [
                  PageView(
                    controller: _pageController,
                    physics: const PageScrollPhysics(),
                    onPageChanged: (value) => setState(() {
                      _index = value;
                      _lastSelectedIndex = value;
                    }),
                    children: _pages,
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    top: MediaQuery.paddingOf(context).top + 8,
                    child: ValueListenableBuilder<Map<String, dynamic>?>(
                      valueListenable:
                          PushNotificationService.instance.latestForeground,
                      builder: (context, toast, _) {
                        if (toast == null) return const SizedBox.shrink();
                        final title = (toast['title'] ?? 'Ateno').toString();
                        final body = (toast['body'] ?? '').toString();
                        return GestureDetector(
                          onTap: () => _openNotification(toast),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: theme.card,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: theme.border),
                              boxShadow: [
                                BoxShadow(
                                  color: theme.glassShadow(),
                                  blurRadius: 18,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                14,
                                12,
                                14,
                                12,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(title, style: theme.text.title),
                                  if (body.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(body, style: theme.text.caption),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
              bottomNav: bottomNav,
              bodyColor: theme.background,
            );
          },
        );
      },
    );
  }
}
