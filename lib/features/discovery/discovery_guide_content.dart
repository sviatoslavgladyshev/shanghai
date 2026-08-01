part of 'discovery_screens.dart';

List<_GuideArticle> discoveryGuides(AppStrings s) {
  String t(String ru, String en, String zh) => s.tr(ru, en, zh);

  return [
    _GuideArticle(
      id: 'alipay',
      title: t(
        'Как настроить Alipay',
        'How to set up Alipay',
        '如何设置支付宝',
      ),
      icon: HugeIcons.strokeRoundedWallet01,
      intro: t(
        'Подготовьте приложение заранее, чтобы оплачивать покупки и транспорт сразу после приезда.',
        'Set the app up before you arrive so you can pay for shopping and transport right away.',
        '提前准备好应用，到达后即可支付购物与交通费用。',
      ),
      sections: [
        _GuideSection(
          t('Перед началом', 'Before you start', '开始之前'),
          [
            t(
              'Установите официальное приложение Alipay и зарегистрируйтесь по номеру телефона.',
              'Install the official Alipay app and register with your phone number.',
              '安装官方支付宝应用，并用手机号注册。',
            ),
            t(
              'Подготовьте паспорт и банковскую карту, которой разрешены зарубежные операции.',
              'Have your passport and a bank card that supports overseas transactions ready.',
              '准备好护照以及支持境外交易的银行卡。',
            ),
            t(
              'Имя вводите так же, как оно указано в паспорте и банковских данных.',
              'Enter your name exactly as it appears on your passport and bank details.',
              '姓名请与护照及银行资料保持一致。',
            ),
          ],
        ),
        _GuideSection(
          t('Настройка', 'Setup', '设置'),
          [
            t(
              'Откройте раздел Account → Bank Cards и добавьте карту.',
              'Open Account → Bank Cards and add your card.',
              '打开 Account → Bank Cards，添加银行卡。',
            ),
            t(
              'Пройдите проверку личности, если приложение её запросит.',
              'Complete identity verification if the app asks for it.',
              '如应用要求，请完成身份核验。',
            ),
            t(
              'Установите отдельный платёжный пароль и включите биометрию.',
              'Set a separate payment PIN and turn on biometrics.',
              '设置独立支付密码，并开启生物识别。',
            ),
          ],
        ),
        _GuideSection(
          t('При оплате', 'When paying', '支付时'),
          [
            t(
              'Для оплаты покажите продавцу свой QR-код или отсканируйте код магазина.',
              'Show your payment QR code to the cashier, or scan the store’s code.',
              '向收银员出示付款码，或扫描商家收款码。',
            ),
            t(
              'Сначала попробуйте небольшую сумму.',
              'Try a small amount first.',
              '建议先用小额试支付。',
            ),
            t(
              'Комиссии и доступность зарубежных карт зависят от банка и типа операции.',
              'Fees and foreign-card support depend on your bank and the transaction type.',
              '手续费与外卡可用性取决于银行和交易类型。',
            ),
          ],
        ),
      ],
    ),
    _GuideArticle(
      id: 'wechat-pay',
      title: t(
        'Как пользоваться WeChat Pay',
        'How to use WeChat Pay',
        '如何使用微信支付',
      ),
      icon: HugeIcons.strokeRoundedBubbleChat,
      intro: t(
        'WeChat используется для общения, сервисов и оплаты, но доступность функций зависит от аккаунта.',
        'WeChat is used for chat, services, and payments, but feature availability depends on your account.',
        '微信可用于聊天、服务和支付，但功能可用性取决于账户。',
      ),
      sections: [
        _GuideSection(
          t('Подготовка', 'Preparation', '准备'),
          [
            t(
              'Установите официальный WeChat и завершите регистрацию аккаунта.',
              'Install official WeChat and finish account registration.',
              '安装官方微信并完成账户注册。',
            ),
            t(
              'Откройте Me → Services → Wallet. Названия пунктов могут отличаться.',
              'Open Me → Services → Wallet. Menu labels may vary.',
              '打开“我 → 服务 → 钱包”。菜单名称可能略有不同。',
            ),
            t(
              'Добавьте поддерживаемую банковскую карту и подтвердите данные владельца.',
              'Add a supported bank card and confirm the cardholder details.',
              '添加支持的银行卡，并确认持卡人信息。',
            ),
          ],
        ),
        _GuideSection(
          t('Оплата', 'Payment', '支付'),
          [
            t(
              'В магазине откройте Money или Pay и покажите платёжный код.',
              'In a store, open Money or Pay and show your payment code.',
              '在店内打开“收付款/支付”，出示付款码。',
            ),
            t(
              'Для QR-кода продавца используйте Scan.',
              'Use Scan for a merchant QR code.',
              '商家收款码请用“扫一扫”。',
            ),
            t(
              'Не подтверждайте перевод незнакомому человеку без проверки имени и суммы.',
              'Never confirm a transfer to a stranger without checking the name and amount.',
              '向陌生人转账前，务必核对姓名和金额。',
            ),
          ],
        ),
      ],
    ),
    _GuideArticle(
      id: 'taxi',
      title: t('Как вызвать такси', 'How to call a taxi', '如何打车'),
      icon: HugeIcons.strokeRoundedTaxi,
      intro: t(
        'Сохраните китайский адрес места назначения — водитель может не читать латиницу.',
        'Save the Chinese destination address — drivers may not read Latin script.',
        '请保存目的地中文地址——司机可能看不懂拼音/英文。',
      ),
      sections: [
        _GuideSection(
          t('До поездки', 'Before the ride', '上车前'),
          [
            t(
              'Скопируйте китайский адрес отеля или места из карточки в приложении.',
              'Copy the Chinese hotel or place address from the card in the app.',
              '从应用卡片中复制酒店或地点的中文地址。',
            ),
            t(
              'Заказывайте машину через встроенные транспортные сервисы Alipay или другое доступное приложение.',
              'Book a car through Alipay’s transport tools or another available ride app.',
              '可通过支付宝内出行服务或其他可用打车应用叫车。',
            ),
            t(
              'Проверьте номер автомобиля и последние цифры номера телефона, если их просит водитель.',
              'Check the plate number and last phone digits if the driver asks you to confirm.',
              '如司机要求核对，请确认车牌号和手机尾号。',
            ),
          ],
        ),
        _GuideSection(
          t('Полезные фразы', 'Useful phrases', '实用短句'),
          [
            t(
              '请带我去这个地址 — Пожалуйста, отвезите меня по этому адресу.',
              '请带我去这个地址 — Please take me to this address.',
              '请带我去这个地址。',
            ),
            t(
              '请在这里停车 — Пожалуйста, остановите здесь.',
              '请在这里停车 — Please stop here.',
              '请在这里停车。',
            ),
            t(
              '我不会说中文 — Я не говорю по-китайски.',
              '我不会说中文 — I don’t speak Chinese.',
              '我不会说中文。',
            ),
          ],
        ),
      ],
    ),
    _GuideArticle(
      id: 'food-delivery',
      title: t('Как заказать еду', 'How to order food', '如何点外卖'),
      icon: HugeIcons.strokeRoundedScooter01,
      intro: t(
        'Для доставки обычно нужны точный китайский адрес, номер телефона и понятная точка передачи.',
        'Delivery usually needs an exact Chinese address, a phone number, and a clear handover point.',
        '外卖通常需要准确中文地址、电话，以及清晰的交接位置。',
      ),
      sections: [
        _GuideSection(
          t('Адрес доставки', 'Delivery address', '配送地址'),
          [
            t(
              'Попросите отель или арендодателя написать адрес на китайском.',
              'Ask your hotel or host to write the address in Chinese.',
              '请酒店或房东帮忙写好中文地址。',
            ),
            t(
              'Укажите корпус, этаж и номер комнаты отдельно.',
              'List the building, floor, and room number separately.',
              '请分别填写楼栋、楼层和房号。',
            ),
            t(
              'Если курьер не может подняться, выберите передачу у стойки или входа.',
              'If couriers can’t go upstairs, choose pickup at reception or the entrance.',
              '如骑手无法上楼，请选择前台或门口交接。',
            ),
          ],
        ),
        _GuideSection(
          t('Получение заказа', 'Receiving the order', '取餐'),
          [
            t(
              'Следите за сообщениями и звонками курьера.',
              'Watch for courier messages and calls.',
              '留意骑手消息和来电。',
            ),
            t(
              'Покажите номер заказа сотруднику отеля, если доставку оставили на стойке.',
              'Show the order number to hotel staff if the delivery was left at reception.',
              '若放在前台，请向酒店工作人员出示订单号。',
            ),
            t(
              'Проверьте аллергены и состав блюда до оплаты.',
              'Check allergens and ingredients before you pay.',
              '付款前请确认过敏原和菜品成分。',
            ),
          ],
        ),
      ],
    ),
    _GuideArticle(
      id: 'sim',
      title: t('Как купить SIM-карту', 'How to buy a SIM card', '如何购买手机卡'),
      icon: HugeIcons.strokeRoundedSimcard01,
      intro: t(
        'Покупайте SIM-карту в официальном салоне оператора и возьмите с собой паспорт.',
        'Buy a SIM at an official carrier store and bring your passport.',
        '请在运营商官方营业厅购卡，并携带护照。',
      ),
      sections: [
        _GuideSection(
          t('В салоне', 'In the store', '在营业厅'),
          [
            t(
              'Попросите тариф с мобильным интернетом и уточните срок действия.',
              'Ask for a plan with mobile data and confirm how long it stays valid.',
              '请选择含流量套餐，并确认有效期。',
            ),
            t(
              'Проверьте, поддерживает ли ваш телефон нужные диапазоны и eSIM.',
              'Check that your phone supports the needed bands and eSIM if required.',
              '确认手机支持所需频段，以及是否支持 eSIM。',
            ),
            t(
              'Попросите сотрудника активировать карту и проверить интернет на месте.',
              'Ask staff to activate the card and test internet on the spot.',
              '请工作人员现场开卡并测试上网。',
            ),
          ],
        ),
        _GuideSection(
          t('Фраза', 'Phrase', '常用语'),
          [
            t(
              '我想买一张可以上网的手机卡 — Я хочу купить SIM-карту с интернетом.',
              '我想买一张可以上网的手机卡 — I’d like a SIM card with mobile data.',
              '我想买一张可以上网的手机卡。',
            ),
          ],
        ),
      ],
    ),
    _GuideArticle(
      id: 'metro',
      title: t('Как пользоваться метро', 'How to use the metro', '如何乘坐地铁'),
      icon: HugeIcons.strokeRoundedMetro,
      intro: t(
        'Метро удобно для поездок по крупным городам; названия станций обычно продублированы на английском.',
        'The metro is convenient in big cities; station names are usually shown in English too.',
        '大城市地铁很方便；站名通常有英文对照。',
      ),
      sections: [
        _GuideSection(
          t('Перед поездкой', 'Before you ride', '乘车前'),
          [
            t(
              'Сохраните китайское название станции назначения и номер линии.',
              'Save the Chinese destination station name and line number.',
              '保存目的地中文站名和线路编号。',
            ),
            t(
              'Проверьте направление по конечной станции линии.',
              'Check direction by the line’s terminal station.',
              '按线路终点站确认方向。',
            ),
            t(
              'Не выбрасывайте разовый билет до выхода.',
              'Don’t throw away a single-ride ticket until you exit.',
              '单程票请在出站前保留。',
            ),
          ],
        ),
        _GuideSection(
          t('На пересадке', 'At a transfer', '换乘时'),
          [
            t(
              'Следуйте цвету и номеру нужной линии.',
              'Follow the color and number of your line.',
              '按线路颜色和编号换乘。',
            ),
            t(
              'Закладывайте дополнительное время: переходы между линиями могут быть длинными.',
              'Allow extra time — transfers between lines can be long.',
              '请预留时间：换乘通道可能很长。',
            ),
          ],
        ),
      ],
    ),
    _GuideArticle(
      id: 'hotel',
      title: t(
        'Как зарегистрироваться в отеле',
        'How to check in at a hotel',
        '如何办理酒店入住',
      ),
      icon: HugeIcons.strokeRoundedHotel01,
      intro: t(
        'Перед бронированием уточните, принимает ли объект иностранных гостей.',
        'Before booking, confirm that the property accepts foreign guests.',
        '预订前请确认该住宿是否接待外宾。',
      ),
      sections: [
        _GuideSection(
          t('Что подготовить', 'What to prepare', '需要准备'),
          [
            t(
              'Паспорт каждого гостя и подтверждение бронирования.',
              'Each guest’s passport and the booking confirmation.',
              '每位住客的护照和预订确认信息。',
            ),
            t(
              'Китайское название и адрес отеля.',
              'The hotel’s Chinese name and address.',
              '酒店的中文名称和地址。',
            ),
            t(
              'Способ оплаты и депозит, если он предусмотрен условиями бронирования.',
              'Payment method and any deposit required by the booking terms.',
              '支付方式，以及预订条款要求的押金。',
            ),
          ],
        ),
        _GuideSection(
          t('При заселении', 'At check-in', '入住时'),
          [
            t(
              'Проверьте даты, тип номера и включён ли завтрак.',
              'Confirm dates, room type, and whether breakfast is included.',
              '核对日期、房型和是否含早。',
            ),
            t(
              'Попросите визитку отеля с китайским адресом для возвращения на такси.',
              'Ask for a hotel card with the Chinese address for taxi rides back.',
              '索取带中文地址的酒店名片，方便打车返回。',
            ),
          ],
        ),
      ],
    ),
    _GuideArticle(
      id: 'show-address',
      title: t(
        'Как показать адрес водителю',
        'How to show an address to a driver',
        '如何向司机出示地址',
      ),
      icon: HugeIcons.strokeRoundedPinLocation01,
      intro: t(
        'Китайский адрес и название места крупным шрифтом обычно полезнее перевода или транслитерации.',
        'A large Chinese address and place name usually works better than a translation or transliteration.',
        '大字号中文地址和地点名称通常比翻译或拼音更管用。',
      ),
      sections: [
        _GuideSection(
          t('В приложении', 'In the app', '在应用中'),
          [
            t(
              'Откройте карточку места.',
              'Open the place card.',
              '打开地点详情页。',
            ),
            t(
              'Нажмите «Показать адрес водителю».',
              'Tap “For driver”.',
              '点击“给司机”。',
            ),
            t(
              'Разверните экран к водителю или скопируйте адрес в его приложение.',
              'Turn the screen toward the driver, or copy the address into their app.',
              '将屏幕面向司机，或把地址复制到其导航应用。',
            ),
          ],
        ),
        _GuideSection(
          t('Дополнительно', 'Extra tips', '补充建议'),
          [
            t(
              'Покажите ближайшую станцию метро или известный ориентир.',
              'Show the nearest metro station or a well-known landmark.',
              '可同时出示附近地铁站或知名地标。',
            ),
            t(
              'Сохраните адрес отеля офлайн до выхода.',
              'Save your hotel address offline before you leave.',
              '出门前先离线保存酒店地址。',
            ),
          ],
        ),
      ],
    ),
    _GuideArticle(
      id: 'emergency',
      title: t('Экстренные номера', 'Emergency numbers', '紧急电话'),
      icon: HugeIcons.strokeRoundedAmbulance,
      intro: t(
        'В экстренной ситуации попросите сотрудника отеля или местного жителя помочь объяснить местоположение.',
        'In an emergency, ask hotel staff or a local to help explain your location.',
        '紧急情况下，可请酒店员工或当地人协助说明位置。',
      ),
      sections: [
        _GuideSection(
          t('Подготовьтесь заранее', 'Prepare ahead', '提前准备'),
          [
            t(
              'Сохраните контакты страховой компании и консульской службы.',
              'Save insurance and consulate contact details.',
              '保存保险公司与领事馆联系方式。',
            ),
            t(
              'Держите фотографию паспорта и страхового полиса в защищённом хранилище.',
              'Keep photos of your passport and insurance policy in secure storage.',
              '将护照和保单照片保存在安全位置。',
            ),
            t(
              'Сообщите близкому человеку адрес проживания и маршрут.',
              'Tell someone close your lodging address and itinerary.',
              '告知亲友住宿地址和行程。',
            ),
          ],
        ),
        _GuideSection(
          t('Что сообщить', 'What to report', '需要说明'),
          [
            t(
              'Китайский адрес, ближайший ориентир и номер телефона.',
              'The Chinese address, nearest landmark, and a phone number.',
              '中文地址、附近地标和电话号码。',
            ),
            t(
              'Тип происшествия и количество людей, которым нужна помощь.',
              'The type of incident and how many people need help.',
              '事件类型，以及需要帮助的人数。',
            ),
          ],
        ),
      ],
    ),
    _GuideArticle(
      id: 'no-chinese',
      title: t(
        'Что делать без китайского языка',
        'What to do without Chinese',
        '不会中文怎么办',
      ),
      icon: HugeIcons.strokeRoundedTranslate,
      intro: t(
        'Подготовленные адреса, скриншоты и короткие китайские фразы решают большинство бытовых ситуаций.',
        'Prepared addresses, screenshots, and short Chinese phrases cover most everyday situations.',
        '准备好地址、截图和简短中文句子，可应对多数日常场景。',
      ),
      sections: [
        _GuideSection(
          t('Полезный набор', 'Useful kit', '实用准备'),
          [
            t(
              'Скачайте офлайн-перевод и языковые пакеты.',
              'Download offline translation and language packs.',
              '下载离线翻译和语言包。',
            ),
            t(
              'Храните китайские адреса отеля, работы и важных мест.',
              'Keep Chinese addresses for your hotel, work, and key places.',
              '保存酒店、工作地点和重要地点的中文地址。',
            ),
            t(
              'Делайте скриншоты билетов, бронирований и QR-кодов.',
              'Screenshot tickets, bookings, and QR codes.',
              '截图保存车票、预订信息和二维码。',
            ),
          ],
        ),
        _GuideSection(
          t('Общение', 'Communication', '沟通'),
          [
            t(
              'Пишите короткими предложениями без сленга.',
              'Write short sentences without slang.',
              '用简短句子，避免俚语。',
            ),
            t(
              'Показывайте текст собеседнику и просите ответить печатным текстом.',
              'Show text to the other person and ask them to reply in typed text.',
              '把文字给对方看，并请其用打字回复。',
            ),
            t(
              'Перед оплатой визуально подтвердите сумму.',
              'Visually confirm the amount before paying.',
              '付款前请目视确认金额。',
            ),
          ],
        ),
      ],
    ),
  ];
}

List<_GuideGroup> discoveryGuideGroups(AppStrings s) {
  String t(String ru, String en, String zh) => s.tr(ru, en, zh);

  return [
    _GuideGroup(
      title: t('Деньги и оплата', 'Money & payments', '支付与金钱'),
      description: t(
        'Alipay, WeChat Pay и безопасные платежи',
        'Alipay, WeChat Pay, and safer payments',
        '支付宝、微信支付与安全付款',
      ),
      icon: HugeIcons.strokeRoundedWallet01,
      articleIds: const ['alipay', 'wechat-pay'],
    ),
    _GuideGroup(
      title: t('Транспорт', 'Transport', '出行'),
      description: t(
        'Такси, метро и адрес для водителя',
        'Taxis, metro, and showing an address to drivers',
        '打车、地铁与向司机出示地址',
      ),
      icon: HugeIcons.strokeRoundedMetro,
      articleIds: const ['taxi', 'metro', 'show-address'],
    ),
    _GuideGroup(
      title: t(
        'Связь и повседневная жизнь',
        'Connectivity & daily life',
        '通讯与日常',
      ),
      description: t(
        'SIM-карта, еда, отель и общение',
        'SIM cards, food, hotels, and getting by',
        '手机卡、外卖、酒店与沟通',
      ),
      icon: HugeIcons.strokeRoundedMapsGlobal01,
      articleIds: const ['food-delivery', 'sim', 'hotel', 'no-chinese'],
    ),
    _GuideGroup(
      title: t('Безопасность', 'Safety', '安全'),
      description: t(
        'Что подготовить для экстренной ситуации',
        'What to prepare for an emergency',
        '紧急情况需要准备什么',
      ),
      icon: HugeIcons.strokeRoundedMedicine01,
      articleIds: const ['emergency'],
    ),
  ];
}

class _GuideArticle {
  final String id;
  final String title;
  final List<List<dynamic>> icon;
  final String intro;
  final List<_GuideSection> sections;
  const _GuideArticle({
    required this.id,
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
  final List<String> articleIds;

  const _GuideGroup({
    required this.title,
    required this.description,
    required this.icon,
    required this.articleIds,
  });
}

String _formatDistanceKm(double km) {
  if (km <= 0 || km > kDiscoveryNearMeMaxKm) return '';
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
  if (normalized.contains('иностран') ||
      normalized.contains('foreign') ||
      normalized.contains('外')) {
    return HugeIcons.strokeRoundedGlobe;
  }
  if (normalized.contains('метро') ||
      normalized.contains('metro') ||
      normalized.contains('地铁')) {
    return HugeIcons.strokeRoundedMetro;
  }
  if (normalized.contains('по-русски') ||
      normalized.contains('russian') ||
      normalized.contains('俄语') ||
      normalized.contains('по-английски') ||
      normalized.contains('english') ||
      normalized.contains('英语')) {
    return HugeIcons.strokeRoundedTranslate;
  }
  if (normalized.contains('паспорт') ||
      normalized.contains('passport') ||
      normalized.contains('护照')) {
    return HugeIcons.strokeRoundedPassport;
  }
  if (normalized.contains('бронь') ||
      normalized.contains('book') ||
      normalized.contains('预订')) {
    return HugeIcons.strokeRoundedCalendar01;
  }
  if (normalized.contains('доставк') ||
      normalized.contains('delivery') ||
      normalized.contains('外卖')) {
    return HugeIcons.strokeRoundedScooter01;
  }
  if (normalized.contains('меню') ||
      normalized.contains('menu') ||
      normalized.contains('菜单')) {
    return HugeIcons.strokeRoundedBookOpen01;
  }
  if (normalized.contains('alipay') ||
      normalized.contains('оплат') ||
      normalized.contains('pay') ||
      normalized.contains('支付')) {
    return HugeIcons.strokeRoundedWallet01;
  }
  return HugeIcons.strokeRoundedCheckmarkCircle01;
}
