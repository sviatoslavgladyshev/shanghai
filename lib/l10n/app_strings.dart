import 'package:flutter/widgets.dart';

class AppStrings {
  const AppStrings();

  static const AppStrings ru = AppStrings();

  static AppStrings of(BuildContext context) =>
      Localizations.of<AppStrings>(context, AppStrings) ?? ru;

  String get home => 'Главная';
  String get map => 'Карта';
  String get saved => 'Сохранённое';
  String get trips => 'Поездки';
  String get profile => 'Профиль';
  String get searchHint => 'Найти ресторан, аптеку, магазин или место';
  String get nearby => 'Рядом с вами';
  String get recommended => 'Рекомендуем';
  String get usefulInChina => 'Полезно в Китае';
  String get foreignerInfo => 'Важно для иностранцев';
  String get route => 'Построить маршрут';
  String get showDriver => 'Показать адрес водителю';
  String get save => 'Сохранить';
  String get savedAction => 'Сохранено';
}

class AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const AppStringsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'ru';

  @override
  Future<AppStrings> load(Locale locale) async => AppStrings.ru;

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppStrings> old) => false;
}
