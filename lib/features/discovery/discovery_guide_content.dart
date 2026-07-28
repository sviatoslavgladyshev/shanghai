part of 'discovery_screens.dart';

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
