import 'package:flutter/widgets.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/core/auth/cognito_auth_service.dart';
import 'package:mvp/features/discovery/app_language.dart';
import 'package:mvp/features/discovery/discovery_preferences.dart';
import 'package:mvp/features/discovery/discovery_screens.dart';
import 'package:mvp/features/discovery/profile_avatar_service.dart';
import 'package:mvp/l10n/app_strings.dart';
import 'package:mvp/services/push_notification_service.dart';
import 'package:mvp/services/theme_mode_service.dart';
import 'package:mvp/ui/my_app.dart';
import 'package:mvp/ui/screens/profile/settings_screen.dart';
import 'package:mvp/ui/screens/shared/main_tab_controller.dart';
import 'package:mvp/ui/widgets/buttons/toggle.dart';
import 'package:mvp/ui/widgets/profile/editable_avatar.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpProfile(WidgetTester tester) async {
  await tester.pumpWidget(const MyApp(home: DiscoveryProfileScreen()));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _pumpSettings(WidgetTester tester) async {
  await tester.pumpWidget(const MyApp(home: SettingsScreen()));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _tapKey(WidgetTester tester, Key key) async {
  final finder = find.byKey(key);
  await tester.scrollUntilVisible(
    finder,
    120,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _text(String value) => find.text(value, skipOffstage: false);

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dotenv.testLoad(
      fileInput: '''
APP_ENV=dev_preview
''',
    );
    await ThemeModeService.initialize();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'discovery.profile.language': 'ru',
    });
    await DiscoveryPreferences.instance.setLanguage(AppLanguage.ru);
    PushNotificationService.instance.permissionStatus.value =
        PushPermissionStatus.unknown;
    MainTabController.reset();
    CognitoAuthService.instance.guestModeListenable.value = true;
    CognitoAuthService.instance.authState.value =
        StartupAuthState.authenticated;
    CognitoAuthService.instance.cachedUserProfile.value = null;
    ProfileAvatarService.instance.session.value = AvatarSessionState.idle;
    await ThemeModeService.setMode(AppThemeMode.system);
  });

  group('CognitoUserProfile initials', () {
    test('latin two-word name', () {
      expect(
        const CognitoUserProfile(name: 'Sviatoslav Gladyshev').initials,
        'SG',
      );
    });

    test('cyrillic two-word name', () {
      expect(
        const CognitoUserProfile(name: 'Святослав Гладышев').initials,
        'СГ',
      );
    });

    test('single-word name uses first character', () {
      expect(const CognitoUserProfile(name: 'Святослав').initials, 'С');
      expect(const CognitoUserProfile(name: 'Madonna').initials, 'M');
    });

    test('empty name falls back to empty initials', () {
      expect(const CognitoUserProfile().initials, '');
    });

    test('email local-part used when name missing', () {
      expect(
        const CognitoUserProfile(email: 'maria@example.com').initials,
        'M',
      );
    });
  });

  group('ProfileAvatarService cache bust', () {
    test('adds version query parameter', () {
      final busted = ProfileAvatarService.withCacheBust(
        'https://cdn.example/avatar.jpg',
      );
      expect(busted.contains('v='), isTrue);
      expect(busted.startsWith('https://cdn.example/avatar.jpg'), isTrue);
    });
  });

  group('DiscoveryProfileScreen', () {
    testWidgets('guest identity shows guest name and sign-in', (tester) async {
      await _pumpProfile(tester);

      expect(find.text('Гость'), findsOneWidget);
      expect(
        find.text('Войдите, чтобы сохранять данные между устройствами'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('profile-sign-in')), findsOneWidget);
      expect(find.text('Войти'), findsWidgets);
      expect(_text('Изменить фото'), findsNothing);
    });

    testWidgets('signed-in identity shows name and email without account row', (
      tester,
    ) async {
      CognitoAuthService.instance.guestModeListenable.value = false;
      CognitoAuthService.instance.authState.value =
          StartupAuthState.authenticated;
      CognitoAuthService.instance.cachedUserProfile.value =
          const CognitoUserProfile(
            name: 'Иван Тестов',
            email: 'ivan@example.com',
          );

      await _pumpProfile(tester);
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Иван Тестов'), findsOneWidget);
      expect(find.text('ivan@example.com'), findsOneWidget);
      expect(find.byKey(const ValueKey('profile-sign-in')), findsNothing);
      expect(_text('Аккаунт'), findsNothing);
      expect(_text('Изменить фото'), findsNothing);
      expect(find.byType(EditableAvatar), findsOneWidget);
    });

    testWidgets('recently viewed and suggest place are hidden', (tester) async {
      await _pumpProfile(tester);

      expect(_text('Недавно просмотренные'), findsNothing);
      expect(_text('Предложить место'), findsNothing);
      expect(_text('Мой Ateno'), findsNothing);
    });

    testWidgets('section hierarchy and values are present', (tester) async {
      await _pumpProfile(tester);
      final scrollable = find.byType(Scrollable).first;

      Future<void> expectVisible(String label) async {
        final finder = find.text(label);
        await tester.scrollUntilVisible(finder, 80, scrollable: scrollable);
        await tester.pumpAndSettle();
        expect(finder, findsWidgets);
      }

      await expectVisible('Моя активность');
      await expectVisible('Сохранённые места');
      await expectVisible('Мои отзывы');
      await expectVisible('Поездки и сервисы');
      await expectVisible('Мои поездки');
      await expectVisible('Приложение');
      await expectVisible('Текущий город');
      await expectVisible('Шанхай');
      await expectVisible('Язык приложения');
      await expectVisible('Русский');
      await expectVisible('Оформление');
      await expectVisible('Системное');
      await expectVisible('Уведомления');
      await expectVisible('Не настроены');
      await expectVisible('Помощь и информация');
    });

    testWidgets('my trips requests trips tab', (tester) async {
      var requested = -1;
      void listener() {
        requested = MainTabController.takePendingTab() ?? -1;
      }

      MainTabController.addListener(listener);
      addTearDown(() => MainTabController.removeListener(listener));

      await _pumpProfile(tester);
      await _tapKey(tester, const ValueKey('profile-my-trips'));

      expect(requested, MainTabController.trips);
    });

    testWidgets('appearance sheet updates shared theme mode', (tester) async {
      await _pumpProfile(tester);
      await _tapKey(tester, const ValueKey('profile-appearance'));

      expect(find.text('Светлая'), findsOneWidget);
      await tester.tap(find.text('Тёмная'));
      await tester.pumpAndSettle();

      expect(ThemeModeService.mode, AppThemeMode.dark);
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(_text('Тёмное'), findsOneWidget);
    });

    testWidgets('notifications opens preferences not inbox', (tester) async {
      await _pumpProfile(tester);
      await _tapKey(tester, const ValueKey('profile-notifications'));

      expect(find.byKey(const ValueKey('profile-enable-push')), findsOneWidget);
      expect(find.text('Разрешить push-уведомления'), findsOneWidget);
      expect(find.text('Не настроены'), findsWidgets);
      expect(find.text('Изменения в поездках'), findsNothing);
    });

    testWidgets('help opens persistent FAQ content', (tester) async {
      await _pumpProfile(tester);
      await _tapKey(tester, const ValueKey('profile-help'));

      expect(find.text('Карта не определяет геопозицию'), findsOneWidget);
      await tester.tap(find.text('Карта не определяет геопозицию'));
      await tester.pumpAndSettle();

      expect(find.textContaining('службы геолокации включены'), findsOneWidget);
    });

    testWidgets('small iPhone size does not overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpProfile(tester);
      expect(tester.takeException(), isNull);
    });
  });

  group('SettingsScreen', () {
    testWidgets('guest shows sign-in without theme control', (tester) async {
      await _pumpSettings(tester);

      expect(find.byKey(const ValueKey('settings-sign-in')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('settings-create-account')),
        findsOneWidget,
      );
      expect(find.text('ОФОРМЛЕНИЕ'), findsNothing);
      expect(find.text('Удалить аккаунт'), findsNothing);
    });

    testWidgets('does not duplicate email and shows city only', (tester) async {
      CognitoAuthService.instance.guestModeListenable.value = false;
      CognitoAuthService.instance.authState.value =
          StartupAuthState.authenticated;
      CognitoAuthService.instance.cachedUserProfile.value =
          const CognitoUserProfile(name: 'Мария', email: 'maria@example.com');

      await _pumpSettings(tester);

      expect(find.text('Мария'), findsOneWidget);
      expect(find.text('maria@example.com'), findsOneWidget);
      expect(find.text('Email'), findsNothing);
      expect(find.text('Город'), findsOneWidget);
      expect(find.text('Шанхай'), findsOneWidget);
      expect(_text('Изменить фото'), findsNothing);
      expect(
        find.byKey(const ValueKey('account-editable-avatar')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('settings-sign-out')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('settings-delete-account')),
        findsOneWidget,
      );
    });

    testWidgets('avatar action sheet without existing avatar', (tester) async {
      CognitoAuthService.instance.guestModeListenable.value = false;
      CognitoAuthService.instance.authState.value =
          StartupAuthState.authenticated;
      CognitoAuthService.instance.cachedUserProfile.value =
          const CognitoUserProfile(name: 'Мария', email: 'maria@example.com');

      await _pumpSettings(tester);
      await tester.tap(find.byKey(const ValueKey('account-editable-avatar')));
      await tester.pumpAndSettle();

      expect(find.text('Сделать фото'), findsOneWidget);
      expect(find.text('Выбрать из медиатеки'), findsOneWidget);
      expect(find.text('Отмена'), findsOneWidget);
      expect(find.text('Удалить фото'), findsNothing);
    });

    testWidgets('avatar action sheet with existing avatar', (tester) async {
      CognitoAuthService.instance.guestModeListenable.value = false;
      CognitoAuthService.instance.authState.value =
          StartupAuthState.authenticated;
      CognitoAuthService.instance.cachedUserProfile.value =
          const CognitoUserProfile(
            name: 'Мария',
            email: 'maria@example.com',
            picture: 'https://example.invalid/a.jpg?v=1',
          );

      await _pumpSettings(tester);
      await tester.tap(find.byKey(const ValueKey('account-editable-avatar')));
      await tester.pumpAndSettle();

      expect(find.text('Удалить фото'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('avatar-action-delete')),
        findsOneWidget,
      );
    });

    testWidgets('upload loading overlays avatar', (tester) async {
      CognitoAuthService.instance.guestModeListenable.value = false;
      CognitoAuthService.instance.authState.value =
          StartupAuthState.authenticated;
      CognitoAuthService.instance.cachedUserProfile.value =
          const CognitoUserProfile(name: 'Мария', email: 'maria@example.com');
      ProfileAvatarService.instance.session.value = const AvatarSessionState(
        uploading: true,
      );

      await _pumpSettings(tester);
      expect(find.byType(EditableAvatar), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('AppStrings profile', () {
    test('profile and avatar copy is localized', () {
      const s = AppStrings.ru;
      expect(s.profileMyActivity, 'Моя активность');
      expect(s.profilePhotoTake, 'Сделать фото');
      expect(s.profilePhotoChooseLibrary, 'Выбрать из медиатеки');
      expect(s.profileChangePhotoSemantics, 'Изменить фото профиля');
    });
  });
}
