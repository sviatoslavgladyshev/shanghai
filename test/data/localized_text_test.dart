import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/data/discovery/business.dart';
import 'package:mvp/features/discovery/app_language.dart';

void main() {
  test('secondaryOriginal hides duplicate locale copies', () {
    const same = LocalizedText(
      ru: 'Кириллица',
      zhHans: 'Кириллица',
      en: 'Кириллица',
    );
    expect(same.resolve(AppLanguage.ru), 'Кириллица');
    expect(same.secondaryOriginal(AppLanguage.ru), isNull);
  });

  test('secondaryOriginal shows distinct map name under preferred title', () {
    const names = LocalizedText(
      ru: 'Кириллица',
      zhHans: 'KIRILLITSA西里尔俄罗斯餐厅',
      en: 'Kirillitsa',
    );
    expect(names.resolve(AppLanguage.ru), 'Кириллица');
    expect(
      names.secondaryOriginal(AppLanguage.ru),
      'KIRILLITSA西里尔俄罗斯餐厅',
    );
    expect(names.resolve(AppLanguage.zh), 'KIRILLITSA西里尔俄罗斯餐厅');
    expect(names.secondaryOriginal(AppLanguage.zh), 'Kirillitsa');
  });
}
