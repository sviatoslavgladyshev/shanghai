import 'package:flutter/foundation.dart';

import '../../core/config/app_environment.dart';
import '../../data/platform/platform_api.dart';
import 'business.dart';

abstract interface class DiscoveryRepository {
  List<Business> businesses({String? city, String query = ''});
  ValueListenable<Set<String>> get savedIds;
  ValueListenable<int> get revision;
  Future<void> ensureLoaded({bool force = false});
  void toggleSaved(String businessId);
  void clearSaved();
}

class DiscoveryRepositories {
  DiscoveryRepositories._();

  static final LiveDiscoveryRepository _live = LiveDiscoveryRepository();
  static final DemoDiscoveryRepository _demo = DemoDiscoveryRepository.instance;

  /// Always prefer live API directory so booking/coupons/messages/catalog
  /// share the same business UUIDs as business-web and admin.
  static DiscoveryRepository get current => _live;

  static DemoDiscoveryRepository get demoFallback => _demo;
}

class LiveDiscoveryRepository implements DiscoveryRepository {
  LiveDiscoveryRepository();

  final ValueNotifier<Set<String>> _saved = ValueNotifier(<String>{});
  final ValueNotifier<int> _revision = ValueNotifier(0);
  final _api = PlatformApi();
  List<Business> _items = const [];
  Future<void>? _loading;
  bool _loaded = false;

  @override
  ValueListenable<Set<String>> get savedIds => _saved;

  @override
  ValueListenable<int> get revision => _revision;

  @override
  Future<void> ensureLoaded({bool force = false}) {
    if (_loaded && !force) return Future.value();
    return _loading ??= _refresh().whenComplete(() => _loading = null);
  }

  Future<void> _refresh() async {
    try {
      final data = await _api.getPublic('/directory/businesses');
      final rows = data is List ? data : const [];
      final mapped = rows
          .whereType<Map>()
          .map(_mapDirectoryRow)
          .toList(growable: false);
      if (mapped.isNotEmpty) {
        _items = mapped;
      } else if (AppEnvironmentConfig.allowsMockData) {
        _items = DemoDiscoveryRepository.instance.businesses();
      } else {
        _items = mapped;
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint('Directory refresh failed: $error');
      }
      if (_items.isEmpty && AppEnvironmentConfig.allowsMockData) {
        _items = DemoDiscoveryRepository.instance.businesses();
      }
    }
    _loaded = true;
    _revision.value++;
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

class DemoDiscoveryRepository implements DiscoveryRepository {
  DemoDiscoveryRepository._();
  static final DemoDiscoveryRepository instance = DemoDiscoveryRepository._();

  final ValueNotifier<Set<String>> _saved = ValueNotifier(<String>{});
  final ValueNotifier<int> _revision = ValueNotifier(0);

  static const _items = <Business>[
    Business(
      id: '10000000-0000-4000-8000-000000000001',
      name: LocalizedText(
        ru: 'Чайный дом Юйюань',
        zhHans: '豫园茶馆',
        en: 'Yuyuan Tea House',
      ),
      description: LocalizedText(
        ru: 'Спокойный чайный дом рядом с садом Юйюань. Есть меню на английском.',
        zhHans: '豫园附近的传统茶馆。',
        en: 'Traditional tea house near Yuyuan Garden.',
      ),
      category: 'Кафе',
      city: 'Шанхай',
      district: 'Хуанпу',
      chineseAddress: '上海市黄浦区方浜中路265号',
      translatedAddress: 'Шанхай, район Хуанпу, ул. Фанбанчжун, 265',
      metro: '豫园 · Yuyuan Garden, линия 10/14',
      rating: 4.8,
      reviewCount: 328,
      priceRange: '¥¥',
      distanceKm: 1.2,
      latitude: 31.2272,
      longitude: 121.4921,
      openNow: true,
      russianSpeaking: false,
      englishSpeaking: true,
      paymentMethods: ['Alipay', 'WeChat Pay', 'Наличные'],
      tags: ['Принимают иностранцев', 'Рядом с метро', 'Меню на английском'],
      requirements: BusinessRequirement(foreignersAccepted: true),
    ),
    Business(
      id: '10000000-0000-4000-8000-000000000002',
      name: LocalizedText(
        ru: 'Aurora Wellness',
        zhHans: '极光养生',
        en: 'Aurora Wellness',
      ),
      description: LocalizedText(
        ru: 'Спа и wellness с записью через Ateno.',
        zhHans: '可通过 Ateno 预约的养生馆。',
        en: 'Spa and wellness bookable via Ateno.',
      ),
      category: 'Клиники',
      city: 'Шанхай',
      district: 'Цзинъань',
      chineseAddress: '上海市静安区示例路88号',
      translatedAddress: 'Шанхай, район Цзинъань, Примерная ул., 88',
      metro: '静安寺 · Jing’an Temple',
      rating: 4.7,
      reviewCount: 96,
      priceRange: '¥¥¥',
      distanceKm: 2.4,
      latitude: 31.2235,
      longitude: 121.4458,
      openNow: true,
      russianSpeaking: false,
      englishSpeaking: true,
      paymentMethods: ['Alipay', 'WeChat Pay', 'Зарубежные карты'],
      tags: ['Принимают иностранцев', 'Говорят по-английски', 'Можно забронировать'],
      requirements: BusinessRequirement(
        foreignersAccepted: true,
        passportRequired: true,
        reservationRequired: true,
      ),
    ),
  ];

  @override
  ValueListenable<Set<String>> get savedIds => _saved;

  @override
  ValueListenable<int> get revision => _revision;

  @override
  Future<void> ensureLoaded({bool force = false}) async {}

  @override
  List<Business> businesses({String? city, String query = ''}) {
    final needle = query.trim().toLowerCase();
    return _items.where((item) {
      final cityMatches = city == null || item.city == city;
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
