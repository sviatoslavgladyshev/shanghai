import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/features/discovery/app_language.dart';
import 'package:mvp/features/discovery/discovery_interests.dart';
import 'package:mvp/features/discovery/discovery_preferences.dart';
import 'package:mvp/l10n/app_strings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('interest labels map from slugs', () {
    expect(discoveryInterestLabel('cafe', AppLanguage.ru), 'Кафе');
    expect(
      discoveryInterestLabels(['food', 'hotel'], AppLanguage.ru),
      ['Еда', 'Отели'],
    );
    expect(discoveryInterestLabel('cafe', AppLanguage.en), 'Cafés');
    expect(discoveryInterestLabel('food', AppLanguage.zh), '美食');
    expect(discoveryCityLabel('Шанхай', AppLanguage.en), 'Shanghai');
    expect(discoveryCityLabel('Шанхай', AppLanguage.zh), '上海');
  });

  test('app strings expose english and chinese', () {
    expect(AppStrings.en.home, 'Home');
    expect(AppStrings.zh.home, '首页');
    expect(AppStrings.en.onboardingFinish, 'Get started');
    expect(AppStrings.zh.onboardingFinish, '开始');
    expect(AppStrings.forCode('en').profile, 'Profile');
    expect(AppStrings.forCode('zh').profile, '我的');
  });

  test('completeOnboarding stores name city interests', () async {
    final prefs = DiscoveryPreferences.instance;
    // Force reload in case a previous test left state.
    await prefs.clear();
    await prefs.completeOnboarding(
      name: 'Анна',
      destinationCity: 'Шанхай',
      categories: const ['cafe', 'attraction'],
    );

    expect(prefs.displayName, 'Анна');
    expect(prefs.city, 'Шанхай');
    expect(prefs.interestedCategories, ['cafe', 'attraction']);
    expect(prefs.interestedCategoryLabels, ['Кафе', 'Достопримечательности']);
    expect(prefs.onboardingCompleted, isTrue);
  });
}
