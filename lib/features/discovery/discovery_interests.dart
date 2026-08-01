import 'package:hugeicons/hugeicons.dart';

import 'app_language.dart';
import 'discovery_preferences.dart';

/// Interest options offered during consumer onboarding.
class DiscoveryInterest {
  final String slug;
  final String labelRu;
  final String labelEn;
  final String labelZh;
  final List<List<dynamic>> icon;
  final String imageAsset;

  const DiscoveryInterest({
    required this.slug,
    required this.labelRu,
    required this.labelEn,
    required this.labelZh,
    required this.icon,
    required this.imageAsset,
  });

  String labelFor(AppLanguage language) => switch (language) {
    AppLanguage.en => labelEn,
    AppLanguage.zh => labelZh,
    AppLanguage.ru => labelRu,
  };

  /// Russian label kept for ranking / legacy storage display fallbacks.
  String get label => labelRu;
}

const List<DiscoveryInterest> kDiscoveryInterests = [
  DiscoveryInterest(
    slug: 'food',
    labelRu: 'Еда',
    labelEn: 'Food',
    labelZh: '美食',
    icon: HugeIcons.strokeRoundedRestaurant01,
    imageAsset: 'assets/discovery/interests/food.jpg',
  ),
  DiscoveryInterest(
    slug: 'cafe',
    labelRu: 'Кафе',
    labelEn: 'Cafés',
    labelZh: '咖啡馆',
    icon: HugeIcons.strokeRoundedCoffee01,
    imageAsset: 'assets/discovery/interests/cafe.jpg',
  ),
  DiscoveryInterest(
    slug: 'hotel',
    labelRu: 'Отели',
    labelEn: 'Hotels',
    labelZh: '酒店',
    icon: HugeIcons.strokeRoundedBed,
    imageAsset: 'assets/discovery/interests/hotel.jpg',
  ),
  DiscoveryInterest(
    slug: 'attraction',
    labelRu: 'Достопримечательности',
    labelEn: 'Attractions',
    labelZh: '景点',
    icon: HugeIcons.strokeRoundedMapsLocation01,
    imageAsset: 'assets/discovery/interests/attraction.jpg',
  ),
  DiscoveryInterest(
    slug: 'health',
    labelRu: 'Здоровье',
    labelEn: 'Health',
    labelZh: '健康',
    icon: HugeIcons.strokeRoundedHospital01,
    imageAsset: 'assets/discovery/interests/health.jpg',
  ),
  DiscoveryInterest(
    slug: 'shopping',
    labelRu: 'Магазины',
    labelEn: 'Shopping',
    labelZh: '购物',
    icon: HugeIcons.strokeRoundedShoppingBag01,
    imageAsset: 'assets/discovery/interests/shopping.jpg',
  ),
  DiscoveryInterest(
    slug: 'transport',
    labelRu: 'Транспорт',
    labelEn: 'Transport',
    labelZh: '交通',
    icon: HugeIcons.strokeRoundedBus01,
    imageAsset: 'assets/discovery/interests/transport.jpg',
  ),
];

/// Canonical city ids stored in prefs / API (Russian forms for ranking match).
const List<String> kDiscoveryDestinationCities = [
  'Шанхай',
  'Шэньчжэнь',
  'Пекин',
  'Гуанчжоу',
  'Чэнду',
];

const Map<String, String> kDiscoveryDestinationCityImages = {
  'Шанхай': 'assets/discovery/cities/shanghai.jpg',
  'Шэньчжэнь': 'assets/discovery/cities/shenzhen.jpg',
  'Пекин': 'assets/discovery/cities/beijing.jpg',
  'Гуанчжоу': 'assets/discovery/cities/guangzhou.jpg',
  'Чэнду': 'assets/discovery/cities/chengdu.jpg',
};

const Map<String, String> _kCityLabelsEn = {
  'Шанхай': 'Shanghai',
  'Шэньчжэнь': 'Shenzhen',
  'Пекин': 'Beijing',
  'Гуанчжоу': 'Guangzhou',
  'Чэнду': 'Chengdu',
};

const Map<String, String> _kCityLabelsZh = {
  'Шанхай': '上海',
  'Шэньчжэнь': '深圳',
  'Пекин': '北京',
  'Гуанчжоу': '广州',
  'Чэнду': '成都',
};

/// Aliases (any script/casing) → canonical Russian city id used in prefs.
const Map<String, String> _kCityAliases = {
  'шанхай': 'Шанхай',
  'shanghai': 'Шанхай',
  '上海': 'Шанхай',
  '上海市': 'Шанхай',
  'шэньчжэнь': 'Шэньчжэнь',
  'shenzhen': 'Шэньчжэнь',
  '深圳': 'Шэньчжэнь',
  '深圳市': 'Шэньчжэнь',
  'пекин': 'Пекин',
  'beijing': 'Пекин',
  '北京': 'Пекин',
  '北京市': 'Пекин',
  'гуанчжоу': 'Гуанчжоу',
  'guangzhou': 'Гуанчжоу',
  '广州': 'Гуанчжоу',
  '广州市': 'Гуанчжоу',
  'чэнду': 'Чэнду',
  'chengdu': 'Чэнду',
  '成都': 'Чэнду',
  '成都市': 'Чэнду',
};

AppLanguage _activeLanguage([AppLanguage? language]) =>
    language ?? DiscoveryPreferences.instance.language;

/// Maps API/prefs city strings (RU/EN/ZH, with or without 市) to a canonical id.
String canonicalizeDiscoveryCity(String? raw) {
  final trimmed = (raw ?? '').trim();
  if (trimmed.isEmpty) return '';
  final direct = _kCityAliases[trimmed.toLowerCase()] ?? _kCityAliases[trimmed];
  if (direct != null) return direct;
  for (final entry in _kCityAliases.entries) {
    if (trimmed.contains(entry.key) ||
        trimmed.toLowerCase().contains(entry.key)) {
      return entry.value;
    }
  }
  return trimmed;
}

bool discoveryCitiesMatch(String? a, String? b) {
  final left = canonicalizeDiscoveryCity(a);
  final right = canonicalizeDiscoveryCity(b);
  if (left.isEmpty || right.isEmpty) return false;
  if (left == right) return true;
  final leftLower = left.toLowerCase();
  final rightLower = right.toLowerCase();
  return leftLower.contains(rightLower) || rightLower.contains(leftLower);
}

String discoveryCityLabel(String city, [AppLanguage? language]) {
  final canonical = canonicalizeDiscoveryCity(city);
  final lang = _activeLanguage(language);
  return switch (lang) {
    AppLanguage.en => _kCityLabelsEn[canonical] ?? canonical,
    AppLanguage.zh => _kCityLabelsZh[canonical] ?? canonical,
    AppLanguage.ru => canonical,
  };
}

String discoveryInterestLabel(String slug, [AppLanguage? language]) {
  final lang = _activeLanguage(language);
  for (final interest in kDiscoveryInterests) {
    if (interest.slug == slug) return interest.labelFor(lang);
  }
  return slug;
}

List<String> discoveryInterestLabels(
  Iterable<String> slugs, [
  AppLanguage? language,
]) {
  return slugs
      .map((slug) => discoveryInterestLabel(slug, language))
      .toList(growable: false);
}

/// Alias groups matching backend `discovery-interests.ts`.
const List<List<String>> _kInterestAliasGroups = [
  ['food', 'еда', 'ресторан', 'рестораны', '餐厅', '美食'],
  ['cafe', 'кафе', 'кофе', '咖啡', '咖啡馆'],
  ['hotel', 'отель', 'отели', '酒店'],
  [
    'attraction',
    'достопримечательности',
    'достопримечательность',
    '景点',
    'аттракцион',
  ],
  ['health', 'здоровье', 'клиника', 'клиники', 'аптека', 'аптеки', '医疗', '医院'],
  ['shopping', 'магазин', 'магазины', 'шопинг', '购物'],
  ['transport', 'транспорт', 'метро', '交通'],
];

/// Expand onboarding slugs / labels into ranking affinity tokens.
Set<String> expandInterestTokens(Iterable<String> raw) {
  final out = <String>{};
  for (final token in raw) {
    final t = token.trim().toLowerCase();
    if (t.isEmpty) continue;
    out.add(t);
    for (final group in _kInterestAliasGroups) {
      if (group.any(
        (alias) => alias == t || t.contains(alias) || alias.contains(t),
      )) {
        out.addAll(group);
      }
    }
  }
  return out;
}
