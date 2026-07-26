import 'package:flutter/foundation.dart';

import '../../data/platform/platform_api.dart';
import 'business.dart';

abstract interface class DiscoveryRepository {
  List<Business> businesses({String? city, String query = ''});
  List<String> get cities;
  List<String> get categories;
  ValueListenable<Set<String>> get savedIds;
  ValueListenable<int> get revision;
  Future<void> ensureLoaded({bool force = false});
  void toggleSaved(String businessId);
  void clearSaved();
}

class DiscoveryRepositories {
  DiscoveryRepositories._();

  static final LiveDiscoveryRepository _live = LiveDiscoveryRepository();

  /// Live API directory only — TestFlight / production never fall back to mocks.
  static DiscoveryRepository get current => _live;
}

class LiveDiscoveryRepository implements DiscoveryRepository {
  LiveDiscoveryRepository();

  final ValueNotifier<Set<String>> _saved = ValueNotifier(<String>{});
  final ValueNotifier<int> _revision = ValueNotifier(0);
  final _api = PlatformApi();
  List<Business> _items = const [];
  List<String> _cities = const [];
  List<String> _categories = const [];
  Future<void>? _loading;
  bool _loaded = false;

  @override
  ValueListenable<Set<String>> get savedIds => _saved;

  @override
  ValueListenable<int> get revision => _revision;

  @override
  List<String> get cities => _cities;

  @override
  List<String> get categories => _categories;

  @override
  Future<void> ensureLoaded({bool force = false}) {
    if (_loaded && !force) return Future.value();
    return _loading ??= _refresh().whenComplete(() => _loading = null);
  }

  Future<void> _refresh() async {
    try {
      final results = await Future.wait([
        _api.getPublic('/directory/businesses'),
        _api.getPublic('/directory/facets'),
      ]);
      final data = results[0];
      final facets = results[1];
      final rows = data is List ? data : const [];
      _items = rows
          .whereType<Map>()
          .map(_mapDirectoryRow)
          .toList(growable: false);
      _applyFacets(facets);
      if (_cities.isEmpty || _categories.isEmpty) {
        _deriveFacetsFromItems();
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint('Directory refresh failed: $error');
      }
      // Keep last successful snapshot; never inject mock businesses in prod.
      if (_items.isNotEmpty) {
        _deriveFacetsFromItems();
      }
    }
    _loaded = true;
    _revision.value++;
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
    final name = (row['name'] ?? 'Бизнес').toString();
    final description = (row['description'] ?? '').toString();
    final address = (row['address'] ?? '').toString();
    final city = (row['city'] ?? 'Шанхай').toString();
    final category = (row['category'] ?? 'Бизнес').toString();
    final services = row['servicesCount'] is num ? (row['servicesCount'] as num).toInt() : 0;
    final catalogs = row['catalogsCount'] is num ? (row['catalogsCount'] as num).toInt() : 0;
    final coupons = row['couponsCount'] is num ? (row['couponsCount'] as num).toInt() : 0;
    final tags = <String>[
      if (services > 0) 'Можно забронировать',
      if (catalogs > 0) 'Есть меню / каталог',
      if (coupons > 0) 'Есть купоны',
      'Принимают иностранцев',
    ];
    final verification = switch ((row['verificationState'] ?? '').toString()) {
      'APPROVED' => VerificationStatus.verified,
      'PENDING' => VerificationStatus.pending,
      _ => VerificationStatus.unverified,
    };
    return Business(
      id: row['id'].toString(),
      name: LocalizedText(ru: name, zhHans: name, en: name),
      description: LocalizedText(
        ru: description.isEmpty ? 'Бизнес на платформе Ateno' : description,
        zhHans: description,
        en: description,
      ),
      category: category,
      city: city,
      district: '',
      chineseAddress: address,
      translatedAddress: address,
      metro: row['locationName']?.toString() ?? '',
      rating: 4.8,
      reviewCount: 0,
      priceRange: '¥¥',
      distanceKm: 0,
      latitude: (row['latitude'] as num?)?.toDouble() ?? 31.2304,
      longitude: (row['longitude'] as num?)?.toDouble() ?? 121.4737,
      openNow: true,
      russianSpeaking: false,
      englishSpeaking: true,
      paymentMethods: const ['Alipay', 'WeChat Pay'],
      tags: tags,
      requirements: const BusinessRequirement(foreignersAccepted: true),
      verification: verification,
    );
  }

  @override
  List<Business> businesses({String? city, String query = ''}) {
    final needle = query.trim().toLowerCase();
    return _items.where((item) {
      final cityMatches = city == null ||
          item.city == city ||
          item.city.toLowerCase().contains(city.toLowerCase()) ||
          item.chineseAddress.toLowerCase().contains(city.toLowerCase()) ||
          item.translatedAddress.toLowerCase().contains(city.toLowerCase());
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
      return cityMatches && (needle.isEmpty || haystack.contains(needle));
    }).toList();
  }

  @override
  void toggleSaved(String businessId) {
    final next = Set<String>.from(_saved.value);
    next.contains(businessId) ? next.remove(businessId) : next.add(businessId);
    _saved.value = next;
  }

  @override
  void clearSaved() => _saved.value = <String>{};
}
