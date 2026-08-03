import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../core/config/app_environment.dart';
import '../../data/platform/platform_api.dart';
import '../../features/discovery/discovery_interests.dart';
import '../../features/discovery/discovery_preferences.dart';
import 'business.dart';
import 'business_ranking.dart';
import 'demo_businesses.dart';

double _haversineKm(double lat1, double lng1, double lat2, double lng2) {
  const earthKm = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  return earthKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

List<Business> _withDistances(
  Iterable<Business> items, {
  double? userLat,
  double? userLng,
  bool sortByDistance = false,
}) {
  final mapped = items.map((item) {
    if (userLat == null || userLng == null) return item;
    return item.copyWith(
      distanceKm: _haversineKm(userLat, userLng, item.latitude, item.longitude),
    );
  }).toList();
  if (sortByDistance && userLat != null && userLng != null) {
    mapped.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
  }
  return mapped;
}

/// Distances beyond this are treated as “not near me” (wrong GPS / wrong city).
const double kDiscoveryNearMeMaxKm = 40;

/// GPS must be within this of the preferred city center to count as local.
const double kDiscoveryLocalFixMaxKm = 150;

bool _coordsNearPreferredCity(double lat, double lng) {
  final city = canonicalizeDiscoveryCity(DiscoveryPreferences.instance.city);
  for (final (name, cLat, cLng) in _kDiscoveryCityCenters) {
    if (name != city) continue;
    return _haversineKm(lat, lng, cLat, cLng) <= kDiscoveryLocalFixMaxKm;
  }
  return false;
}

const _kDiscoveryCityCenters = <(String, double, double)>[
  ('Шанхай', 31.2304, 121.4737),
  ('Шэньчжэнь', 22.5431, 114.0579),
  ('Пекин', 39.9042, 116.4074),
  ('Гуанчжоу', 23.1291, 113.2644),
  ('Чэнду', 30.5728, 104.0668),
];

/// Infer a metro station label from a Chinese address; never use POI/business names.
String _metroFromAddress(String address) {
  final match = RegExp(r'([\u4e00-\u9fff0-9A-Za-z]+地铁站)').firstMatch(address);
  return match?.group(1)?.trim() ?? '';
}

bool _looksChinese(String value) =>
    RegExp(r'[\u4e00-\u9fff]').hasMatch(value);

/// Fixed demo UUIDs from backend seed migrations — never treat as real listings.
bool _isCommerceDemoBusinessId(String? id) =>
    id == kDemoTeaHouseId || id == kDemoWellnessId || id == kDemoCafeId;

abstract interface class DiscoveryRepository {
  List<Business> businesses({String? city, String query = ''});

  /// Server-backed smart search (trigram + ranked). Empty query returns [].
  Future<List<Business>> searchBusinesses({
    required String query,
    String? city,
    String? category,
  });

  List<String> get cities;
  List<String> get categories;
  ValueListenable<Set<String>> get savedIds;
  ValueListenable<Set<String>> get likedIds;
  ValueListenable<int> get revision;

  /// True after the first [ensureLoaded] attempt finishes (success or failure).
  bool get isLoaded;

  Future<void> ensureLoaded({bool force = false});
  void toggleSaved(String businessId);
  void toggleLiked(String businessId);
  void clearSaved();

  /// Recompute [Business.distanceKm] from the user GPS fix and refresh listeners.
  void applyUserLocation({required double latitude, required double longitude});

  /// Resolve a business by id from the loaded directory (and network if needed).
  Future<Business?> findBusinessById(String id);
}

class DiscoveryRepositories {
  DiscoveryRepositories._();

  static final LiveDiscoveryRepository _live = LiveDiscoveryRepository();
  static final DemoDiscoveryRepository _demo = DemoDiscoveryRepository();

  /// Demo fixtures only when `APP_ENV=dev_preview`. Production/TestFlight stay live.
  static DiscoveryRepository get current =>
      AppEnvironmentConfig.allowsMockData ? _demo : _live;
}

/// Local sample directory for UI-only preview (no network).
class DemoDiscoveryRepository implements DiscoveryRepository {
  DemoDiscoveryRepository();

  final ValueNotifier<Set<String>> _saved = ValueNotifier(<String>{
    kDemoTeaHouseId,
  });
  final ValueNotifier<Set<String>> _liked = ValueNotifier(<String>{
    kDemoTeaHouseId,
  });
  final ValueNotifier<int> _revision = ValueNotifier(0);
  late List<Business> _items = List<Business>.from(kDemoBusinesses);
  double? _userLat;
  double? _userLng;
  bool _loaded = false;

  @override
  ValueListenable<Set<String>> get savedIds => _saved;

  @override
  ValueListenable<Set<String>> get likedIds => _liked;

  @override
  ValueListenable<int> get revision => _revision;

  @override
  bool get isLoaded => _loaded;

  @override
  List<String> get cities => const ['Шанхай', 'Шэньчжэнь'];

  @override
  List<String> get categories => const ['Кафе', 'Клиники'];

  @override
  Future<void> ensureLoaded({bool force = false}) async {
    if (_loaded && !force) return;
    _loaded = true;
    _revision.value++;
  }

  @override
  void applyUserLocation({
    required double latitude,
    required double longitude,
  }) {
    if (!_coordsNearPreferredCity(latitude, longitude)) {
      _userLat = null;
      _userLng = null;
      _revision.value++;
      return;
    }
    _userLat = latitude;
    _userLng = longitude;
    _items = _withDistances(_items, userLat: latitude, userLng: longitude);
    _revision.value++;
  }

  @override
  List<Business> businesses({String? city, String query = ''}) {
    final needle = query.trim().toLowerCase();
    final preferredCategories = expandInterestTokens({
      ...DiscoveryPreferences.instance.interestedCategories,
      for (final id in {..._saved.value, ..._liked.value})
        ..._items.where((b) => b.id == id).map((b) => b.category),
    });
    final filtered = _items.where((item) {
      final cityMatchesFilter =
          city == null ||
          cityMatches(item.city, city) ||
          cityMatches(item.chineseAddress, city) ||
          cityMatches(item.translatedAddress, city);
      final haystack = [
        item.name.ru,
        item.name.zhHans,
        item.name.en,
        item.category,
        item.city,
        item.district,
        item.metro,
        item.description.ru,
        ...item.tags,
      ].join(' ').toLowerCase();
      return cityMatchesFilter && (needle.isEmpty || haystack.contains(needle));
    });
    final ranked = rankBusinesses(
      filtered,
      preferredCity: city ?? DiscoveryPreferences.instance.city,
      preferredCategories: preferredCategories,
    );
    final localFix =
        _userLat != null &&
        _userLng != null &&
        _coordsNearPreferredCity(_userLat!, _userLng!);
    if (!localFix || needle.isNotEmpty) {
      return ranked;
    }
    return _withDistances(
      ranked,
      userLat: _userLat,
      userLng: _userLng,
      sortByDistance: true,
    );
  }

  @override
  Future<List<Business>> searchBusinesses({
    required String query,
    String? city,
    String? category,
  }) async {
    final needle = query.trim();
    if (needle.isEmpty) return const [];
    var results = businesses(city: city, query: needle);
    if (category != null && category.trim().isNotEmpty) {
      results = results
          .where((b) => b.category == category)
          .toList(growable: false);
    }
    return results;
  }

  @override
  void toggleSaved(String businessId) {
    final next = Set<String>.from(_saved.value);
    next.contains(businessId) ? next.remove(businessId) : next.add(businessId);
    _saved.value = next;
  }

  @override
  void toggleLiked(String businessId) {
    final next = Set<String>.from(_liked.value);
    final liked = next.contains(businessId);
    if (liked) {
      next.remove(businessId);
    } else {
      next.add(businessId);
    }
    _liked.value = next;
    _items = _items
        .map((b) {
          if (b.id != businessId) return b;
          final delta = liked ? -1 : 1;
          return b.copyWith(likeCount: (b.likeCount + delta).clamp(0, 1 << 30));
        })
        .toList(growable: false);
    _revision.value++;
  }

  @override
  void clearSaved() => _saved.value = <String>{};

  @override
  Future<Business?> findBusinessById(String id) async {
    await ensureLoaded();
    for (final item in _items) {
      if (item.id == id) return item;
    }
    return null;
  }
}

class LiveDiscoveryRepository implements DiscoveryRepository {
  LiveDiscoveryRepository();

  final ValueNotifier<Set<String>> _saved = ValueNotifier(<String>{});
  final ValueNotifier<Set<String>> _liked = ValueNotifier(<String>{});
  final ValueNotifier<int> _revision = ValueNotifier(0);
  final _api = PlatformApi();
  List<Business> _items = const [];
  List<String> _cities = const [];
  List<String> _categories = const [];
  Future<void>? _loading;
  bool _loaded = false;
  bool _socialHydrated = false;
  double? _userLat;
  double? _userLng;

  @override
  ValueListenable<Set<String>> get savedIds => _saved;

  @override
  ValueListenable<Set<String>> get likedIds => _liked;

  @override
  ValueListenable<int> get revision => _revision;

  @override
  bool get isLoaded => _loaded;

  @override
  List<String> get cities => _cities;

  @override
  List<String> get categories => _categories;

  @override
  Future<void> ensureLoaded({bool force = false}) {
    if (_loaded && !force) {
      _hydrateSocial();
      return Future.value();
    }
    return _loading ??= _refresh().whenComplete(() => _loading = null);
  }

  Future<void> _refresh() async {
    try {
      final results = await Future.wait([
        _api.getPublic(
          '/directory/businesses',
          query: {'sort': 'ranked', 'limit': '50'},
        ),
        _api.getPublic('/directory/facets'),
      ]);
      final data = results[0];
      final facets = results[1];
      final rows = data is List ? data : const [];
      _items = rows
          .whereType<Map>()
          .where((row) => !_isCommerceDemoBusinessId(row['id']?.toString()))
          .map(_mapDirectoryRow)
          .toList(growable: false);
      _applyFacets(facets);
      if (_cities.isEmpty || _categories.isEmpty) {
        _deriveFacetsFromItems();
      }
      await _hydrateSocial(force: true);
    } catch (error) {
      if (kDebugMode) {
        debugPrint('Directory refresh failed: $error');
      }
      if (_items.isNotEmpty) {
        _deriveFacetsFromItems();
      }
    }
    if (_userLat != null &&
        _userLng != null &&
        _coordsNearPreferredCity(_userLat!, _userLng!)) {
      _items = _withDistances(_items, userLat: _userLat, userLng: _userLng);
    } else {
      _userLat = null;
      _userLng = null;
    }
    _loaded = true;
    _revision.value++;
  }

  Future<void> _hydrateSocial({bool force = false}) async {
    if (_socialHydrated && !force) return;
    try {
      final results = await Future.wait([
        _api.get('/me/business-favorites'),
        _api.get('/me/business-likes'),
      ]);
      _saved.value = _idsFromRows(results[0]);
      _liked.value = _idsFromRows(results[1]);
      _socialHydrated = true;
    } catch (error) {
      if (kDebugMode) {
        debugPrint('Social hydrate skipped: $error');
      }
    }
  }

  Set<String> _idsFromRows(dynamic data) {
    if (data is! List) return <String>{};
    return data
        .whereType<Map>()
        .map((row) => (row['id'] ?? row['business_id'] ?? '').toString())
        .where((id) => id.isNotEmpty)
        .toSet();
  }

  void _applyFacets(dynamic facets) {
    if (facets is! Map) return;
    final cities = facets['cities'];
    final categories = facets['categories'];
    if (cities is List) {
      _cities = cities
          .whereType<Map>()
          .map((row) => (row['name'] ?? '').toString().trim())
          .where((name) => name.isNotEmpty)
          .toList(growable: false);
    }
    if (categories is List) {
      _categories = categories
          .whereType<Map>()
          .map((row) => (row['name'] ?? '').toString().trim())
          .where((name) => name.isNotEmpty)
          .toList(growable: false);
    }
  }

  void _deriveFacetsFromItems() {
    final citySet = <String>{};
    final categorySet = <String>{};
    for (final item in _items) {
      if (item.city.trim().isNotEmpty) citySet.add(item.city.trim());
      if (item.category.trim().isNotEmpty) {
        categorySet.add(item.category.trim());
      }
    }
    if (_cities.isEmpty) {
      _cities = citySet.toList()..sort();
    }
    if (_categories.isEmpty) {
      _categories = categorySet.toList()..sort();
    }
  }

  Business _mapDirectoryRow(Map row) {
    final publicName = (row['name'] ?? 'Бизнес').toString().trim();
    final nameZh = _optionalString(row['nameZh']) ??
        _optionalString(row['locationName']);
    final nameEn = _optionalString(row['nameEn']);
    final description = (row['description'] ?? '').toString();
    final addressRaw = (row['address'] ?? '').toString().trim();
    final addressZhRaw = (_optionalString(row['addressZh']) ?? '').trim();
    final addressLooksChinese = _looksChinese(addressRaw);
    final addressZh = addressZhRaw.isNotEmpty
        ? addressZhRaw
        : (addressLooksChinese ? addressRaw : addressRaw);
    // Never treat Chinese AMap text as the traveler translation.
    final address = addressLooksChinese ? '' : addressRaw;
    final cityRaw = (row['city'] ?? 'Шанхай').toString();
    final canonicalCity = canonicalizeDiscoveryCity(cityRaw);
    final city = canonicalCity.isEmpty ? cityRaw : canonicalCity;
    final category = (row['category'] ?? 'Бизнес').toString();
    final district = (row['district'] ?? '').toString().trim();
    final services = row['servicesCount'] is num
        ? (row['servicesCount'] as num).toInt()
        : 0;
    final catalogs = row['catalogsCount'] is num
        ? (row['catalogsCount'] as num).toInt()
        : 0;
    final coupons = row['couponsCount'] is num
        ? (row['couponsCount'] as num).toInt()
        : 0;
    final tags = <String>[
      if (services > 0) 'Можно забронировать',
      if (catalogs > 0) 'Есть меню / каталог',
      if (coupons > 0) 'Есть купоны',
    ];
    final verification = switch ((row['verificationState'] ?? '').toString()) {
      'APPROVED' => VerificationStatus.verified,
      'PENDING' => VerificationStatus.pending,
      _ => VerificationStatus.unverified,
    };
    final zh = nameZh ?? publicName;
    final en = nameEn ?? publicName;
    final paymentRaw = row['paymentMethods'];
    final paymentMethods = paymentRaw is List
        ? paymentRaw
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList(growable: false)
        : const <String>['Alipay', 'WeChat Pay'];
    final metroStored = _optionalString(row['metro']);
    final metro = (metroStored != null && metroStored.isNotEmpty)
        ? metroStored
        : _metroFromAddress(addressZh);
    final priceRange = _optionalString(row['priceRange']) ?? '¥¥';
    final bannerUrl = _optionalString(row['bannerUrl']);
    final bannerUrlsRaw = row['bannerUrls'];
    var bannerUrls = bannerUrlsRaw is List
        ? bannerUrlsRaw
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList(growable: false)
        : const <String>[];
    if (bannerUrls.isEmpty && bannerUrl != null) {
      bannerUrls = [bannerUrl];
    }
    final metroLinesRaw = row['metroLines'];
    final metroLines = metroLinesRaw is List
        ? metroLinesRaw
              .map((e) => e is num ? e.toInt() : int.tryParse(e.toString()))
              .whereType<int>()
              .where((n) => n >= 1 && n <= 30)
              .toList(growable: false)
        : const <int>[];
    return Business(
      id: row['id'].toString(),
      name: LocalizedText(ru: publicName, zhHans: zh, en: en),
      description: LocalizedText(
        ru: description.isEmpty ? 'Бизнес на платформе Ateno' : description,
        zhHans: description,
        en: description,
      ),
      category: category,
      city: city,
      district: district,
      chineseAddress: addressZh,
      translatedAddress: address,
      metro: metro,
      rating: (row['rating'] as num?)?.toDouble() ?? 0,
      reviewCount: (row['reviewCount'] as num?)?.toInt() ?? 0,
      likeCount: (row['likeCount'] as num?)?.toInt() ?? 0,
      peerRating: (row['peerRating'] as num?)?.toDouble() ?? 0,
      peerReviewCount: (row['peerReviewCount'] as num?)?.toInt() ?? 0,
      peerLikeCount: (row['peerLikeCount'] as num?)?.toInt() ?? 0,
      score: (row['score'] as num?)?.toDouble(),
      impressions7d: (row['impressions7d'] as num?)?.toInt() ?? 0,
      clicks7d: (row['clicks7d'] as num?)?.toInt() ?? 0,
      converts7d: (row['converts7d'] as num?)?.toInt() ?? 0,
      velocity7d: (row['velocity7d'] as num?)?.toDouble() ?? 0,
      priceRange: priceRange,
      distanceKm: 0,
      latitude: (row['latitude'] as num?)?.toDouble() ?? 31.2304,
      longitude: (row['longitude'] as num?)?.toDouble() ?? 121.4737,
      openNow: row['openNow'] == true,
      russianSpeaking: row['russianSpeaking'] == true,
      englishSpeaking: row['englishSpeaking'] == true,
      paymentMethods: paymentMethods.isEmpty
          ? const ['Alipay', 'WeChat Pay']
          : paymentMethods,
      tags: tags,
      requirements: BusinessRequirement(
        foreignersAccepted: true,
        passportRequired: row['passportRequired'] == true,
        chinesePhoneRequired: row['chinesePhoneRequired'] == true,
        chineseIdRequired: row['chineseIdRequired'] == true,
        reservationRequired: row['reservationRequired'] == true,
      ),
      verification: verification,
      phone: _optionalString(row['phone']),
      telegramHandle: _optionalString(row['telegramHandle']),
      whatsappNumber: _optionalString(row['whatsappNumber']),
      wechatId: _optionalString(row['wechatId']),
      logoUrl: _optionalString(row['logoUrl']),
      bannerUrl: bannerUrl,
      bannerUrls: bannerUrls,
      metroLines: metroLines,
    );
  }

  String? _optionalString(Object? value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  void _patchLikeCount(String businessId, int delta) {
    _items = _items
        .map((b) {
          if (b.id != businessId) return b;
          return b.copyWith(likeCount: (b.likeCount + delta).clamp(0, 1 << 30));
        })
        .toList(growable: false);
    _revision.value++;
  }

  @override
  List<Business> businesses({String? city, String query = ''}) {
    final needle = query.trim().toLowerCase();
    final preferredCategories = expandInterestTokens({
      ...DiscoveryPreferences.instance.interestedCategories,
      for (final id in {..._saved.value, ..._liked.value})
        ..._items.where((b) => b.id == id).map((b) => b.category),
    });
    final filtered = _items.where((item) {
      final cityMatchesFilter =
          city == null ||
          cityMatches(item.city, city) ||
          cityMatches(item.chineseAddress, city) ||
          cityMatches(item.translatedAddress, city);
      final haystack = [
        item.name.ru,
        item.name.zhHans,
        item.name.en,
        item.category,
        item.city,
        item.district,
        item.metro,
        item.description.ru,
        ...item.tags,
      ].join(' ').toLowerCase();
      return cityMatchesFilter && (needle.isEmpty || haystack.contains(needle));
    });
    final ranked = rankBusinesses(
      filtered,
      preferredCity: city ?? DiscoveryPreferences.instance.city,
      preferredCategories: preferredCategories,
    );
    final localFix =
        _userLat != null &&
        _userLng != null &&
        _coordsNearPreferredCity(_userLat!, _userLng!);
    if (!localFix || needle.isNotEmpty) {
      return ranked;
    }
    return _withDistances(
      ranked,
      userLat: _userLat,
      userLng: _userLng,
      sortByDistance: true,
    );
  }

  @override
  Future<List<Business>> searchBusinesses({
    required String query,
    String? city,
    String? category,
  }) async {
    final needle = query.trim();
    if (needle.isEmpty) return const [];
    try {
      final params = <String, String>{
        'q': needle,
        'sort': 'ranked',
        'limit': '30',
      };
      // City is matched locally — API rows may use ZH/EN forms (e.g. 上海市).
      final categoryFilter = category?.trim();
      if (categoryFilter != null && categoryFilter.isNotEmpty) {
        params['category'] = categoryFilter;
      }
      final raw = await _api.getPublic('/directory/businesses', query: params);
      final rows = raw is List ? raw : const [];
      var items = rows
          .whereType<Map>()
          .where((row) => !_isCommerceDemoBusinessId(row['id']?.toString()))
          .map(_mapDirectoryRow)
          .toList(growable: false);
      final cityFilter = (city ?? DiscoveryPreferences.instance.city).trim();
      if (cityFilter.isNotEmpty) {
        items = items
            .where(
              (b) =>
                  cityMatches(b.city, cityFilter) ||
                  cityMatches(b.chineseAddress, cityFilter) ||
                  cityMatches(b.translatedAddress, cityFilter),
            )
            .toList(growable: false);
      }
      if (_userLat != null && _userLng != null) {
        items = _withDistances(items, userLat: _userLat, userLng: _userLng);
      }
      return items;
    } catch (error) {
      if (kDebugMode) {
        debugPrint('Directory search failed: $error');
      }
      // Offline / API error — fall back to local substring filter.
      var results = businesses(city: city, query: needle);
      if (category != null && category.trim().isNotEmpty) {
        results = results
            .where((b) => b.category == category)
            .toList(growable: false);
      }
      return results;
    }
  }

  @override
  void applyUserLocation({
    required double latitude,
    required double longitude,
  }) {
    if (!_coordsNearPreferredCity(latitude, longitude)) {
      _userLat = null;
      _userLng = null;
      _revision.value++;
      return;
    }
    _userLat = latitude;
    _userLng = longitude;
    _items = _withDistances(_items, userLat: latitude, userLng: longitude);
    _revision.value++;
  }

  @override
  void toggleSaved(String businessId) {
    final next = Set<String>.from(_saved.value);
    final wasSaved = next.contains(businessId);
    if (wasSaved) {
      next.remove(businessId);
    } else {
      next.add(businessId);
    }
    _saved.value = next;
    () async {
      try {
        if (wasSaved) {
          await _api.delete('/me/business-favorites/$businessId');
        } else {
          await _api.put('/me/business-favorites/$businessId');
        }
      } catch (error) {
        if (kDebugMode) debugPrint('Favorite sync failed: $error');
        final rollback = Set<String>.from(_saved.value);
        if (wasSaved) {
          rollback.add(businessId);
        } else {
          rollback.remove(businessId);
        }
        _saved.value = rollback;
      }
    }();
  }

  @override
  void toggleLiked(String businessId) {
    final next = Set<String>.from(_liked.value);
    final wasLiked = next.contains(businessId);
    if (wasLiked) {
      next.remove(businessId);
    } else {
      next.add(businessId);
    }
    _liked.value = next;
    _patchLikeCount(businessId, wasLiked ? -1 : 1);
    () async {
      try {
        if (wasLiked) {
          await _api.delete('/me/business-likes/$businessId');
        } else {
          await _api.put('/me/business-likes/$businessId');
        }
      } catch (error) {
        if (kDebugMode) debugPrint('Like sync failed: $error');
        final rollback = Set<String>.from(_liked.value);
        if (wasLiked) {
          rollback.add(businessId);
        } else {
          rollback.remove(businessId);
        }
        _liked.value = rollback;
        _patchLikeCount(businessId, wasLiked ? 1 : -1);
      }
    }();
  }

  @override
  void clearSaved() => _saved.value = <String>{};

  @override
  Future<Business?> findBusinessById(String id) async {
    await ensureLoaded();
    for (final item in _items) {
      if (item.id == id) return item;
    }
    try {
      final raw = await _api.getPublic('/directory/businesses/$id');
      final row = raw is Map && raw['data'] is Map
          ? Map<String, dynamic>.from(raw['data'] as Map)
          : (raw is Map ? Map<String, dynamic>.from(raw) : null);
      if (row == null || row['id'] == null) return null;
      final business = _mapDirectoryRow(row);
      _items = [..._items, business];
      _revision.value++;
      return business;
    } catch (error) {
      if (kDebugMode) {
        debugPrint('findBusinessById($id) failed: $error');
      }
      return null;
    }
  }
}
