import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/data/discovery/business.dart';
import 'package:mvp/features/platform/messaging_sheets.dart';
import 'package:mvp/l10n/app_strings.dart';

Business _business({double lat = 31.2270, double lng = 121.4920}) {
  return Business(
    id: 'b1',
    name: const LocalizedText(
      ru: 'Чайный дом Юйюань',
      zhHans: '豫园云茶馆',
      en: 'Yuyuan Tea House',
    ),
    description: const LocalizedText(ru: 'Описание', zhHans: '', en: ''),
    category: 'Кафе',
    city: 'Шанхай',
    district: 'Хуанпу',
    chineseAddress: '黄浦区方浜中路265号',
    translatedAddress: '265 Fangbang Middle Road',
    metro: '',
    rating: 4.8,
    reviewCount: 126,
    priceRange: '¥¥',
    distanceKm: 1.2,
    latitude: lat,
    longitude: lng,
    openNow: true,
    russianSpeaking: true,
    englishSpeaking: false,
    paymentMethods: const [],
    tags: const [],
    requirements: const BusinessRequirement(foreignersAccepted: true),
  );
}

bool hasRouteCoordinates(Business b) =>
    b.latitude.abs() > 0.0001 && b.longitude.abs() > 0.0001;

void main() {
  test('ManualLocationPick keeps location payload fields', () {
    const pick = ManualLocationPick(lat: 31.23, lng: 121.47, label: 'Бунд');
    expect(pick.lat, 31.23);
    expect(pick.lng, 121.47);
    expect(pick.label, 'Бунд');
  });

  test('review count localization', () {
    const s = AppStrings.ru;
    expect(s.chatBusinessReviews(1), '1 отзыв');
    expect(s.chatBusinessReviews(3), '3 отзыва');
    expect(s.chatBusinessReviews(126), '126 отзывов');
  });

  test('route action only when coordinates exist', () {
    expect(hasRouteCoordinates(_business()), isTrue);
    expect(hasRouteCoordinates(_business(lat: 0, lng: 0)), isFalse);
  });

  test('primary place-page and route labels exist', () {
    const s = AppStrings.ru;
    expect(s.chatBusinessRoute, 'Маршрут');
    expect(s.chatBusinessOpenCard, 'Страница места');
    expect(s.chatLocationSend, 'Отправить это место');
    expect(s.chatLocationTitle, 'Отправить геопозицию');
  });
}
