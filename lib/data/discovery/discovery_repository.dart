import 'package:flutter/foundation.dart';

import '../../core/config/app_environment.dart';
import 'business.dart';

abstract interface class DiscoveryRepository {
  List<Business> businesses({String? city, String query = ''});
  ValueListenable<Set<String>> get savedIds;
  void toggleSaved(String businessId);
  void clearSaved();
}

class DiscoveryRepositories {
  DiscoveryRepositories._();

  static final DiscoveryRepository _production =
      ProductionDiscoveryRepository();

  static DiscoveryRepository get current => AppEnvironmentConfig.allowsMockData
      ? DemoDiscoveryRepository.instance
      : _production;
}

/// Production-safe repository until the asynchronous places API adapter is
/// injected into discovery screens. It intentionally contains no seed/mock
/// listings: production displays an empty state instead of demo businesses.
class ProductionDiscoveryRepository implements DiscoveryRepository {
  final ValueNotifier<Set<String>> _saved = ValueNotifier(<String>{});

  @override
  List<Business> businesses({String? city, String query = ''}) => const [];

  @override
  ValueListenable<Set<String>> get savedIds => _saved;

  @override
  void toggleSaved(String businessId) {}

  @override
  void clearSaved() => _saved.value = <String>{};
}

class DemoDiscoveryRepository implements DiscoveryRepository {
  DemoDiscoveryRepository._();
  static final DemoDiscoveryRepository instance = DemoDiscoveryRepository._();

  final ValueNotifier<Set<String>> _saved = ValueNotifier(<String>{});

  static const _items = <Business>[
    Business(
      id: 'demo-shanghai-teahouse',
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
      id: 'demo-shanghai-clinic',
      name: LocalizedText(
        ru: 'Международная стоматология Лумин',
        zhHans: '路明国际口腔',
        en: 'Lumin International Dental',
      ),
      description: LocalizedText(
        ru: 'Демонстрационная клиника с англоязычной записью и оплатой зарубежными картами.',
        zhHans: '提供英文预约服务的演示诊所。',
        en: 'Demo clinic with English booking support.',
      ),
      category: 'Клиники',
      city: 'Шанхай',
      district: 'Цзинъань',
      chineseAddress: '上海市静安区南京西路88号',
      translatedAddress: 'Шанхай, район Цзинъань, Нанкинская западная ул., 88',
      metro: '人民广场 · People’s Square, линия 2',
      rating: 4.7,
      reviewCount: 96,
      priceRange: '¥¥¥',
      distanceKm: 2.4,
      latitude: 31.2317,
      longitude: 121.4661,
      openNow: true,
      russianSpeaking: false,
      englishSpeaking: true,
      paymentMethods: ['Alipay', 'WeChat Pay', 'Зарубежные карты'],
      tags: ['Принимают иностранцев', 'Говорят по-английски', 'Нужен паспорт'],
      requirements: BusinessRequirement(
        foreignersAccepted: true,
        passportRequired: true,
        reservationRequired: true,
      ),
    ),
    Business(
      id: 'demo-beijing-duck',
      name: LocalizedText(
        ru: 'Пекинская утка Цзиньюй',
        zhHans: '京御烤鸭',
        en: 'Jingyu Roast Duck',
      ),
      description: LocalizedText(
        ru: 'Демонстрационный ресторан пекинской кухни недалеко от Ванфуцзина.',
        zhHans: '王府井附近的演示北京菜餐厅。',
        en: 'Demo Beijing restaurant near Wangfujing.',
      ),
      category: 'Рестораны',
      city: 'Пекин',
      district: 'Дунчэн',
      chineseAddress: '北京市东城区王府井大街120号',
      translatedAddress: 'Пекин, район Дунчэн, ул. Ванфуцзин, 120',
      metro: '王府井 · Wangfujing, линия 1',
      rating: 4.6,
      reviewCount: 542,
      priceRange: '¥¥',
      distanceKm: 0.8,
      latitude: 39.9139,
      longitude: 116.4125,
      openNow: false,
      russianSpeaking: true,
      englishSpeaking: true,
      paymentMethods: ['Alipay', 'WeChat Pay', 'Наличные'],
      tags: ['Говорят по-русски', 'Принимают иностранцев', 'Нужна бронь'],
      requirements: BusinessRequirement(
        foreignersAccepted: true,
        reservationRequired: true,
      ),
    ),
  ];

  @override
  ValueListenable<Set<String>> get savedIds => _saved;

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
