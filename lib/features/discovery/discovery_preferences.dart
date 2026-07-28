import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_language.dart';
import 'discovery_interests.dart';

class DiscoveryPreferences extends ChangeNotifier {
  DiscoveryPreferences._();

  static final instance = DiscoveryPreferences._();

  static const _cityKey = 'discovery.profile.city';
  static const _languageKey = 'discovery.profile.language';
  static const _languageLegacyKey = 'discovery.profile.language.legacy';
  static const _notificationPrefix = 'discovery.profile.notification.';
  static const _displayNameKey = 'discovery.profile.displayName';
  static const _interestsKey = 'discovery.profile.interestedCategories';
  static const _onboardingCompletedKey =
      'discovery.profile.onboardingCompleted';

  String city = 'Шанхай';
  String? displayName;
  List<String> interestedCategories = const [];
  bool onboardingCompleted = false;
  AppLanguage language = AppLanguage.ru;
  final Map<String, bool> notifications = {
    'Изменения в поездках': true,
    'Места рядом': true,
    'Советы перед поездкой': false,
    'Новости приложения': false,
  };

  bool _loaded = false;
  bool _languageTouched = false;
  bool get isLoaded => _loaded;

  /// Backwards-compatible label used by older profile rows.
  String get languageLabel => language.displayName;

  List<String> get interestedCategoryLabels =>
      discoveryInterestLabels(interestedCategories);

  Future<void> load({Locale? deviceLocale}) async {
    if (_loaded) return;
    final preferences = await SharedPreferences.getInstance();
    city = preferences.getString(_cityKey) ?? city;
    displayName = preferences.getString(_displayNameKey);
    interestedCategories = preferences.getStringList(_interestsKey) ?? const [];
    onboardingCompleted = preferences.getBool(_onboardingCompletedKey) ?? false;

    // Re-read language last so a concurrent setLanguage write wins.
    if (!_languageTouched) {
      final savedCode = preferences.getString(_languageKey);
      if (savedCode != null && savedCode.isNotEmpty) {
        language = AppLanguage.fromCode(savedCode);
      } else {
        final legacy = preferences.getString(_languageLegacyKey);
        if (legacy != null && legacy.isNotEmpty) {
          language = AppLanguage.fromCode(legacy);
        } else {
          language = AppLanguage.fromDeviceLocale(
            deviceLocale ?? WidgetsBinding.instance.platformDispatcher.locale,
          );
        }
      }
    }

    for (final key in notifications.keys.toList()) {
      notifications[key] =
          preferences.getBool('$_notificationPrefix$key') ??
          notifications[key]!;
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> setCity(String value) async {
    city = value;
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_cityKey, value);
  }

  Future<void> setDisplayName(String? value) async {
    final cleaned = value?.trim();
    displayName = (cleaned == null || cleaned.isEmpty) ? null : cleaned;
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    if (displayName == null) {
      await preferences.remove(_displayNameKey);
    } else {
      await preferences.setString(_displayNameKey, displayName!);
    }
  }

  Future<void> setInterestedCategories(List<String> values) async {
    interestedCategories = List<String>.unmodifiable(
      values.map((e) => e.trim()).where((e) => e.isNotEmpty),
    );
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(
      _interestsKey,
      interestedCategories.toList(growable: false),
    );
  }

  Future<void> setOnboardingCompleted(bool value) async {
    onboardingCompleted = value;
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_onboardingCompletedKey, value);
  }

  Future<void> completeOnboarding({
    required String name,
    required String destinationCity,
    required List<String> categories,
  }) async {
    await setDisplayName(name);
    await setCity(destinationCity);
    await setInterestedCategories(categories);
    await setOnboardingCompleted(true);
  }

  Future<void> applyRemoteProfile({
    String? name,
    String? destinationCity,
    List<String>? categories,
    bool? completed,
  }) async {
    if (name != null && name.trim().isNotEmpty) {
      await setDisplayName(name);
    }
    if (destinationCity != null && destinationCity.trim().isNotEmpty) {
      await setCity(destinationCity);
    }
    if (categories != null) {
      await setInterestedCategories(categories);
    }
    if (completed != null) {
      await setOnboardingCompleted(completed);
    }
  }

  Future<void> setLanguage(AppLanguage value) async {
    _languageTouched = true;
    language = value;
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_languageKey, value.code);
    await preferences.setString(_languageLegacyKey, value.displayName);
  }

  Future<void> setNotification(String key, bool value) async {
    notifications[key] = value;
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool('$_notificationPrefix$key', value);
  }

  Future<void> clear() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_cityKey);
    await preferences.remove(_languageKey);
    await preferences.remove(_languageLegacyKey);
    await preferences.remove(_displayNameKey);
    await preferences.remove(_interestsKey);
    await preferences.remove(_onboardingCompletedKey);
    for (final key in notifications.keys) {
      await preferences.remove('$_notificationPrefix$key');
    }
    city = 'Шанхай';
    displayName = null;
    interestedCategories = const [];
    onboardingCompleted = false;
    language = AppLanguage.ru;
    _languageTouched = false;
    notifications
      ..['Изменения в поездках'] = true
      ..['Места рядом'] = true
      ..['Советы перед поездкой'] = false
      ..['Новости приложения'] = false;
    notifyListeners();
  }
}
