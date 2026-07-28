import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../data/discovery/discovery_repository.dart';
import 'discovery_preferences.dart';

/// Device GPS for discovery “nearby” distances and city auto-select.
class UserLocation extends ChangeNotifier {
  UserLocation._();
  static final instance = UserLocation._();

  double? latitude;
  double? longitude;
  bool locating = false;
  String? lastError;
  bool get hasFix => latitude != null && longitude != null;

  static const _cityCenters = <(String, double, double)>[
    ('Шанхай', 31.2304, 121.4737),
    ('Шэньчжэнь', 22.5431, 114.0579),
  ];

  /// Request permission (if needed), read GPS, update distances + nearest city.
  Future<bool> locate({bool switchCity = true}) async {
    if (locating) return hasFix;
    locating = true;
    lastError = null;
    notifyListeners();

    try {
      final serviceOn = await Geolocator.isLocationServiceEnabled();
      if (!serviceOn) {
        lastError = 'Включите геолокацию в настройках устройства.';
        return false;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        lastError = 'Нужен доступ к геолокации, чтобы показать места рядом.';
        return false;
      }
      if (permission == LocationPermission.deniedForever) {
        lastError =
            'Геолокация запрещена. Разрешите её в Настройки → Ateno China.';
        return false;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      latitude = position.latitude;
      longitude = position.longitude;

      if (switchCity) {
        final nearest = _nearestCity(position.latitude, position.longitude);
        if (nearest != null &&
            nearest != DiscoveryPreferences.instance.city) {
          await DiscoveryPreferences.instance.setCity(nearest);
        }
      }

      DiscoveryRepositories.current.applyUserLocation(
        latitude: position.latitude,
        longitude: position.longitude,
      );
      return true;
    } catch (error) {
      lastError = 'Не удалось определить местоположение. Попробуйте ещё раз.';
      debugPrint('UserLocation: $error');
      return false;
    } finally {
      locating = false;
      notifyListeners();
    }
  }

  /// Quiet refresh when permission was already granted (no system prompt).
  Future<void> locateIfPermitted() async {
    final permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse) {
      await locate(switchCity: true);
    }
  }

  static String? _nearestCity(double lat, double lng) {
    String? best;
    var bestKm = double.infinity;
    for (final (name, cLat, cLng) in _cityCenters) {
      final km = distanceKm(lat, lng, cLat, cLng);
      if (km < bestKm) {
        bestKm = km;
        best = name;
      }
    }
    // Ignore if user is far from every known city center.
    if (bestKm > 250) return null;
    return best;
  }

  static double distanceKm(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const earthKm = 6371.0;
    final dLat = _rad(lat2 - lat1);
    final dLng = _rad(lng2 - lng1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(lat1)) *
            math.cos(_rad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return earthKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  static double _rad(double degrees) => degrees * math.pi / 180;
}
