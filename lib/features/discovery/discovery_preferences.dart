import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DiscoveryPreferences extends ChangeNotifier {
  DiscoveryPreferences._();

  static final instance = DiscoveryPreferences._();

  static const _cityKey = 'discovery.profile.city';
  static const _languageKey = 'discovery.profile.language';
  static const _notificationPrefix = 'discovery.profile.notification.';

  String city = 'Шанхай';
  String language = 'Русский';
  final Map<String, bool> notifications = {
    'Изменения в поездках': true,
    'Места рядом': true,
    'Советы перед поездкой': false,
    'Новости приложения': false,
  };

  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    final preferences = await SharedPreferences.getInstance();
    city = preferences.getString(_cityKey) ?? city;
    language = preferences.getString(_languageKey) ?? language;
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

  Future<void> setLanguage(String value) async {
    language = value;
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_languageKey, value);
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
    for (final key in notifications.keys) {
      await preferences.remove('$_notificationPrefix$key');
    }
    city = 'Шанхай';
    language = 'Русский';
    notifications
      ..['Изменения в поездках'] = true
      ..['Места рядом'] = true
      ..['Советы перед поездкой'] = false
      ..['Новости приложения'] = false;
    notifyListeners();
  }
}
