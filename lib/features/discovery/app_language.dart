import 'package:flutter/widgets.dart';

enum AppLanguage {
  ru,
  en,
  zh;

  String get code => switch (this) {
    AppLanguage.ru => 'ru',
    AppLanguage.en => 'en',
    AppLanguage.zh => 'zh',
  };

  Locale get locale => Locale(code);

  String get displayName => switch (this) {
    AppLanguage.ru => 'Русский',
    AppLanguage.en => 'English',
    AppLanguage.zh => '简体中文',
  };

  static const supportedLocales = [
    Locale('ru'),
    Locale('en'),
    Locale('zh'),
  ];

  static AppLanguage fromCode(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'en':
      case 'english':
        return AppLanguage.en;
      case 'zh':
      case 'zh-hans':
      case 'zh_cn':
      case '简体中文':
        return AppLanguage.zh;
      case 'ru':
      case 'русский':
      default:
        return AppLanguage.ru;
    }
  }

  static AppLanguage fromDeviceLocale(Locale locale) {
    final language = locale.languageCode.toLowerCase();
    if (language == 'zh') return AppLanguage.zh;
    if (language == 'en') return AppLanguage.en;
    return AppLanguage.ru;
  }
}
