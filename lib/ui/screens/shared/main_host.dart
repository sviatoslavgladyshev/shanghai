import 'package:flutter/widgets.dart';

import '../../../core/theme/theme.dart';
import '../../../features/discovery/discovery_screens.dart';
import '../../../features/platform/platform_screens.dart';
import '../../../services/push_notification_service.dart';
import '../../widgets/grids/tabs_list.dart';
import '../../widgets/navigation/nav_bottom.dart';
import '../../widgets/navigation/shell_app.dart';

class MainHost extends StatefulWidget {
  final bool animateHomeOnMount;
  final Object? previewDesigns;
  final Object? previewUsageStats;
  final Object? previewScanActivityState;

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

  @override
  State<MainHost> createState() => _MainHostState();
}

class _MainHostState extends State<MainHost> {
  static const double _kNavSwipeVelocityThreshold = 240;
  static int _lastSelectedIndex = 0;
  static bool _homeRevealConsumed = false;

  static void resetPersistedNavigation() {
    _lastSelectedIndex = 0;
    _homeRevealConsumed = false;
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

  final List<String> _titles = ['Главная', 'Места', 'Поездки', 'Профиль'];

  @override
  void initState() {
    super.initState();
    _index = _lastSelectedIndex.clamp(0, 3).toInt();
    _animateHomeOnMount =
        widget.animateHomeOnMount && !_homeRevealConsumed && _index == 0;
    if (_animateHomeOnMount) {
      _homeRevealConsumed = true;
    }
    _pageController = PageController(initialPage: _index);
    PushNotificationService.instance.onForegroundMessage = _onForegroundMessage;
  }

  @override
  void dispose() {
    if (PushNotificationService.instance.onForegroundMessage ==
        _onForegroundMessage) {
      PushNotificationService.instance.onForegroundMessage = null;
    }
    _pageController.dispose();
    super.dispose();
  }

  void _onForegroundMessage(Map<String, dynamic> notification) {
    PushNotificationService.instance.latestForeground.value = notification;
  }

  void _openNotification(Map<String, dynamic> notification) {
    PushNotificationService.instance.clearToast();
    final data = notification['data_json'];
    final deepLink = data is Map ? data['deepLink']?.toString() : null;
    final conversationId = data is Map
        ? data['conversationId']?.toString()
        : null;
    if (conversationId != null && conversationId.isNotEmpty) {
      Navigator.of(context).push(platformRoute(ConversationScreen(conversationId)));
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
    final bottomNav = CustomBottomNav(
      currentIndex: _index,
      onTap: _onNavTap,
      onHorizontalDragEnd: _onNavDragEnd,
      onHorizontalDragUpdateIndex: _onNavDragUpdateIndex,
      labels: _titles,
      backgroundColor: theme.card,
      icons: [
        TabBuilders.home,
        TabBuilders.search,
        TabBuilders.favorite,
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
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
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
  }
}
