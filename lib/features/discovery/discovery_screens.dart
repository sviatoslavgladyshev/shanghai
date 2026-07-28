import 'dart:async';
import 'dart:ui' as ui;

import 'package:hugeicons/hugeicons.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show LightweightLiquidGlass;

import '../../core/auth/cognito_auth_service.dart';
import '../../core/config/legal_config.dart';
import '../../core/theme/theme.dart';
import '../../l10n/app_strings.dart';
import '../../data/discovery/business.dart';
import '../../data/discovery/discovery_event_tracker.dart';
import '../../data/discovery/discovery_repository.dart';
import '../../data/platform/platform_api.dart';
import '../../services/push_notification_service.dart';
import '../../services/theme_mode_service.dart';
import '../../ui/screens/auth/auth_required_prompt.dart';
import '../../ui/screens/profile/settings_screen.dart';
import '../../ui/screens/shared/main_tab_controller.dart';
import '../../ui/screens/shared/privacy_policy_screen.dart';
import '../../ui/screens/shared/terms_of_service_screen.dart';
import '../../ui/widgets/buttons/toggle.dart';
import '../../ui/widgets/loaders/custom_loader.dart';
import '../../ui/widgets/misc/slide_route.dart';
import '../../ui/widgets/modals/confirm_dialog.dart';
import '../../ui/widgets/profile/avatar_edit_flow.dart';
import '../../ui/widgets/profile/editable_avatar.dart';
import 'amap_map_view.dart';
import 'app_language.dart';
import 'discovery_interests.dart';
import 'discovery_preferences.dart';
import 'profile_avatar_service.dart';
import 'user_location.dart';
import '../platform/booking_flow_screen.dart';
import '../platform/platform_screens.dart';
import '../platform/liquid_platform_ui.dart';

part 'discovery_profile_screen.dart';

const _guides = <_GuideArticle>[
  _GuideArticle(
    title: 'Как настроить Alipay',
    icon: HugeIcons.strokeRoundedWallet01,
    intro:
        'Подготовьте приложение заранее, чтобы оплачивать покупки и транспорт сразу после приезда.',
    sections: [
      _GuideSection('Перед началом', [
        'Установите официальное приложение Alipay и зарегистрируйтесь по номеру телефона.',
        'Подготовьте паспорт и банковскую карту, которой разрешены зарубежные операции.',
        'Имя вводите так же, как оно указано в паспорте и банковских данных.',
      ]),
      _GuideSection('Настройка', [
        'Откройте раздел Account → Bank Cards и добавьте карту.',
        'Пройдите проверку личности, если приложение её запросит.',
        'Установите отдельный платёжный пароль и включите биометрию.',
      ]),
      _GuideSection('При оплате', [
        'Для оплаты покажите продавцу свой QR-код или отсканируйте код магазина.',
        'Сначала попробуйте небольшую сумму.',
        'Комиссии и доступность зарубежных карт зависят от банка и типа операции.',
      ]),
    ],
  ),
  _GuideArticle(
    title: 'Как пользоваться WeChat Pay',
    icon: HugeIcons.strokeRoundedBubbleChat,
    intro:
        'WeChat используется для общения, сервисов и оплаты, но доступность функций зависит от аккаунта.',
    sections: [
      _GuideSection('Подготовка', [
        'Установите официальный WeChat и завершите регистрацию аккаунта.',
        'Откройте Me → Services → Wallet. Названия пунктов могут отличаться.',
        'Добавьте поддерживаемую банковскую карту и подтвердите данные владельца.',
      ]),
      _GuideSection('Оплата', [
        'В магазине откройте Money или Pay и покажите платёжный код.',
        'Для QR-кода продавца используйте Scan.',
        'Не подтверждайте перевод незнакомому человеку без проверки имени и суммы.',
      ]),
    ],
  ),
  _GuideArticle(
    title: 'Как вызвать такси',
    icon: HugeIcons.strokeRoundedTaxi,
    intro:
        'Сохраните китайский адрес места назначения — водитель может не читать латиницу.',
    sections: [
      _GuideSection('До поездки', [
        'Скопируйте китайский адрес отеля или места из карточки в приложении.',
        'Заказывайте машину через встроенные транспортные сервисы Alipay или другое доступное приложение.',
        'Проверьте номер автомобиля и последние цифры номера телефона, если их просит водитель.',
      ]),
      _GuideSection('Полезные фразы', [
        '请带我去这个地址 — Пожалуйста, отвезите меня по этому адресу.',
        '请在这里停车 — Пожалуйста, остановите здесь.',
        '我不会说中文 — Я не говорю по-китайски.',
      ]),
    ],
  ),
  _GuideArticle(
    title: 'Как заказать еду',
    icon: HugeIcons.strokeRoundedScooter01,
    intro:
        'Для доставки обычно нужны точный китайский адрес, номер телефона и понятная точка передачи.',
    sections: [
      _GuideSection('Адрес доставки', [
        'Попросите отель или арендодателя написать адрес на китайском.',
        'Укажите корпус, этаж и номер комнаты отдельно.',
        'Если курьер не может подняться, выберите передачу у стойки или входа.',
      ]),
      _GuideSection('Получение заказа', [
        'Следите за сообщениями и звонками курьера.',
        'Покажите номер заказа сотруднику отеля, если доставку оставили на стойке.',
        'Проверьте аллергены и состав блюда до оплаты.',
      ]),
    ],
  ),
  _GuideArticle(
    title: 'Как купить SIM-карту',
    icon: HugeIcons.strokeRoundedSimcard01,
    intro:
        'Покупайте SIM-карту в официальном салоне оператора и возьмите с собой паспорт.',
    sections: [
      _GuideSection('В салоне', [
        'Попросите тариф с мобильным интернетом и уточните срок действия.',
        'Проверьте, поддерживает ли ваш телефон нужные диапазоны и eSIM.',
        'Попросите сотрудника активировать карту и проверить интернет на месте.',
      ]),
      _GuideSection('Фраза', [
        '我想买一张可以上网的手机卡 — Я хочу купить SIM-карту с интернетом.',
      ]),
    ],
  ),
  _GuideArticle(
    title: 'Как пользоваться метро',
    icon: HugeIcons.strokeRoundedMetro,
    intro:
        'Метро удобно для поездок по крупным городам; названия станций обычно продублированы на английском.',
    sections: [
      _GuideSection('Перед поездкой', [
        'Сохраните китайское название станции назначения и номер линии.',
        'Проверьте направление по конечной станции линии.',
        'Не выбрасывайте разовый билет до выхода.',
      ]),
      _GuideSection('На пересадке', [
        'Следуйте цвету и номеру нужной линии.',
        'Закладывайте дополнительное время: переходы между линиями могут быть длинными.',
      ]),
    ],
  ),
  _GuideArticle(
    title: 'Как зарегистрироваться в отеле',
    icon: HugeIcons.strokeRoundedHotel01,
    intro:
        'Перед бронированием уточните, принимает ли объект иностранных гостей.',
    sections: [
      _GuideSection('Что подготовить', [
        'Паспорт каждого гостя и подтверждение бронирования.',
        'Китайское название и адрес отеля.',
        'Способ оплаты и депозит, если он предусмотрен условиями бронирования.',
      ]),
      _GuideSection('При заселении', [
        'Проверьте даты, тип номера и включён ли завтрак.',
        'Попросите визитку отеля с китайским адресом для возвращения на такси.',
      ]),
    ],
  ),
  _GuideArticle(
    title: 'Как показать адрес водителю',
    icon: HugeIcons.strokeRoundedPinLocation01,
    intro:
        'Китайский адрес и название места крупным шрифтом обычно полезнее перевода или транслитерации.',
    sections: [
      _GuideSection('В приложении', [
        'Откройте карточку места.',
        'Нажмите «Показать адрес водителю».',
        'Разверните экран к водителю или скопируйте адрес в его приложение.',
      ]),
      _GuideSection('Дополнительно', [
        'Покажите ближайшую станцию метро или известный ориентир.',
        'Сохраните адрес отеля офлайн до выхода.',
      ]),
    ],
  ),
  _GuideArticle(
    title: 'Экстренные номера',
    icon: HugeIcons.strokeRoundedAmbulance,
    intro:
        'В экстренной ситуации попросите сотрудника отеля или местного жителя помочь объяснить местоположение.',
    sections: [
      _GuideSection('Подготовьтесь заранее', [
        'Сохраните контакты страховой компании и консульской службы.',
        'Держите фотографию паспорта и страхового полиса в защищённом хранилище.',
        'Сообщите близкому человеку адрес проживания и маршрут.',
      ]),
      _GuideSection('Что сообщить', [
        'Китайский адрес, ближайший ориентир и номер телефона.',
        'Тип происшествия и количество людей, которым нужна помощь.',
      ]),
    ],
  ),
  _GuideArticle(
    title: 'Что делать без китайского языка',
    icon: HugeIcons.strokeRoundedTranslate,
    intro:
        'Подготовленные адреса, скриншоты и короткие китайские фразы решают большинство бытовых ситуаций.',
    sections: [
      _GuideSection('Полезный набор', [
        'Скачайте офлайн-перевод и языковые пакеты.',
        'Храните китайские адреса отеля, работы и важных мест.',
        'Делайте скриншоты билетов, бронирований и QR-кодов.',
      ]),
      _GuideSection('Общение', [
        'Пишите короткими предложениями без сленга.',
        'Показывайте текст собеседнику и просите ответить печатным текстом.',
        'Перед оплатой визуально подтвердите сумму.',
      ]),
    ],
  ),
];

class _GuideArticle {
  final String title;
  final List<List<dynamic>> icon;
  final String intro;
  final List<_GuideSection> sections;
  const _GuideArticle({
    required this.title,
    required this.icon,
    required this.intro,
    required this.sections,
  });
}

class _GuideSection {
  final String title;
  final List<String> points;
  const _GuideSection(this.title, this.points);
}

class _GuideGroup {
  final String title;
  final String description;
  final List<List<dynamic>> icon;
  final List<String> articleTitles;

  const _GuideGroup({
    required this.title,
    required this.description,
    required this.icon,
    required this.articleTitles,
  });
}

const _guideGroups = [
  _GuideGroup(
    title: 'Деньги и оплата',
    description: 'Alipay, WeChat Pay и безопасные платежи',
    icon: HugeIcons.strokeRoundedWallet01,
    articleTitles: ['Как настроить Alipay', 'Как пользоваться WeChat Pay'],
  ),
  _GuideGroup(
    title: 'Транспорт',
    description: 'Такси, метро и адрес для водителя',
    icon: HugeIcons.strokeRoundedMetro,
    articleTitles: [
      'Как вызвать такси',
      'Как пользоваться метро',
      'Как показать адрес водителю',
    ],
  ),
  _GuideGroup(
    title: 'Связь и повседневная жизнь',
    description: 'SIM-карта, еда, отель и общение',
    icon: HugeIcons.strokeRoundedMapsGlobal01,
    articleTitles: [
      'Как заказать еду',
      'Как купить SIM-карту',
      'Как зарегистрироваться в отеле',
      'Что делать без китайского языка',
    ],
  ),
  _GuideGroup(
    title: 'Безопасность',
    description: 'Что подготовить для экстренной ситуации',
    icon: HugeIcons.strokeRoundedMedicine01,
    articleTitles: ['Экстренные номера'],
  ),
];

const double _glassControlRadius = 28;
const double _glassCardRadius = 30;

List<String> _liveCities() {
  final cities = DiscoveryRepositories.current.cities;
  if (cities.isNotEmpty) return cities;
  final fromBusinesses =
      DiscoveryRepositories.current
          .businesses()
          .map((b) => b.city.trim())
          .where((c) => c.isNotEmpty)
          .toSet()
          .toList()
        ..sort();
  return fromBusinesses;
}

List<String> _liveCategories() {
  final categories = DiscoveryRepositories.current.categories;
  if (categories.isNotEmpty) return categories;
  final fromBusinesses =
      DiscoveryRepositories.current
          .businesses()
          .map((b) => b.category.trim())
          .where((c) => c.isNotEmpty)
          .toSet()
          .toList()
        ..sort();
  return fromBusinesses;
}

String _formatDistanceKm(double km) {
  if (km <= 0) return '— км';
  if (km < 10) return '${km.toStringAsFixed(1)} км';
  return '${km.round()} км';
}

List<List<dynamic>> _categoryIcon(String category) => switch (category) {
  'Рестораны' => HugeIcons.strokeRoundedRestaurant01,
  'Кафе' => HugeIcons.strokeRoundedCafe,
  'Отели' => HugeIcons.strokeRoundedHotel01,
  'Достопримечательности' => HugeIcons.strokeRoundedDiscoverCircle,
  'Аптеки' => HugeIcons.strokeRoundedMedicine01,
  'Клиники' => HugeIcons.strokeRoundedMedicine01,
  'Магазины' => HugeIcons.strokeRoundedShoppingBag01,
  'Транспорт' => HugeIcons.strokeRoundedMetro,
  _ => HugeIcons.strokeRoundedPinLocation01,
};

List<List<dynamic>> _tagIcon(String tag) {
  final normalized = tag.toLowerCase();
  if (normalized.contains('иностран')) return HugeIcons.strokeRoundedGlobe;
  if (normalized.contains('метро')) return HugeIcons.strokeRoundedMetro;
  if (normalized.contains('по-русски')) return HugeIcons.strokeRoundedTranslate;
  if (normalized.contains('по-английски'))
    return HugeIcons.strokeRoundedTranslate;
  if (normalized.contains('паспорт')) return HugeIcons.strokeRoundedPassport;
  if (normalized.contains('бронь')) return HugeIcons.strokeRoundedCalendar01;
  if (normalized.contains('доставк')) return HugeIcons.strokeRoundedScooter01;
  if (normalized.contains('меню')) return HugeIcons.strokeRoundedBookOpen01;
  if (normalized.contains('alipay') || normalized.contains('оплат')) {
    return HugeIcons.strokeRoundedWallet01;
  }
  return HugeIcons.strokeRoundedCheckmarkCircle01;
}

class DiscoveryHomeScreen extends StatefulWidget {
  const DiscoveryHomeScreen({super.key});

  @override
  State<DiscoveryHomeScreen> createState() => _DiscoveryHomeScreenState();
}

class _DiscoveryHomeScreenState extends State<DiscoveryHomeScreen> {
  final LayerLink _cityMenuLink = LayerLink();
  String _city = 'Шанхай';
  String _query = '';
  List<Business>? _searchResults;
  bool _searchLoading = false;
  Timer? _searchDebounce;
  int _searchToken = 0;

  @override
  void initState() {
    super.initState();
    final preferences = DiscoveryPreferences.instance;
    preferences.addListener(_syncPreferences);
    preferences.load();
    _city = preferences.city;
    final repo = DiscoveryRepositories.current;
    repo.revision.addListener(_onDirectoryChanged);
    repo.ensureLoaded();
    UserLocation.instance.addListener(_onLocationChanged);
    // Soft locate when permission already granted — no prompt on cold start.
    UserLocation.instance.locateIfPermitted();
  }

  void _onDirectoryChanged() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  void _onLocationChanged() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  void _syncPreferences() {
    if (!mounted || _city == DiscoveryPreferences.instance.city) return;
    setState(() => _city = DiscoveryPreferences.instance.city);
    if (_query.trim().isNotEmpty) {
      _scheduleSearch(_query);
    }
  }

  void _onQueryChanged(String value) {
    setState(() => _query = value);
    _scheduleSearch(value);
  }

  void _scheduleSearch(String value) {
    _searchDebounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _searchResults = null;
        _searchLoading = false;
      });
      return;
    }
    setState(() => _searchLoading = true);
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      unawaited(_runSearch(trimmed));
    });
  }

  Future<void> _runSearch(String query) async {
    final token = ++_searchToken;
    final results = await DiscoveryRepositories.current.searchBusinesses(
      query: query,
      city: _city,
    );
    if (!mounted || token != _searchToken || _query.trim() != query) return;
    setState(() {
      _searchResults = results;
      _searchLoading = false;
    });
  }

  Future<void> _locateMe() async {
    final ok = await UserLocation.instance.locate(switchCity: true);
    if (!mounted) return;
    final location = UserLocation.instance;
    if (ok) {
      _message(context, 'Местоположение обновлено · места рядом пересчитаны');
    } else {
      _message(
        context,
        location.lastError ?? 'Не удалось определить местоположение',
      );
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    DiscoveryPreferences.instance.removeListener(_syncPreferences);
    DiscoveryRepositories.current.revision.removeListener(_onDirectoryChanged);
    UserLocation.instance.removeListener(_onLocationChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    DiscoveryPreferences.instance.load();
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final searching = _query.trim().isNotEmpty;
    final results = searching
        ? (_searchResults ?? const <Business>[])
        : DiscoveryRepositories.current.businesses(city: _city);
    final recommended = searching
        ? const <Business>[]
        : results.take(8).toList();
    return ColoredBox(
      color: theme.background,
      child: SafeArea(
        bottom: false,
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 132),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Сейчас в Китае', style: theme.text.caption),
                      const SizedBox(height: 2),
                      GestureDetector(
                        onTap: () => _selectCity(context),
                        child: Row(
                          children: [
                            Text(_city, style: theme.text.screenTitle),
                            const SizedBox(width: 6),
                            CompositedTransformTarget(
                              link: _cityMenuLink,
                              child: HugeIcon(
                                icon: HugeIcons.strokeRoundedArrowDown01,
                                color: theme.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                _LocateMeButton(
                  locating: UserLocation.instance.locating,
                  hasFix: UserLocation.instance.hasFix,
                  onTap: UserLocation.instance.locating ? null : _locateMe,
                ),
              ],
            ),
            const SizedBox(height: 18),
            _GlassSearchField(
              placeholder: strings.searchHint,
              onChanged: _onQueryChanged,
            ),
            const SizedBox(height: 24),
            _SectionTitle('Популярные категории'),
            const SizedBox(height: 12),
            Builder(
              builder: (context) {
                final categories = _liveCategories();
                if (categories.isEmpty) {
                  return const _EmptyCard(
                    'Категории появятся позже',
                    'Когда бизнесы присоединятся к Ateno, категории появятся здесь.',
                  );
                }
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: categories
                      .map(
                        (item) => _GlassChip(
                          label: item,
                          icon: _categoryIcon(item),
                          onTap: () => _onQueryChanged(item),
                        ),
                      )
                      .toList(),
                );
              },
            ),
            const SizedBox(height: 26),
            if (!searching) ...[
              _SectionTitle(strings.recommended),
              const SizedBox(height: 12),
              if (recommended.isEmpty)
                const _EmptyCard(
                  'Рекомендации появятся позже',
                  'Когда появятся заведения в этом городе, мы подберём лучшие.',
                )
              else
                ...recommended.map(
                  (business) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: BusinessCard(business: business),
                  ),
                ),
              const SizedBox(height: 26),
            ],
            _SectionTitle(searching ? 'Результаты поиска' : strings.nearby),
            const SizedBox(height: 12),
            if (searching && _searchLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CustomLoader(size: 28)),
              )
            else if (results.isEmpty)
              const _EmptyCard(
                'Ничего не найдено',
                'Попробуйте изменить запрос или выбрать другой город.',
              )
            else
              ...results.map(
                (business) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: BusinessCard(business: business),
                ),
              ),
            const SizedBox(height: 16),
            _SectionTitle(strings.usefulInChina),
            const SizedBox(height: 12),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.push(
                context,
                _glassPageRoute(const UsefulChinaScreen()),
              ),
              child: _GlassSurface(
                radius: _glassCardRadius,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _GlassSurface(
                          radius: AppDimens.radiusFull,
                          padding: const EdgeInsets.all(12),
                          child: HugeIcon(
                            icon: HugeIcons.strokeRoundedDiscoverCircle,
                            color: theme.accent,
                            size: 27,
                          ),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Гид по жизни и поездкам',
                                style: theme.text.title,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${_guides.length} практических инструкций',
                                style: theme.text.caption,
                              ),
                            ],
                          ),
                        ),
                        HugeIcon(
                          icon: HugeIcons.strokeRoundedArrowRight01,
                          color: theme.textSecondary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: _guideGroups
                          .map(
                            (group) => _Tag(
                              '${group.title} · ${group.articleTitles.length}',
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _selectCity(BuildContext context) async {
    final selected = await Navigator.of(context).push<String>(
      PageRouteBuilder<String>(
        opaque: false,
        barrierDismissible: true,
        transitionDuration: AppMotion.medium,
        reverseTransitionDuration: AppMotion.fast,
        pageBuilder: (context, animation, secondaryAnimation) =>
            _CityGlassPopup(
              currentCity: _city,
              anchorLink: _cityMenuLink,
              animation: CurvedAnimation(
                parent: animation,
                curve: AppMotion.emphasize,
                reverseCurve: AppMotion.exit,
              ),
            ),
      ),
    );
    if (selected != null) {
      setState(() => _city = selected);
      DiscoveryPreferences.instance.setCity(selected);
    }
  }
}

class BusinessCard extends StatefulWidget {
  final Business business;
  const BusinessCard({super.key, required this.business});

  @override
  State<BusinessCard> createState() => _BusinessCardState();
}

class _BusinessCardState extends State<BusinessCard> {
  @override
  void initState() {
    super.initState();
    DiscoveryEventTracker.instance.trackImpression(
      widget.business.id,
      surface: 'list',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final business = widget.business;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        DiscoveryEventTracker.instance.trackClick(business.id, surface: 'list');
        Navigator.push(
          context,
          _glassPageRoute(BusinessDetailScreen(business: business)),
        );
      },
      child: _GlassSurface(
        radius: _glassCardRadius,
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 92,
              height: 112,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: LinearGradient(
                  colors: [
                    theme.accent.withValues(alpha: .85),
                    theme.accentAlt.withValues(alpha: .72),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: HugeIcon(
                icon: HugeIcons.strokeRoundedPinLocation01,
                color: Color(0xFFFFFFFF),
                size: 34,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    business.name.ru,
                    style: theme.text.sectionTitle,
                    maxLines: 2,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    business.name.zhHans,
                    style: theme.text.caption.copyWith(
                      color: theme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    '★ ${business.rating} (${business.reviewCount})  ·  ♥ ${business.likeCount}  ·  ${business.priceRange}',
                    style: theme.text.caption,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${business.district} · ${_formatDistanceKm(business.distanceKm)} · ${business.metro.split('·').first}',
                    style: theme.text.caption,
                    maxLines: 1,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: business.tags
                        .take(2)
                        .map((tag) => _Tag(tag))
                        .toList(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BusinessReviewsSection extends StatefulWidget {
  final Business business;
  const _BusinessReviewsSection({required this.business});

  @override
  State<_BusinessReviewsSection> createState() =>
      _BusinessReviewsSectionState();
}

class _BusinessReviewsSectionState extends State<_BusinessReviewsSection> {
  final _api = PlatformApi();
  late Future<List<Map<String, dynamic>>> _future;
  int _draftRating = 5;
  final _bodyController = TextEditingController();
  final _focusNode = FocusNode();
  bool _submitting = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _bodyController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final data = await _api.getPublic(
      '/businesses/${widget.business.id}/reviews',
    );
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _message = null;
    });
    try {
      await _api.post(
        '/businesses/${widget.business.id}/reviews',
        body: {
          'rating': _draftRating,
          'body': _bodyController.text.trim(),
          'language': 'ru',
        },
        idempotencyKey:
            'review-${widget.business.id}-${DateTime.now().millisecondsSinceEpoch}',
      );
      _bodyController.clear();
      setState(() {
        _message = 'Отзыв сохранён';
        _future = _load();
      });
      await DiscoveryRepositories.current.ensureLoaded(force: true);
    } catch (error) {
      setState(() => _message = '$error');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Отзывы', style: theme.text.title),
        const SizedBox(height: 10),
        LiquidGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Ваша оценка', style: theme.text.label),
              const SizedBox(height: 8),
              Row(
                children: List.generate(5, (index) {
                  final value = index + 1;
                  return GestureDetector(
                    onTap: () => setState(() => _draftRating = value),
                    child: Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Text(
                        value <= _draftRating ? '★' : '☆',
                        style: theme.text.title.copyWith(color: theme.accent),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 10),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.surfaceAlt,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: EditableText(
                    controller: _bodyController,
                    focusNode: _focusNode,
                    style: theme.text.body,
                    cursorColor: theme.accent,
                    backgroundCursorColor: theme.surfaceAlt,
                    maxLines: null,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _GlassButton(
                label: _submitting ? 'Сохранение…' : 'Оставить отзыв',
                icon: HugeIcons.strokeRoundedStar,
                onTap: _submitting ? () {} : _submit,
              ),
              if (_message != null) ...[
                const SizedBox(height: 8),
                Text(_message!, style: theme.text.caption),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        FutureBuilder(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text('${snapshot.error}', style: theme.text.caption);
            }
            if (!snapshot.hasData) {
              return Text('Загрузка отзывов…', style: theme.text.caption);
            }
            final rows = snapshot.data!;
            if (rows.isEmpty) {
              return Text(
                'Пока нет отзывов — будьте первым.',
                style: theme.text.caption,
              );
            }
            return Column(
              children: rows
                  .map(
                    (row) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: LiquidGlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '★ ${row['rating']} · ${row['display_name'] ?? 'Гость'}',
                              style: theme.text.label,
                            ),
                            if ((row['body'] ?? '').toString().isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                row['body'].toString(),
                                style: theme.text.body,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ],
    );
  }
}

class _BusinessCatalogSection extends StatefulWidget {
  final String businessId;
  const _BusinessCatalogSection({required this.businessId});

  @override
  State<_BusinessCatalogSection> createState() =>
      _BusinessCatalogSectionState();
}

class _BusinessCatalogSectionState extends State<_BusinessCatalogSection> {
  final _api = PlatformApi();
  late Future<List<dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<dynamic>> _load() async {
    final data = await _api.getPublic(
      '/businesses/${widget.businessId}/catalogs',
    );
    if (data is List) return data;
    return const [];
  }

  String _text(dynamic value) {
    if (value is Map) {
      final map = value.map((k, v) => MapEntry(k.toString(), v));
      return (map['ru'] ??
              map['en'] ??
              map['zh-Hans'] ??
              (map.values.isEmpty ? '' : map.values.first) ??
              '')
          .toString();
    }
    return value?.toString() ?? '';
  }

  String _price(dynamic item) {
    final minor = item is Map ? item['price_minor'] : null;
    if (minor is! num) return '';
    final amount = minor / 100;
    final formatted = amount == amount.roundToDouble()
        ? amount.toInt().toString()
        : amount.toStringAsFixed(2);
    return '¥$formatted';
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return FutureBuilder<List<dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text('Загружаем меню…', style: theme.text.caption),
          );
        }
        if (snapshot.hasError) {
          return _GlassSurface(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            radius: _glassCardRadius,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Не удалось загрузить каталог', style: theme.text.title),
                const SizedBox(height: 6),
                Text(
                  'Проверьте соединение и попробуйте ещё раз.',
                  style: theme.text.caption,
                ),
                const SizedBox(height: 10),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _future = _load()),
                  child: Text(
                    'Повторить',
                    style: theme.text.label.copyWith(color: theme.accent),
                  ),
                ),
              ],
            ),
          );
        }
        final catalogs = snapshot.data ?? const [];
        if (catalogs.isEmpty) {
          return _GlassSurface(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            radius: _glassCardRadius,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Меню пока не опубликовано', style: theme.text.title),
                const SizedBox(height: 6),
                Text(
                  'Когда заведение добавит меню или прайс, он появится здесь.',
                  style: theme.text.caption,
                ),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final catalog in catalogs) ...[
              Text(
                _text(catalog is Map ? catalog['title'] : null).isEmpty
                    ? 'Меню / каталог'
                    : _text(catalog is Map ? catalog['title'] : null),
                style: theme.text.title,
              ),
              const SizedBox(height: 10),
              if (catalog is Map &&
                  catalog['photos'] is List &&
                  (catalog['photos'] as List).isNotEmpty)
                SizedBox(
                  height: 110,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: (catalog['photos'] as List).length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final photo = (catalog['photos'] as List)[index];
                      final url = photo is Map
                          ? photo['url']?.toString()
                          : null;
                      if (url == null || url.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.network(
                          url,
                          width: 110,
                          height: 110,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => ColoredBox(
                            color: theme.surface,
                            child: const SizedBox(width: 110, height: 110),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              if (catalog is Map && catalog['photos'] is List)
                const SizedBox(height: 12),
              for (final section
                  in (catalog is Map && catalog['sections'] is List)
                      ? catalog['sections'] as List
                      : const []) ...[
                Builder(
                  builder: (context) {
                    final items = (section is Map && section['items'] is List)
                        ? section['items'] as List
                        : const [];
                    final sectionTitle = _text(
                      section is Map ? section['title'] : null,
                    );
                    if (items.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              sectionTitle.isEmpty ? 'Раздел' : sectionTitle,
                              style: theme.text.label,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'В этом разделе пока нет позиций',
                              style: theme.text.caption,
                            ),
                          ],
                        ),
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(sectionTitle, style: theme.text.label),
                        const SizedBox(height: 6),
                        _GlassSurface(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          radius: _glassCardRadius,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final item in items)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          _text(
                                            item is Map ? item['title'] : null,
                                          ),
                                          style: theme.text.body,
                                        ),
                                      ),
                                      Text(
                                        _price(item),
                                        style: theme.text.label,
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    );
                  },
                ),
              ],
            ],
          ],
        );
      },
    );
  }
}

class BusinessDetailScreen extends StatelessWidget {
  final Business business;
  const BusinessDetailScreen({super.key, required this.business});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final repository = DiscoveryRepositories.current;
    return ColoredBox(
      color: theme.background,
      child: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _GlassHeader(
                  title: business.category,
                  onBack: () => Navigator.pop(context),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                    children: [
                      Container(
                        height: 210,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            AppDimens.radiusXL,
                          ),
                          gradient: LinearGradient(
                            colors: [theme.accent, theme.accentAlt],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: HugeIcon(
                          icon: HugeIcons.strokeRoundedCity01,
                          size: 72,
                          color: Color(0xFFFFFFFF),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(business.name.ru, style: theme.text.screenTitle),
                      const SizedBox(height: 5),
                      Text(business.name.zhHans, style: theme.text.title),
                      Text(business.name.en, style: theme.text.caption),
                      const SizedBox(height: 12),
                      Text(
                        '★ ${business.rating} · ${business.reviewCount} отзывов · ♥ ${business.likeCount}${business.peerReviewCount > 0 ? ' · B2B ★ ${business.peerRating} (${business.peerReviewCount})' : ''} · ${business.openNow ? 'Открыто' : 'Закрыто'}',
                        style: theme.text.label.copyWith(
                          color: business.openNow
                              ? theme.success
                              : theme.destructive,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(business.description.ru, style: theme.text.body),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _GlassButton(
                              label: 'Забронировать',
                              icon: HugeIcons.strokeRoundedCalendar01,
                              onTap: () => Navigator.push(
                                context,
                                platformRoute(
                                  BookingFlowScreen(
                                    businessId: business.id,
                                    businessName: business.name.ru,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _GlassButton(
                              label: 'Написать бизнесу',
                              icon: HugeIcons.strokeRoundedMessageMultiple01,
                              onTap: () => Navigator.push(
                                context,
                                platformRoute(
                                  ConversationsScreen(
                                    businessId: business.id,
                                    businessName: business.name.ru,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _GlassButton(
                        label: 'Купоны заведения',
                        icon: HugeIcons.strokeRoundedCoupon01,
                        onTap: () => Navigator.push(
                          context,
                          platformRoute(
                            CouponDiscoveryScreen(
                              businessId: business.id,
                              businessName: business.name.resolve(),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      _BusinessReviewsSection(business: business),
                      const SizedBox(height: 22),
                      _BusinessCatalogSection(businessId: business.id),
                      const SizedBox(height: 22),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _openBusinessMap(context, business),
                        child: _InfoPanel(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Адрес на китайском',
                                    style: theme.text.caption,
                                  ),
                                ),
                                HugeIcon(
                                  icon: HugeIcons.strokeRoundedMaps,
                                  color: theme.accent,
                                  size: 20,
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              business.chineseAddress,
                              style: theme.text.title,
                            ),
                            const SizedBox(height: 5),
                            Text(
                              business.translatedAddress,
                              style: theme.text.body,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Метро: ${business.metro}',
                              style: theme.text.caption,
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: _GlassButton(
                                    label: 'Копировать',
                                    icon: HugeIcons.strokeRoundedCopy01,
                                    onTap: () {
                                      Clipboard.setData(
                                        ClipboardData(
                                          text: business.chineseAddress,
                                        ),
                                      );
                                      _message(
                                        context,
                                        'Китайский адрес скопирован',
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _GlassButton(
                                    label: strings.showDriver,
                                    onTap: () => _showDriver(context, business),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 9),
                            Text(
                              'Нажмите на адрес, чтобы открыть карту',
                              style: theme.text.caption.copyWith(
                                color: theme.accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      _SectionTitle(strings.foreignerInfo),
                      const SizedBox(height: 12),
                      _InfoPanel(
                        children: [
                          _Requirement(
                            'Принимают иностранцев',
                            business.requirements.foreignersAccepted,
                          ),
                          _Requirement(
                            'Нужен паспорт',
                            business.requirements.passportRequired,
                          ),
                          _Requirement(
                            'Нужен китайский номер',
                            business.requirements.chinesePhoneRequired,
                          ),
                          _Requirement(
                            'Нужен китайский ID',
                            business.requirements.chineseIdRequired,
                          ),
                          _Requirement(
                            'Говорят по-русски',
                            business.russianSpeaking,
                          ),
                          _Requirement(
                            'Говорят по-английски',
                            business.englishSpeaking,
                          ),
                          _Requirement(
                            'Нужна предварительная бронь',
                            business.requirements.reservationRequired,
                          ),
                          const SizedBox(height: 8),
                          Text('Способы оплаты', style: theme.text.label),
                          const SizedBox(height: 10),
                          _PaymentMethods(methods: business.paymentMethods),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: ValueListenableBuilder<Set<String>>(
                  valueListenable: repository.savedIds,
                  builder: (context, saved, _) =>
                      ValueListenableBuilder<Set<String>>(
                        valueListenable: repository.likedIds,
                        builder: (context, liked, _) =>
                            ValueListenableBuilder<int>(
                              valueListenable: repository.revision,
                              builder: (context, _, child) {
                                final matches = repository.businesses().where(
                                  (b) => b.id == business.id,
                                );
                                final live = matches.isEmpty
                                    ? business
                                    : matches.first;
                                return Row(
                                  children: [
                                    Expanded(
                                      child: _GlassButton(
                                        label: strings.route,
                                        icon: HugeIcons.strokeRoundedRoute01,
                                        onTap: () =>
                                            _openBusinessMap(context, business),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    _GlassIconButton(
                                      label: 'Нравится (${live.likeCount})',
                                      icon: liked.contains(business.id)
                                          ? HugeIcons.strokeRoundedFavourite
                                          : HugeIcons.strokeRoundedFavourite,
                                      onTap: () {
                                        final wasLiked = liked.contains(
                                          business.id,
                                        );
                                        repository.toggleLiked(business.id);
                                        if (!wasLiked) {
                                          DiscoveryEventTracker.instance
                                              .trackConvert(
                                                business.id,
                                                'like',
                                              );
                                        }
                                      },
                                    ),
                                    const SizedBox(width: 8),
                                    _GlassIconButton(
                                      label: strings.save,
                                      icon: saved.contains(business.id)
                                          ? HugeIcons.strokeRoundedBookmark02
                                          : HugeIcons.strokeRoundedBookmark01,
                                      onTap: () {
                                        final wasSaved = saved.contains(
                                          business.id,
                                        );
                                        repository.toggleSaved(business.id);
                                        if (!wasSaved) {
                                          DiscoveryEventTracker.instance
                                              .trackConvert(
                                                business.id,
                                                'favorite',
                                              );
                                        }
                                      },
                                    ),
                                  ],
                                );
                              },
                            ),
                      ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DiscoveryPlacesScreen extends StatefulWidget {
  const DiscoveryPlacesScreen({super.key});

  @override
  State<DiscoveryPlacesScreen> createState() => _DiscoveryPlacesScreenState();
}

class _DiscoveryPlacesScreenState extends State<DiscoveryPlacesScreen> {
  String _query = '';
  String? _category;
  List<Business>? _searchResults;
  bool _searchLoading = false;
  Timer? _searchDebounce;
  int _searchToken = 0;

  @override
  void initState() {
    super.initState();
    DiscoveryRepositories.current.revision.addListener(_onDirectoryChanged);
    DiscoveryRepositories.current.ensureLoaded();
  }

  void _onDirectoryChanged() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  void _onQueryChanged(String value) {
    setState(() => _query = value);
    _scheduleSearch();
  }

  void _onCategoryChanged(String? category) {
    setState(() => _category = category);
    if (_query.trim().isNotEmpty) {
      _scheduleSearch();
    }
  }

  void _scheduleSearch() {
    _searchDebounce?.cancel();
    final trimmed = _query.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _searchResults = null;
        _searchLoading = false;
      });
      return;
    }
    setState(() => _searchLoading = true);
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      unawaited(_runSearch(trimmed, _category));
    });
  }

  Future<void> _runSearch(String query, String? category) async {
    final token = ++_searchToken;
    final results = await DiscoveryRepositories.current.searchBusinesses(
      query: query,
      category: category,
    );
    if (!mounted ||
        token != _searchToken ||
        _query.trim() != query ||
        _category != category) {
      return;
    }
    setState(() {
      _searchResults = results;
      _searchLoading = false;
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    DiscoveryRepositories.current.revision.removeListener(_onDirectoryChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final searching = _query.trim().isNotEmpty;
    final List<Business> businesses;
    if (searching) {
      businesses = _searchResults ?? const <Business>[];
    } else {
      final matches = DiscoveryRepositories.current.businesses();
      businesses = _category == null
          ? matches
          : matches.where((item) => item.category == _category).toList();
    }

    return SafeArea(
      bottom: false,
      child: AnimatedBuilder(
        animation: DiscoveryPreferences.instance,
        builder: (context, _) {
          final strings = AppStrings.forCode(
            DiscoveryPreferences.instance.language.code,
          );
          return ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 120),
            children: [
              Text(strings.places, style: theme.text.screenTitle),
              const SizedBox(height: 6),
              Text(strings.searchHint, style: theme.text.caption),
              const SizedBox(height: 18),
              _GlassSearchField(
                placeholder: strings.searchHint,
                onChanged: _onQueryChanged,
              ),
              const SizedBox(height: 11),
              SizedBox(
                height: 52,
                child: Builder(
                  builder: (context) {
                    final categories = _liveCategories();
                    return ListView.separated(
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      itemCount: categories.length + 1,
                      separatorBuilder: (context, index) =>
                          const SizedBox(width: 7),
                      itemBuilder: (context, index) {
                        final category = index == 0
                            ? null
                            : categories[index - 1];
                        return Align(
                          alignment: Alignment.center,
                          child: _GlassChip(
                            label: category ?? strings.nearby,
                            icon: category == null
                                ? HugeIcons.strokeRoundedGridView
                                : _categoryIcon(category),
                            selected: _category == category,
                            onTap: () => _onCategoryChanged(category),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 13),
              _SectionTitle(
                searching && _searchLoading
                    ? strings.messagesLoading
                    : '${strings.recommended}: ${businesses.length}',
              ),
              const SizedBox(height: 10),
              if (searching && _searchLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CustomLoader(size: 28)),
                )
              else if (businesses.isEmpty)
                _EmptyCard(strings.messagesEmptyTitle, strings.searchHint)
              else
                ...businesses.map(
                  (business) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: BusinessCard(business: business),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class BusinessMapScreen extends StatefulWidget {
  final Business business;

  const BusinessMapScreen({super.key, required this.business});

  @override
  State<BusinessMapScreen> createState() => _BusinessMapScreenState();
}

class _BusinessMapScreenState extends State<BusinessMapScreen> {
  final AmapMapController _mapController = AmapMapController();
  bool _buildingRoute = false;
  bool _locationReady = false;
  bool _locationFailed = false;
  bool _selectingManualOrigin = false;
  bool _manualOrigin = false;
  _MapRouteMode _routeMode = _MapRouteMode.transit;

  Business get business => widget.business;

  void _handleMapStatus(String status) {
    if (!mounted) return;
    setState(() => _buildingRoute = status == 'loading');
    switch (status) {
      case 'location_ready':
        setState(() {
          _locationReady = true;
          _locationFailed = false;
        });
      case 'manual_origin_ready':
        setState(() {
          _locationReady = true;
          _locationFailed = false;
          _selectingManualOrigin = false;
          _manualOrigin = true;
        });
      case 'select_manual_origin':
        setState(() => _selectingManualOrigin = true);
      case 'manual_origin_cancelled':
        setState(() => _selectingManualOrigin = false);
      case 'route_ready':
      case 'location_error':
        setState(() => _locationFailed = true);
      case 'location_required':
      case 'route_error':
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    if (AmapConfiguration.isConfigured) {
      return AmapMapView(
        businesses: [business],
        onBusinessSelected: (_) {},
        controller: _mapController,
        onStatusChanged: _handleMapStatus,
        onBack: () => Navigator.pop(context),
      );
    }
    return ColoredBox(
      color: theme.background,
      child: Stack(
        children: [
          if (AmapConfiguration.isConfigured)
            Positioned.fill(
              child: AmapMapView(
                businesses: [business],
                onBusinessSelected: (_) {},
                controller: _mapController,
                onStatusChanged: _handleMapStatus,
              ),
            )
          else
            SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: _InfoPanel(
                    children: [
                      HugeIcon(
                        icon: HugeIcons.strokeRoundedKey01,
                        color: theme.accent,
                        size: 32,
                      ),
                      const SizedBox(height: 12),
                      Text('Добавьте ключ AMap', style: theme.text.title),
                      const SizedBox(height: 8),
                      Text(
                        'Заполните .env.json и перезапустите приложение с '
                        '--dart-define-from-file=.env.json',
                        style: theme.text.body,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          SafeArea(
            bottom: false,
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: _MapTopBar(
                  title: business.name.ru,
                  onBack: () => Navigator.pop(context),
                ),
              ),
            ),
          ),
          if (AmapConfiguration.isConfigured)
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: _selectingManualOrigin
                      ? _ManualOriginPrompt(
                          onCancel: _mapController.cancelManualOrigin,
                        )
                      : _MapPlaceCard(
                          business: business,
                          routeMode: _routeMode,
                          onRouteModeChanged: (mode) =>
                              setState(() => _routeMode = mode),
                          routeLabel: _buildingRoute
                              ? 'Строим маршрут…'
                              : !_locationReady
                              ? 'Ждём геопозицию'
                              : 'Построить маршрут',
                          routeEnabled: _locationReady && !_buildingRoute,
                          locationFailed: _locationFailed && !_locationReady,
                          manualOrigin: _manualOrigin,
                          onManualOrigin: _mapController.enableManualOrigin,
                          onRoute: () {
                            setState(() => _buildingRoute = true);
                            _mapController.buildRoute(_routeMode.apiValue);
                          },
                        ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

enum _MapRouteMode {
  transit('Транспорт', HugeIcons.strokeRoundedMetro, 'transit'),
  walking('Пешком', HugeIcons.strokeRoundedWorkoutRun, 'walking'),
  taxi('Такси', HugeIcons.strokeRoundedTaxi, 'taxi');

  final String label;
  final List<List<dynamic>> icon;
  final String apiValue;

  const _MapRouteMode(this.label, this.icon, this.apiValue);
}

class _MapTopBar extends StatelessWidget {
  final String title;
  final VoidCallback onBack;

  const _MapTopBar({required this.title, required this.onBack});

  @override
  Widget build(BuildContext context) {
    return _MapGlassPanel(
      radius: 28,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 7, 16, 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onBack,
              child: const SizedBox(
                width: 44,
                height: 44,
                child: HugeIcon(
                  icon: HugeIcons.strokeRoundedArrowLeft01,
                  size: 25,
                ),
              ),
            ),
            const SizedBox(width: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 250),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Карта',
                    style: context.appTheme.text.caption.copyWith(
                      color: const Color(0xFF087F76),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.appTheme.text.title.copyWith(
                      color: const Color(0xFF101717),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapPlaceCard extends StatelessWidget {
  final Business business;
  final _MapRouteMode routeMode;
  final ValueChanged<_MapRouteMode> onRouteModeChanged;
  final String routeLabel;
  final bool routeEnabled;
  final bool locationFailed;
  final bool manualOrigin;
  final VoidCallback onManualOrigin;
  final VoidCallback onRoute;

  const _MapPlaceCard({
    required this.business,
    required this.routeMode,
    required this.onRouteModeChanged,
    required this.routeLabel,
    required this.routeEnabled,
    required this.locationFailed,
    required this.manualOrigin,
    required this.onManualOrigin,
    required this.onRoute,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return _MapGlassPanel(
      radius: 30,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    color: Color(0xFF147F77),
                    shape: BoxShape.circle,
                  ),
                  child: HugeIcon(
                    icon: HugeIcons.strokeRoundedPinLocation01,
                    color: Color(0xFFFFFFFF),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        business.name.ru,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.text.title.copyWith(
                          color: const Color(0xFF101717),
                        ),
                      ),
                      Text(
                        business.chineseAddress,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.text.caption.copyWith(
                          color: const Color(0xFF526666),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onManualOrigin,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: locationFailed
                      ? const Color(0xFFFFF2DB)
                      : const Color(0xBFFFFFFF),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: locationFailed
                        ? const Color(0xFFE7B65B)
                        : const Color(0xFFFFFFFF),
                  ),
                ),
                child: Row(
                  children: [
                    HugeIcon(
                      icon: manualOrigin
                          ? HugeIcons.strokeRoundedGps01
                          : locationFailed
                          ? HugeIcons.strokeRoundedGpsOff01
                          : HugeIcons.strokeRoundedGps01,
                      color: locationFailed
                          ? const Color(0xFF9A6515)
                          : const Color(0xFF147F77),
                      size: 19,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Откуда',
                            style: theme.text.caption.copyWith(
                              fontSize: 10,
                              color: const Color(0xFF647573),
                            ),
                          ),
                          Text(
                            manualOrigin
                                ? 'Точка выбрана на карте'
                                : locationFailed
                                ? 'Геопозиция недоступна'
                                : 'Моя геопозиция',
                            style: theme.text.label.copyWith(
                              color: const Color(0xFF172321),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      'Изменить',
                      style: theme.text.caption.copyWith(
                        color: const Color(0xFF147F77),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: _MapRouteMode.values.map((mode) {
                final selected = routeMode == mode;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: mode == _MapRouteMode.taxi ? 0 : 6,
                    ),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onRouteModeChanged(mode),
                      child: AnimatedContainer(
                        duration: AppMotion.fast,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: selected
                              ? const Color(0xFF147F77)
                              : const Color(0xFFE8F3F1),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            HugeIcon(
                              icon: mode.icon,
                              size: 18,
                              color: selected
                                  ? const Color(0xFFFFFFFF)
                                  : const Color(0xFF253D3A),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              mode.label,
                              maxLines: 1,
                              style: theme.text.caption.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: selected
                                    ? const Color(0xFFFFFFFF)
                                    : const Color(0xFF253D3A),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: routeEnabled ? onRoute : null,
              child: AnimatedOpacity(
                duration: AppMotion.fast,
                opacity: routeEnabled ? 1 : .55,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F3F1),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: const Color(0xFFFFFFFF)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      HugeIcon(
                        icon: HugeIcons.strokeRoundedRoute01,
                        color: Color(0xFF101717),
                        size: 19,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        routeLabel,
                        style: theme.text.button.copyWith(
                          color: const Color(0xFF101717),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ManualOriginPrompt extends StatelessWidget {
  final VoidCallback onCancel;

  const _ManualOriginPrompt({required this.onCancel});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return _MapGlassPanel(
      radius: 26,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: const BoxDecoration(
                color: Color(0xFF147F77),
                shape: BoxShape.circle,
              ),
              child: HugeIcon(
                icon: HugeIcons.strokeRoundedLocationAdd01,
                color: Color(0xFFFFFFFF),
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Выберите точку старта',
                    style: theme.text.title.copyWith(
                      color: const Color(0xFF101717),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Нажмите на нужное место на карте',
                    style: theme.text.caption.copyWith(
                      color: const Color(0xFF526666),
                    ),
                  ),
                ],
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onCancel,
              child: SizedBox(
                width: 44,
                height: 44,
                child: HugeIcon(
                  icon: HugeIcons.strokeRoundedCancel01,
                  color: theme.textSecondary,
                  size: 22,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapGlassPanel extends StatelessWidget {
  final Widget child;
  final double radius;

  const _MapGlassPanel({required this.child, required this.radius});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2B102C2A),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xE8FFFFFF), Color(0xC9EDF9F7)],
              ),
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: const Color(0xEFFFFFFF), width: 1.2),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class SavedPlacesScreen extends StatelessWidget {
  const SavedPlacesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final repo = DiscoveryRepositories.current;
    final theme = context.appTheme;
    return SafeArea(
      child: ValueListenableBuilder<Set<String>>(
        valueListenable: repo.savedIds,
        builder: (context, ids, child) {
          final items = repo
              .businesses()
              .where((item) => ids.contains(item.id))
              .toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 120),
            children: [
              Text('Сохранённое', style: theme.text.screenTitle),
              const SizedBox(height: 6),
              Text('Ваши места и будущие коллекции', style: theme.text.caption),
              const SizedBox(height: 20),
              if (items.isEmpty)
                _EmptyCard(
                  'Пока ничего нет',
                  'Сохраняйте места, чтобы быстро найти их во время поездки.',
                ),
              ...items.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: BusinessCard(business: item),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class TripsScreen extends StatefulWidget {
  const TripsScreen({super.key});

  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends State<TripsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return SafeArea(
      bottom: false,
      child: AnimatedBuilder(
        animation: DiscoveryPreferences.instance,
        builder: (context, _) {
          final localized = AppStrings.forCode(
            DiscoveryPreferences.instance.language.code,
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(localized.trips, style: theme.text.screenTitle),
                    const SizedBox(height: 4),
                    Text(
                      localized.tripsSubtitle,
                      style: theme.text.caption.copyWith(
                        color: theme.textSecondary,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _TripsGlassSwitcher(
                      index: _tab,
                      labels: [localized.messages, localized.plans],
                      onChanged: (value) => setState(() => _tab = value),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _tab == 0
                    ? const ConversationsScreen(embedded: true)
                    : const _TripsPlansPane(),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Two-segment control with a sliding liquid-glass pill — same idea as
/// [CustomBottomNav]'s track + draggable indicator.
class _TripsGlassSwitcher extends StatefulWidget {
  final int index;
  final List<String> labels;
  final ValueChanged<int> onChanged;

  const _TripsGlassSwitcher({
    required this.index,
    required this.labels,
    required this.onChanged,
  });

  @override
  State<_TripsGlassSwitcher> createState() => _TripsGlassSwitcherState();
}

class _TripsGlassSwitcherState extends State<_TripsGlassSwitcher> {
  static const double _height = 52;
  static const double _radius = 26;
  static const double _inset = 4;
  static const double _pillPressedGrowth = 1.06;

  double? _dragLeft;
  int? _pressedIndex;

  bool get _isActive => _pressedIndex != null || _dragLeft != null;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final selectedFg = theme.isDark ? AppColors.white : theme.textPrimary;
    final unselectedFg = theme.isDark
        ? AppColors.white.withValues(alpha: 0.72)
        : theme.textSecondary;
    final trackGlass = theme.isDark ? const Color(0xFF080A0D) : theme.card;

    return LayoutBuilder(
      builder: (context, constraints) {
        final barWidth = constraints.maxWidth;
        final count = widget.labels.length;
        final tabWidth = barWidth / count;
        final selectedIndex = widget.index.clamp(0, count - 1).toInt();

        final minLeft = _inset;
        final maxLeft = barWidth - tabWidth + _inset;
        final restingLeft = (selectedIndex * tabWidth + _inset).clamp(
          minLeft,
          maxLeft,
        );
        final indicatorLeft = (_dragLeft ?? restingLeft).clamp(
          minLeft,
          maxLeft,
        );

        final restPillWidth = tabWidth - (_inset * 2);
        final restPillHeight = _height - (_inset * 2);
        final currentPillWidth = _isActive
            ? restPillWidth * _pillPressedGrowth
            : restPillWidth;
        final currentPillHeight = _isActive
            ? restPillHeight * _pillPressedGrowth
            : restPillHeight;

        final pillCenterX = indicatorLeft + restPillWidth / 2;
        final pillCenterY = _height / 2;
        final currentPillLeft = pillCenterX - currentPillWidth / 2;
        final currentPillTop = pillCenterY - currentPillHeight / 2;

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragUpdate: (details) {
            final pointerLeft = (details.localPosition.dx - tabWidth / 2).clamp(
              minLeft,
              maxLeft,
            );
            setState(() => _dragLeft = pointerLeft);
            final rawIndex = ((pointerLeft - _inset) / tabWidth).round().clamp(
              0,
              count - 1,
            );
            if (rawIndex != widget.index) widget.onChanged(rawIndex);
          },
          onHorizontalDragEnd: (_) => setState(() => _dragLeft = null),
          onHorizontalDragCancel: () => setState(() => _dragLeft = null),
          child: Container(
            height: _height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_radius),
              boxShadow: [
                BoxShadow(
                  color: theme.shadow.withValues(
                    alpha: theme.isDark ? 0.42 : 0.14,
                  ),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_radius),
              border: Border.all(
                color: theme.isDark
                    ? const Color(0x52FFFFFF)
                    : theme.glassBorder,
                width: 1,
              ),
            ),
            child: LiquidGlass.withOwnLayer(
              settings: theme.cleanGlassSettings(
                thickness: 14,
                blur: 14,
                glassColor: trackGlass.withValues(
                  alpha: theme.isDark ? 0.42 : 0.72,
                ),
              ),
              shape: const LiquidRoundedSuperellipse(borderRadius: _radius),
              clipBehavior: Clip.none,
              child: Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.none,
                children: [
                  AnimatedPositioned(
                    duration: Duration(
                      milliseconds: _dragLeft != null ? 90 : 220,
                    ),
                    curve: Curves.easeOutCubic,
                    left: currentPillLeft,
                    top: currentPillTop,
                    width: currentPillWidth,
                    height: currentPillHeight,
                    child: _TripsSwitcherPill(theme: theme, pressed: _isActive),
                  ),
                  Row(
                    children: List.generate(count, (index) {
                      final selected = index == selectedIndex;
                      final pressed = _pressedIndex == index;
                      return Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => widget.onChanged(index),
                          onTapDown: (_) {
                            setState(() {
                              _pressedIndex = index;
                              _dragLeft = index * tabWidth + minLeft;
                            });
                            if (index != widget.index) {
                              widget.onChanged(index);
                            }
                          },
                          onTapCancel: () => setState(() {
                            _pressedIndex = null;
                            _dragLeft = null;
                          }),
                          onTapUp: (_) => setState(() {
                            _pressedIndex = null;
                            _dragLeft = null;
                          }),
                          child: Center(
                            child: AnimatedScale(
                              scale: pressed ? 1.06 : 1,
                              duration: const Duration(milliseconds: 140),
                              curve: pressed
                                  ? Curves.easeOut
                                  : Curves.easeOutBack,
                              child: Text(
                                widget.labels[index],
                                maxLines: 1,
                                style: theme.text.label.copyWith(
                                  color: selected ? selectedFg : unselectedFg,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TripsSwitcherPill extends StatelessWidget {
  final AppThemeData theme;
  final bool pressed;

  const _TripsSwitcherPill({required this.theme, required this.pressed});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: pressed ? 1 : 0),
      duration: const Duration(milliseconds: 200),
      curve: pressed ? Curves.easeOutBack : Curves.easeOut,
      builder: (context, t, _) {
        final settings = LiquidGlassSettings.lerp(
          theme.cleanGlassSettings(
            thickness: 16,
            blur: 14,
            glassColor: AppColors.white.withValues(
              alpha: theme.isDark ? 0.34 : 0.92,
            ),
          ),
          theme.cleanGlassSettings(
            thickness: 20,
            blur: 16,
            glassColor: AppColors.white.withValues(
              alpha: theme.isDark ? 0.44 : 0.98,
            ),
          ),
          t,
        );

        return LiquidGlass.withOwnLayer(
          settings: settings,
          shape: const LiquidRoundedSuperellipse(borderRadius: 22),
          clipBehavior: Clip.none,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.white.withValues(
                alpha: theme.isDark ? 0.12 : 0.58,
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: theme.isDark
                    ? AppColors.white.withValues(alpha: 0.72)
                    : const Color(0xFFB8C2CE).withValues(alpha: 0.78),
                width: 1,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TripsPlansPane extends StatelessWidget {
  const _TripsPlansPane();

  @override
  Widget build(BuildContext context) {
    final repository = DiscoveryRepositories.current;
    final theme = context.appTheme;

    return ValueListenableBuilder<Set<String>>(
      valueListenable: repository.savedIds,
      builder: (context, savedIds, child) {
        final savedBusinesses = repository
            .businesses()
            .where((business) => savedIds.contains(business.id))
            .toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
          children: [
            _InfoPanel(
              children: [
                Text('Мои бронирования', style: theme.text.sectionTitle),
                const SizedBox(height: 5),
                Text(
                  'Предстоящие, завершённые и отменённые записи.',
                  style: theme.text.caption,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: _GlassButton(
                    label: 'Открыть бронирования',
                    icon: HugeIcons.strokeRoundedCalendar01,
                    onTap: () => Navigator.push(
                      context,
                      platformRoute(const MyBookingsScreen()),
                    ),
                  ),
                ),
              ],
            ),
            // Trip planning is not wired yet — keep for a later release.
            //             const SizedBox(height: 12),
            //             _InfoPanel(
            //               children: [
            //                 Row(
            //                   children: [
            //                     HugeIcon(
            //                       icon: HugeIcons.strokeRoundedLuggage01,
            //                       color: theme.accent,
            //                       size: 28,
            //                     ),
            //                     const SizedBox(width: 12),
            //                     Expanded(
            //                       child: Column(
            //                         crossAxisAlignment: CrossAxisAlignment.start,
            //                         children: [
            //                           Text(
            //                             'Спланировать поездку',
            //                             style: theme.text.sectionTitle,
            //                           ),
            //                           const SizedBox(height: 4),
            //                           Text(
            //                             'Добавьте город, даты, отель и места по дням.',
            //                             style: theme.text.caption,
            //                           ),
            //                         ],
            //                       ),
            //                     ),
            //                   ],
            //                 ),
            //                 const SizedBox(height: 14),
            //                 SizedBox(
            //                   width: double.infinity,
            //                   child: _GlassButton(
            //                     label: 'Создать поездку',
            //                     onTap: () => _message(
            //                       context,
            //                       'Создание поездки будет подключено к общему backend.',
            //                     ),
            //                   ),
            //                 ),
            //               ],
            //             ),
            const SizedBox(height: 28),
            Row(
              children: [
                Expanded(
                  child: Text('Сохранённые места', style: theme.text.title),
                ),
                Text('${savedBusinesses.length}', style: theme.text.caption),
              ],
            ),
            const SizedBox(height: 12),
            if (savedBusinesses.isEmpty)
              const _EmptyCard(
                'Пока ничего нет',
                'Сохраняйте места из каталога — они появятся здесь и их можно будет добавить в поездку.',
              )
            else
              ...savedBusinesses.map(
                (business) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: BusinessCard(business: business),
                ),
              ),
          ],
        );
      },
    );
  }
}

class UsefulChinaScreen extends StatelessWidget {
  const UsefulChinaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return ColoredBox(
      color: theme.background,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _GlassHeader(
              title: 'Полезно в Китае',
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                children: [
                  _GlassSurface(
                    radius: _glassCardRadius,
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        HugeIcon(
                          icon: HugeIcons.strokeRoundedBook02,
                          color: theme.accent,
                          size: 34,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Практический гид',
                                style: theme.text.sectionTitle,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Короткие инструкции для оплаты, транспорта, '
                                'связи, быта и сложных ситуаций.',
                                style: theme.text.body,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  ..._guideGroups.map((group) {
                    final articles = _guides
                        .where(
                          (article) =>
                              group.articleTitles.contains(article.title),
                        )
                        .toList();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              HugeIcon(
                                icon: group.icon,
                                color: theme.accent,
                                size: 22,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  group.title,
                                  style: theme.text.title,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(group.description, style: theme.text.caption),
                          const SizedBox(height: 10),
                          ...articles.map(
                            (article) => _GlassListRow(
                              icon: article.icon,
                              label: article.title,
                              onTap: () => Navigator.push(
                                context,
                                _glassPageRoute(
                                  _GuideArticleScreen(article: article),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GuideArticleScreen extends StatelessWidget {
  final _GuideArticle article;
  const _GuideArticleScreen({required this.article});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return ColoredBox(
      color: theme.background,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _GlassHeader(
              title: 'Полезно в Китае',
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                children: [
                  _GlassSurface(
                    radius: _glassCardRadius,
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _GlassSurface(
                          radius: AppDimens.radiusFull,
                          padding: const EdgeInsets.all(14),
                          child: HugeIcon(
                            icon: article.icon,
                            size: 30,
                            color: theme.accent,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(article.title, style: theme.text.screenTitle),
                        const SizedBox(height: 10),
                        Text(article.intro, style: theme.text.body),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  ...article.sections.map(
                    (section) => Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _GlassSurface(
                        radius: _glassCardRadius,
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(section.title, style: theme.text.title),
                            const SizedBox(height: 12),
                            ...section.points.indexed.map(
                              (entry) => Padding(
                                padding: const EdgeInsets.only(bottom: 11),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 25,
                                      height: 25,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: theme.accent.withValues(
                                          alpha: theme.isDark ? .16 : .1,
                                        ),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Text(
                                        '${entry.$1 + 1}',
                                        style: theme.text.caption.copyWith(
                                          color: theme.accent,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        entry.$2,
                                        style: theme.text.body,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  _GlassSurface(
                    radius: _glassControlRadius,
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        HugeIcon(
                          icon: HugeIcons.strokeRoundedInformationCircle,
                          color: theme.textSecondary,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Интерфейсы сервисов и требования могут меняться. Проверяйте условия непосредственно в официальном приложении или у поставщика услуги.',
                            style: theme.text.caption,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);
  @override
  Widget build(BuildContext context) =>
      Text(text, style: context.appTheme.text.title);
}

class _Tag extends StatelessWidget {
  final String text;
  const _Tag(this.text);
  @override
  Widget build(BuildContext context) => _GlassSurface(
    radius: AppDimens.radiusFull,
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        HugeIcon(
          icon: _tagIcon(text),
          size: 13,
          color: context.appTheme.textSecondary,
        ),
        const SizedBox(width: 5),
        Text(text, style: context.appTheme.text.caption.copyWith(fontSize: 10)),
      ],
    ),
  );
}

class _InfoPanel extends StatelessWidget {
  final List<Widget> children;
  const _InfoPanel({required this.children});
  @override
  Widget build(BuildContext context) => _GlassSurface(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    radius: _glassCardRadius,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );
}

class _Requirement extends StatelessWidget {
  final String label;
  final bool value;
  const _Requirement(this.label, this.value);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        HugeIcon(
          icon: value
              ? HugeIcons.strokeRoundedCheckmarkCircle02
              : HugeIcons.strokeRoundedCancel01,
          size: 19,
          color: value ? context.appTheme.success : context.appTheme.textMuted,
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(label)),
        Text(value ? 'Да' : 'Нет', style: context.appTheme.text.label),
      ],
    ),
  );
}

class _PaymentMethods extends StatelessWidget {
  final List<String> methods;
  const _PaymentMethods({required this.methods});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: methods
        .map(
          (method) => _GlassSurface(
            radius: AppDimens.radiusFull,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _PaymentIcon(method: method),
                const SizedBox(width: 7),
                Text(method, style: context.appTheme.text.caption),
              ],
            ),
          ),
        )
        .toList(),
  );
}

class _PaymentIcon extends StatelessWidget {
  final String method;
  const _PaymentIcon({required this.method});

  @override
  Widget build(BuildContext context) {
    final normalized = method.toLowerCase();
    if (normalized.contains('alipay')) {
      return SvgPicture.asset(
        'assets/icon/alipay.svg',
        width: 21,
        height: 21,
        colorFilter: const ColorFilter.mode(Color(0xFF1677FF), BlendMode.srcIn),
        semanticsLabel: 'Alipay',
      );
    }
    if (normalized.contains('wechat')) {
      return SvgPicture.asset(
        'assets/icon/wechat.svg',
        width: 21,
        height: 21,
        semanticsLabel: 'WeChat Pay',
      );
    }
    if (normalized.contains('налич') || normalized.contains('cash')) {
      return HugeIcon(
        icon: HugeIcons.strokeRoundedPayment01,
        size: 21,
        color: context.appTheme.success,
      );
    }
    return HugeIcon(
      icon: HugeIcons.strokeRoundedCreditCard,
      size: 21,
      color: context.appTheme.textSecondary,
    );
  }
}

class _MyBusinessReviewsList extends StatefulWidget {
  const _MyBusinessReviewsList();

  @override
  State<_MyBusinessReviewsList> createState() => _MyBusinessReviewsListState();
}

class _MyBusinessReviewsListState extends State<_MyBusinessReviewsList> {
  final _api = PlatformApi();
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final data = await _api.get('/me/business-reviews');
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
  }

  void _reload() => setState(() => _future = _load());

  String _formatDate(Object? raw) {
    if (raw == null) return '';
    final parsed = DateTime.tryParse(raw.toString());
    if (parsed == null) return '';
    final local = parsed.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    return '$day.$month.${local.year}';
  }

  int _ratingValue(Object? raw) {
    final value = int.tryParse(raw?.toString() ?? '');
    if (value == null) return 0;
    return value.clamp(0, 5);
  }

  Widget _ratingStars(int rating) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        final filled = index < rating;
        return Padding(
          padding: EdgeInsets.only(right: index == 4 ? 0 : 2),
          child: HugeIcon(
            icon: filled
                ? HugeIcons.strokeRoundedStar
                : HugeIcons.strokeRoundedStar,
            size: 16,
            color: filled
                ? const Color(0xFFF59E0B)
                : context.appTheme.textMuted.withValues(alpha: 0.45),
          ),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _EmptyCard('Не удалось загрузить', '${snapshot.error}'),
              const SizedBox(height: 12),
              _GlassButton(
                label: 'Повторить',
                icon: HugeIcons.strokeRoundedRefresh,
                onTap: _reload,
              ),
            ],
          );
        }
        if (!snapshot.hasData) {
          return _GlassSurface(
            radius: _glassCardRadius,
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                const CustomLoader(size: 22),
                const SizedBox(width: 12),
                Text('Загрузка отзывов…', style: theme.text.caption),
              ],
            ),
          );
        }

        final rows = snapshot.data!;
        if (rows.isEmpty) {
          return const _EmptyCard(
            'Отзывов пока нет',
            'Откройте посещённое место и поделитесь впечатлением.',
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 10),
              child: Text(
                rows.length == 1 ? '1 отзыв' : '${rows.length} отзыва',
                style: theme.text.caption,
              ),
            ),
            _GlassSurface(
              radius: 26,
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  rows[i]['business_name']?.toString() ??
                                      'Бизнес',
                                  style: theme.text.label,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (_formatDate(
                                rows[i]['created_at'],
                              ).isNotEmpty) ...[
                                const SizedBox(width: 8),
                                Text(
                                  _formatDate(rows[i]['created_at']),
                                  style: theme.text.caption,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 8),
                          _ratingStars(_ratingValue(rows[i]['rating'])),
                          if ((rows[i]['body'] ?? '')
                              .toString()
                              .isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              rows[i]['body'].toString(),
                              style: theme.text.body,
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (i < rows.length - 1)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: ColoredBox(
                          color: theme.glassBorder.withValues(alpha: 0.55),
                          child: const SizedBox(
                            height: 0.5,
                            width: double.infinity,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _EmptyCard extends StatelessWidget {
  final String title;
  final String description;
  const _EmptyCard(this.title, this.description);
  @override
  Widget build(BuildContext context) => _InfoPanel(
    children: [
      Text(title, style: context.appTheme.text.sectionTitle),
      const SizedBox(height: 6),
      Text(description, style: context.appTheme.text.caption),
    ],
  );
}

class _LocateMeButton extends StatefulWidget {
  final bool locating;
  final bool hasFix;
  final VoidCallback? onTap;

  const _LocateMeButton({
    required this.locating,
    required this.hasFix,
    this.onTap,
  });

  @override
  State<_LocateMeButton> createState() => _LocateMeButtonState();
}

class _LocateMeButtonState extends State<_LocateMeButton>
    with SingleTickerProviderStateMixin {
  static const double _size = 44;
  static const double _expandedWidth = 122;
  static const double _radius = _size / 2; // capsule, always same height

  late final AnimationController _morph;
  late final Animation<double> _t;

  @override
  void initState() {
    super.initState();
    _morph = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
      reverseDuration: const Duration(milliseconds: 360),
      value: widget.locating ? 1 : 0,
    );
    _t = CurvedAnimation(
      parent: _morph,
      curve: const Cubic(0.22, 1.0, 0.36, 1.0),
      reverseCurve: const Cubic(0.4, 0.0, 0.2, 1.0),
    );
  }

  @override
  void didUpdateWidget(covariant _LocateMeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.locating == oldWidget.locating) return;
    if (widget.locating) {
      _morph.forward();
    } else {
      _morph.reverse();
    }
  }

  @override
  void dispose() {
    _morph.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final iconColor = widget.locating || widget.hasFix
        ? theme.accent
        : theme.textPrimary;

    return Semantics(
      label: widget.locating
          ? 'Определяем местоположение'
          : 'Моё местоположение',
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _t,
          builder: (context, child) {
            final t = _t.value;
            final width = _size + (_expandedWidth - _size) * t;
            return Container(
              width: width,
              height: _size,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(_radius),
                boxShadow: [
                  BoxShadow(
                    color: theme.shadow.withValues(
                      alpha: theme.isDark ? 0.34 : 0.12,
                    ),
                    blurRadius: 18 + 6 * t,
                    offset: Offset(0, 6 + 2 * t),
                  ),
                ],
              ),
              child: LightweightLiquidGlass(
                settings: theme.cleanGlassSettings(
                  thickness: 14 + 4 * t,
                  blur: 14 + 4 * t,
                  glassColor: theme.card.withValues(
                    alpha: theme.isDark ? 0.52 : 0.88,
                  ),
                ),
                shape: LiquidRoundedSuperellipse(borderRadius: _radius),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.glassCard,
                    borderRadius: BorderRadius.circular(_radius),
                    border: Border.all(color: theme.glassControlBorder),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(_radius),
                    child: child,
                  ),
                ),
              ),
            );
          },
          child: SizedBox(
            height: _size,
            child: AnimatedBuilder(
              animation: _t,
              builder: (context, _) {
                final t = _t.value;
                return Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      widget.locating
                          ? CustomLoader(size: 20, color: theme.accent)
                          : HugeIcon(
                              icon: HugeIcons.strokeRoundedGps01,
                              size: 20,
                              color: iconColor,
                            ),
                      ClipRect(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          widthFactor: t,
                          child: Opacity(
                            opacity: t.clamp(0.0, 1.0),
                            child: Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: Text(
                                'Ищем…',
                                maxLines: 1,
                                softWrap: false,
                                style: theme.text.label.copyWith(
                                  color: theme.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

void _message(BuildContext context, String message) {
  final overlay = Overlay.of(context);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => Positioned(
      left: 20,
      right: 20,
      bottom: 122,
      child: _GlassNotice(message: message),
    ),
  );
  overlay.insert(entry);
  Future<void>.delayed(const Duration(seconds: 2), entry.remove);
}

void _showDriver(BuildContext context, Business business) {
  Navigator.push<void>(
    context,
    _glassPageRoute(
      _DriverAddressScreen(business: business),
      fullscreenDialog: true,
    ),
  );
}

void _openBusinessMap(BuildContext context, Business business) {
  Navigator.push<void>(
    context,
    _glassPageRoute(BusinessMapScreen(business: business)),
  );
}

PageRoute<T> _glassPageRoute<T>(Widget page, {bool fullscreenDialog = false}) {
  return SlideRoute<T>(page: page, fullscreenDialog: fullscreenDialog);
}

class _GlassSearchField extends StatefulWidget {
  final String placeholder;
  final ValueChanged<String> onChanged;
  const _GlassSearchField({required this.placeholder, required this.onChanged});

  @override
  State<_GlassSearchField> createState() => _GlassSearchFieldState();
}

class _GlassSearchFieldState extends State<_GlassSearchField>
    with SingleTickerProviderStateMixin {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  late final AnimationController _cancelReveal;
  late final Animation<double> _cancelFade;
  late final Animation<Offset> _cancelSlide;

  @override
  void initState() {
    super.initState();
    _cancelReveal = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
      reverseDuration: const Duration(milliseconds: 110),
    );
    final curved = CurvedAnimation(
      parent: _cancelReveal,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _cancelFade = curved;
    _cancelSlide = Tween<Offset>(
      begin: const Offset(0.28, 0),
      end: Offset.zero,
    ).animate(curved);
    _focusNode.addListener(_syncCancelWithFocus);
  }

  void _syncCancelWithFocus() {
    // Show with keyboard focus, but do NOT hide on unfocus — scroll dismisses
    // the keyboard without dismissing «Отмена».
    if (_focusNode.hasFocus) _showCancel();
  }

  void _showCancel() {
    if (_cancelReveal.isAnimating &&
        _cancelReveal.status == AnimationStatus.forward) {
      return;
    }
    if (_cancelReveal.isCompleted) return;
    _cancelReveal.forward();
  }

  void _hideCancel() {
    if (_cancelReveal.isDismissed) return;
    _cancelReveal.reverse();
  }

  @override
  void dispose() {
    _focusNode.removeListener(_syncCancelWithFocus);
    _cancelReveal.dispose();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _clear() {
    _controller.clear();
    widget.onChanged('');
    setState(() {});
  }

  void _cancel() {
    _clear();
    _focusNode.unfocus();
    _hideCancel();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final hasText = _controller.text.isNotEmpty;
    return TapRegion(
      groupId: 'discovery_search',
      // Dismiss keyboard only — keep «Отмена» until the user taps it.
      // (List scroll hits outside this region and must not hide Cancel.)
      onTapOutside: (_) => _focusNode.unfocus(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Listener(
              behavior: HitTestBehavior.translucent,
              // Reveal cancel + always focus on any press in the search chrome
              // (icon, padding, empty placeholder — not only the text hit target).
              onPointerDown: (_) {
                _showCancel();
                if (!_focusNode.hasFocus) {
                  _focusNode.requestFocus();
                }
              },
              child: _GlassSurface(
                radius: _glassControlRadius,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 16,
                ),
                child: Row(
                  children: [
                    HugeIcon(
                      icon: HugeIcons.strokeRoundedSearch01,
                      color: theme.textSecondary,
                      size: 23,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Stack(
                        alignment: Alignment.centerLeft,
                        children: [
                          if (!hasText)
                            IgnorePointer(
                              child: Text(
                                widget.placeholder,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.text.body.copyWith(
                                  color: theme.textMuted,
                                ),
                              ),
                            ),
                          EditableText(
                            controller: _controller,
                            focusNode: _focusNode,
                            style: theme.text.body,
                            cursorColor: theme.accent,
                            backgroundCursorColor: theme.textMuted,
                            keyboardType: TextInputType.text,
                            textInputAction: TextInputAction.search,
                            maxLines: 1,
                            onChanged: (value) {
                              setState(() {});
                              widget.onChanged(value);
                            },
                            onSubmitted: (_) => _focusNode.unfocus(),
                          ),
                        ],
                      ),
                    ),
                    if (hasText)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _clear,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: HugeIcon(
                            icon: HugeIcons.strokeRoundedCancel01,
                            size: 18,
                            color: theme.textMuted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _cancelReveal,
            builder: (context, child) {
              final t = _cancelReveal.value;
              return IgnorePointer(
                ignoring: t < 0.05,
                child: ClipRect(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    widthFactor: t,
                    child: child,
                  ),
                ),
              );
            },
            child: FadeTransition(
              opacity: _cancelFade,
              child: SlideTransition(
                position: _cancelSlide,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _cancel,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Text(
                      'Отмена',
                      maxLines: 1,
                      softWrap: false,
                      style: theme.text.body.copyWith(
                        color: theme.accent,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double? width;
  const _GlassSurface({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.radius = _glassControlRadius,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Container(
      width: width,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: theme.shadow.withValues(alpha: theme.isDark ? .3 : .1),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: LightweightLiquidGlass(
        settings: theme.cleanGlassSettings(
          thickness: 12,
          blur: 14,
          glassColor: theme.card.withValues(alpha: theme.isDark ? .48 : .88),
        ),
        shape: LiquidRoundedSuperellipse(borderRadius: radius),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: theme.glassCard,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: theme.glassControlBorder),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _GlassButton extends StatelessWidget {
  final String label;
  final List<List<dynamic>>? icon;
  final VoidCallback onTap;
  const _GlassButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final foreground = theme.textPrimary;
    final resolvedIcon = icon;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: _GlassSurface(
        radius: _glassControlRadius,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (resolvedIcon != null) ...[
              HugeIcon(icon: resolvedIcon, size: 18, color: foreground),
              const SizedBox(width: 7),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                textAlign: TextAlign.center,
                style: theme.text.button.copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassIconButton extends StatelessWidget {
  final String label;
  final List<List<dynamic>> icon;
  final VoidCallback onTap;
  const _GlassIconButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      onTap: onTap,
      child: _GlassSurface(
        radius: AppDimens.radiusFull,
        padding: const EdgeInsets.all(14),
        child: HugeIcon(
          icon: icon,
          color: context.appTheme.textPrimary,
          size: 22,
        ),
      ),
    ),
  );
}

class _GlassChip extends StatelessWidget {
  final String label;
  final List<List<dynamic>> icon;
  final VoidCallback onTap;
  final bool selected;
  const _GlassChip({
    required this.label,
    required this.icon,
    required this.onTap,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final selectedFg = theme.isDark ? const Color(0xFF0B0D10) : AppColors.white;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        HugeIcon(
          icon: icon,
          size: 18,
          color: selected ? selectedFg : theme.textSecondary,
        ),
        const SizedBox(width: 7),
        Text(
          label,
          style: theme.text.label.copyWith(
            color: selected ? selectedFg : theme.textPrimary,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );

    return GestureDetector(
      onTap: onTap,
      child: AnimatedScale(
        scale: selected ? 1.04 : 1,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        child: selected
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.accent,
                  borderRadius: BorderRadius.circular(AppDimens.radiusFull),
                  border: Border.all(color: theme.accent, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: theme.accent.withValues(alpha: 0.38),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 10,
                  ),
                  child: content,
                ),
              )
            : _GlassSurface(
                radius: AppDimens.radiusFull,
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 10,
                ),
                child: content,
              ),
      ),
    );
  }
}

class _GlassListRow extends StatelessWidget {
  final String label;
  final String? subtitle;
  final List<List<dynamic>>? icon;
  final VoidCallback onTap;
  const _GlassListRow({
    required this.label,
    required this.onTap,
    this.icon,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final resolvedIcon = icon;
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: _GlassSurface(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              if (resolvedIcon != null) ...[
                HugeIcon(icon: resolvedIcon, color: theme.accent, size: 21),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: theme.text.label),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(subtitle!, style: theme.text.caption),
                    ],
                  ],
                ),
              ),
              HugeIcon(
                icon: HugeIcons.strokeRoundedArrowRight01,
                color: theme.textSecondary,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlassHeader extends StatelessWidget {
  final String title;
  final VoidCallback onBack;
  const _GlassHeader({required this.title, required this.onBack});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 16, 10),
    child: Row(
      children: [
        _GlassIconButton(
          label: 'Назад',
          icon: HugeIcons.strokeRoundedArrowLeft01,
          onTap: onBack,
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(title, style: context.appTheme.text.navTitle)),
      ],
    ),
  );
}

class _GlassNotice extends StatelessWidget {
  final String message;
  const _GlassNotice({required this.message});

  @override
  Widget build(BuildContext context) => _GlassSurface(
    radius: AppDimens.radiusFull,
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
    child: Text(
      message,
      textAlign: TextAlign.center,
      style: context.appTheme.text.label,
    ),
  );
}

class _CityGlassPopup extends StatelessWidget {
  final String currentCity;
  final LayerLink anchorLink;
  final Animation<double> animation;
  const _CityGlassPopup({
    required this.currentCity,
    required this.anchorLink,
    required this.animation,
  });

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.pop(context),
        ),
      ),
      CompositedTransformFollower(
        link: anchorLink,
        showWhenUnlinked: false,
        targetAnchor: Alignment.bottomCenter,
        followerAnchor: Alignment.topLeft,
        offset: const Offset(-36, 8),
        child: FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: .12, end: 1).animate(animation),
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 230,
              child: _GlassSurface(
                radius: _glassCardRadius,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_liveCities().isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          'Города появятся, когда бизнесы присоединятся',
                          style: context.appTheme.text.caption,
                        ),
                      )
                    else
                      ..._liveCities().map(
                        (city) => GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => Navigator.pop(context, city),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    city,
                                    style: context.appTheme.text.label,
                                  ),
                                ),
                                if (city == currentCity)
                                  HugeIcon(
                                    icon: HugeIcons.strokeRoundedTick02,
                                    color: context.appTheme.accent,
                                    size: 19,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class _DriverAddressScreen extends StatelessWidget {
  final Business business;
  const _DriverAddressScreen({required this.business});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return ColoredBox(
      color: theme.background,
      child: SafeArea(
        child: Column(
          children: [
            _GlassHeader(
              title: 'Покажите водителю',
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      business.name.zhHans,
                      style: theme.text.display.copyWith(fontSize: 34),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 28),
                    _GlassSurface(
                      padding: const EdgeInsets.all(22),
                      child: Text(
                        business.chineseAddress,
                        style: theme.text.title.copyWith(
                          fontSize: 28,
                          height: 1.35,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 28),
                    _GlassButton(
                      label: '复制地址 · Скопировать',
                      icon: HugeIcons.strokeRoundedCopy01,
                      onTap: () => Clipboard.setData(
                        ClipboardData(text: business.chineseAddress),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
