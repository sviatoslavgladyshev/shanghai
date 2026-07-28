import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/theme/theme.dart';
import '../../data/discovery/discovery_repository.dart';
import '../../data/platform/platform_api.dart';
import '../../data/platform/platform_models.dart';
import '../../ui/screens/shared/main_tab_controller.dart';
import '../../ui/widgets/misc/nav_header.dart';
import 'booking_detail_screen.dart';
import 'booking_ui.dart';
import 'business_navigation.dart';
import 'messaging_screens.dart' show StartConversationScreen;
import 'platform_error_widgets.dart';
import 'platform_route.dart';

class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key});
  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  final api = PlatformApi();
  late Future<List<BookingSummary>> future;
  @override
  void initState() {
    super.initState();
    future = load();
  }

  Future<List<BookingSummary>> load() async =>
      ((await api.get('/bookings/me')) as List)
          .map((e) => BookingSummary.fromJson(Map<String, dynamic>.from(e)))
          .toList();

  Future<void> _openDetail(String id) async {
    await Navigator.push(context, platformRoute(BookingDetailScreen(id)));
  }

  Future<void> _openDirections(BookingSummary booking) async {
    final businessId = booking.businessId;
    if (businessId == null || businessId.isEmpty) return;
    final business = await DiscoveryRepositories.current.findBusinessById(
      businessId,
    );
    if (!mounted || business == null) return;
    await Navigator.push(context, BusinessNavigation.mapRoute(business));
  }

  Future<void> _openMessage(BookingSummary booking) async {
    final businessId = booking.businessId;
    if (businessId == null || businessId.isEmpty) return;
    await Navigator.push(
      context,
      platformRoute(
        StartConversationScreen(
          businessId: businessId,
          businessName: booking.businessName,
        ),
      ),
    );
  }

  void _explorePlaces() {
    Navigator.maybePop(context);
    MainTabController.selectTab(MainTabController.places);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return ColoredBox(
      color: theme.background,
      child: SafeArea(
        child: Column(
          children: [
            AppNavHeader(title: 'Бронирования'),
            Expanded(
              child: FutureBuilder(
                future: future,
                builder: (context, s) {
                  if (s.hasError) {
                    return platformErrorWidget(
                      context,
                      'Не удалось загрузить бронирования',
                      () => setState(() {
                        future = load();
                      }),
                    );
                  }
                  if (!s.hasData) return const BookingSkeletonList();
                  final data = s.data!;
                  if (data.isEmpty) {
                    return platformUnavailableFeature(
                      context,
                      icon: HugeIcons.strokeRoundedCalendar01,
                      title: 'Бронирований пока нет',
                      body:
                          'Когда вы запишетесь в заведение, подтверждения и QR появятся здесь.',
                      primaryLabel: 'Смотреть места',
                      onPrimary: _explorePlaces,
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                    itemCount: data.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 14),
                    itemBuilder: (context, index) {
                      final b = data[index];
                      return BookingPassCard(
                        key: ValueKey('booking-card-${b.id}'),
                        booking: b,
                        onOpen: () => _openDetail(b.id),
                        onShowQr: () => _openDetail(b.id),
                        onDirections: b.businessId == null
                            ? null
                            : () => _openDirections(b),
                        onMessage: b.businessId == null
                            ? null
                            : () => _openMessage(b),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
