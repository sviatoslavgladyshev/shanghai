import 'package:flutter/widgets.dart';

import '../data/discovery/demo_businesses.dart';
import '../data/platform/dev_preview_platform_data.dart';
import '../features/discovery/discovery_screens.dart';
import '../features/platform/booking_flow_screen.dart';
import '../features/platform/platform_screens.dart';
import '../ui/screens/auth/auth_intro_screen.dart';
import '../ui/screens/profile/settings_screen.dart';
import '../ui/screens/shared/main_host.dart';

/// Builds a concrete screen for Flutter UI preview (no Cognito / live API).
Widget? buildDevPreview(String name) {
  switch (name.trim()) {
    case 'auth':
    case 'sign_in':
    case 'sign_up':
      return const AuthIntroScreen();
    case 'main_host':
      return const MainHost(animateHomeOnMount: true);
    case 'discovery_home':
    case 'home':
      return const DiscoveryHomeScreen();
    case 'places':
      return const DiscoveryPlacesScreen();
    case 'business_detail':
      return BusinessDetailScreen(business: kDemoBusinesses.first);
    case 'map':
      return BusinessMapScreen(business: kDemoBusinesses.first);
    case 'trips':
      return const TripsScreen();
    case 'profile':
      return const DiscoveryProfileScreen();
    case 'bookings':
      return const MyBookingsScreen();
    case 'booking_detail':
      return BookingDetailScreen(kPreviewBookingId);
    case 'booking_flow':
    case 'make_booking':
      return BookingFlowScreen(
        businessId: kPreviewBusinessId,
        businessName: 'Чайный дом Юйюань',
      );
    case 'coupons':
      return CouponDiscoveryScreen(
        businessId: kDemoTeaHouseId,
        businessName: kDemoBusinesses.first.name.resolve(),
      );
    case 'coupon_wallet':
      return const CouponWalletScreen();
    case 'messages':
      return const ConversationsScreen();
    case 'conversation':
      return ConversationScreen(kPreviewConversationId);
    case 'notifications':
      return const NotificationCenterScreen();
    case 'settings':
      return const SettingsScreen();
    case 'platform_hub':
      return const PlatformHubScreen();
    case 'saved':
      return const SavedPlacesScreen();
    default:
      return null;
  }
}

/// Navigator host so preview screens can push routes (booking detail, etc.).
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
