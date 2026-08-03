import 'package:flutter/widgets.dart';

class AppStrings {
  const AppStrings(this._lang);

  final String _lang;

  static const AppStrings ru = AppStrings('ru');
  static const AppStrings en = AppStrings('en');
  static const AppStrings zh = AppStrings('zh');

  static AppStrings of(BuildContext context) =>
      Localizations.of<AppStrings>(context, AppStrings) ?? ru;

  static AppStrings forCode(String? code) {
    switch (code?.toLowerCase()) {
      case 'en':
        return en;
      case 'zh':
      case 'zh-hans':
      case 'zh_cn':
        return zh;
      default:
        return ru;
    }
  }

  String _t(String ru, String en, String zh) => switch (_lang) {
    'en' => en,
    'zh' => zh,
    _ => ru,
  };

  /// Shared triple for feature copy that lives outside [AppStrings] getters.
  String tr(String ru, String en, String zh) => _t(ru, en, zh);

  String get home => _t('Главная', 'Home', '首页');
  String get places => _t('Места', 'Places', '地点');
  String get map => _t('Карта', 'Map', '地图');
  String get saved => _t('Сохранённое', 'Saved', '已保存');
  String get trips => _t('Поездки', 'Trips', '行程');
  String get profile => _t('Профиль', 'Profile', '我的');
  String get searchHint => _t(
    'Найти ресторан, аптеку, магазин или место',
    'Find a restaurant, pharmacy, shop, or place',
    '搜索餐厅、药店、商店或地点',
  );
  String get nearby => _t('Рядом с вами', 'Near you', '附近');
  String get recommended => _t('Рекомендуем', 'Recommended', '推荐');
  String get usefulInChina =>
      _t('Полезно в Китае', 'Useful in China', '在中国实用');
  String get usefulChinaGuidesTitle =>
      _t('Практические советы', 'Practical tips', '实用指南');
  String get usefulChinaGuidesSubtitle => _t(
    'Оплата, транспорт, связь и быт',
    'Payments, transport, connectivity, and daily life',
    '支付、出行、通讯与日常',
  );
  String usefulChinaGuidesCount(int count) => _t(
    '$count коротких инструкций',
    '$count short how-tos',
    '$count 条实用说明',
  );
  String get usefulChinaIntroBody => _t(
    'Короткие инструкции для оплаты, транспорта, связи, быта и сложных ситуаций.',
    'Short how-tos for payments, transport, connectivity, daily life, and tricky situations.',
    '支付、出行、通讯、日常与紧急情况的短指南。',
  );
  String get usefulChinaDisclaimer => _t(
    'Интерфейсы сервисов и требования могут меняться. Проверяйте условия непосредственно в официальном приложении или у поставщика услуги.',
    'App interfaces and requirements can change. Always confirm details in the official app or with the service provider.',
    '服务界面和要求可能会变化。请以官方应用或服务提供方的说明为准。',
  );
  String get foreignerInfo =>
      _t('Важно для посетителей', 'Important for visitors', '访客须知');
  String get route => _t('Маршрут', 'Directions', '路线');
  String get showDriver =>
      _t('Водителю', 'For driver', '给司机');
  String get chineseAddressLabel =>
      _t('Адрес на китайском', 'Chinese address', '中文地址');
  String get chineseAddressCopied =>
      _t('Китайский адрес скопирован', 'Chinese address copied', '中文地址已复制');
  String get tapAddressForMap => _t(
    'Нажмите на адрес, чтобы открыть карту',
    'Tap the address to open the map',
    '点击地址打开地图',
  );
  String get metroLabel => _t('Метро', 'Metro', '地铁');
  String get contactSection => _t('Связаться', 'Contact', '联系');
  String get noContactChannelsHint => _t(
    'Контакты пока не указаны',
    'No contact channels yet',
    '暂无联系方式',
  );
  String get callAction => _t('Позвонить', 'Call', '电话');
  String get messageAction => _t('Написать', 'Message', '发消息');
  String get openNowLabel => _t('Открыто', 'Open', '营业中');
  String get closedNowLabel => _t('Закрыто', 'Closed', '已打烊');
  String get paymentMethodsLabel =>
      _t('Способы оплаты', 'Payment methods', '支付方式');
  String get speaksRussian =>
      _t('Говорят по-русски', 'Russian spoken', '会说俄语');
  String get speaksEnglish =>
      _t('Говорят по-английски', 'English spoken', '会说英语');
  String get passportRequired =>
      _t('Нужен паспорт', 'Passport required', '需要护照');
  String get chinesePhoneRequired =>
      _t('Нужен китайский номер', 'Chinese phone required', '需要中国手机号');
  String get chineseIdRequired =>
      _t('Нужен китайский ID', 'Chinese ID required', '需要中国身份证');
  String get reservationRequired => _t(
    'Нужна предварительная бронь',
    'Reservation required',
    '需要预约',
  );
  String get menuNotPublishedTitle =>
      _t('Меню пока не опубликовано', 'Menu not published yet', '菜单尚未发布');
  String get menuNotPublishedBody => _t(
    'Когда заведение добавит меню или прайс, он появится здесь.',
    'When the venue adds a menu or price list, it will show up here.',
    '商家添加菜单或价目表后将显示在这里。',
  );
  String get yesLabel => _t('Да', 'Yes', '是');
  String get noLabel => _t('Нет', 'No', '否');
  String get save => _t('Сохранить', 'Save', '保存');
  String get savedAction => _t('Сохранено', 'Saved', '已保存');

  // Profile
  String get profileGuestName => _t('Гость', 'Guest', '游客');
  String get profileGuestSubtitle => _t(
    'Войдите, чтобы сохранять данные между устройствами',
    'Sign in to sync your data across devices',
    '登录后可在多设备同步数据',
  );
  String get profileSignIn => _t('Войти', 'Sign in', '登录');
  String get profileTravelerFallback => _t('Путешественник', 'Traveler', '旅行者');
  String get profileAboutYou => _t('О поездке', 'About your trip', '行程信息');
  String get profileDestinationCity => _t('Куда еду', 'Destination', '目的地');
  String get profileInterests => _t('Интересы', 'Interests', '兴趣');
  String get profileInterestsEmpty => _t('Не выбраны', 'None selected', '未选择');
  String get profileMyActivity => _t('Моя активность', 'My activity', '我的动态');
  String get profileSavedPlaces =>
      _t('Сохранённые места', 'Saved places', '已收藏地点');
  String get profileMyReviews => _t('Мои отзывы', 'My reviews', '我的评价');
  String get profileMyReviewsSubtitle =>
      _t('Оценки и комментарии', 'Ratings and comments', '评分与评论');
  String get profileTripsAndServices =>
      _t('Поездки и сервисы', 'Trips & services', '行程与服务');
  String get profileMyTrips => _t('Мои поездки', 'My trips', '我的行程');
  String get profileMyTripsSubtitle => _t(
    'Брони, купоны и сообщения',
    'Bookings, coupons, and messages',
    '预订、优惠券与消息',
  );
  String get profileAppSection => _t('Приложение', 'App', '应用');
  String get profileCurrentCity => _t('Текущий город', 'Current city', '当前城市');
  String get profileAppLanguage =>
      _t('Язык приложения', 'App language', '应用语言');
  String get profileLanguageIntro => _t(
    'По умолчанию выбирается язык телефона. Китайские названия и адреса сохраняются рядом с переводом.',
    'Defaults to your phone language. Chinese names and addresses stay available next to translations.',
    '默认跟随手机语言。中文名称和地址会与译文一并保留。',
  );
  String get profileAppearance => _t('Оформление', 'Appearance', '外观');
  String get profileAppearanceSystem => _t('Системное', 'System', '跟随系统');
  String get profileAppearanceLight => _t('Светлое', 'Light', '浅色');
  String get profileAppearanceDark => _t('Тёмное', 'Dark', '深色');
  String get profileNotifications => _t('Уведомления', 'Notifications', '通知');
  String get profileNotificationsSubtitle =>
      _t('Разрешения и настройки', 'Permissions and settings', '权限与设置');
  String get profileHelpAndInfo =>
      _t('Помощь и информация', 'Help & info', '帮助与信息');
  String get profilePrivacy => _t('Конфиденциальность', 'Privacy', '隐私');
  String get profilePrivacySubtitle =>
      _t('Данные и геопозиция', 'Data and location', '数据与定位');
  String get profileHelp => _t('Помощь', 'Help', '帮助');
  String get profileAbout => _t('О приложении', 'About', '关于应用');
  String get profileAccount => _t('Аккаунт', 'Account', '账户');
  String get profileCreateAccount =>
      _t('Создать аккаунт', 'Create account', '创建账户');
  String get profileSignOut => _t('Выйти', 'Sign out', '退出登录');
  String get profileDeleteAccount =>
      _t('Удалить аккаунт', 'Delete account', '删除账户');
  String get profileAccountEmail => _t('Email', 'Email', '邮箱');
  String get profileAccountCity => _t('Город', 'City', '城市');
  String get profileChangePhoto => _t('Изменить фото', 'Change photo', '更换头像');
  String get profileChangePhotoSemantics =>
      _t('Изменить фото профиля', 'Change profile photo', '更换头像');
  String get profilePhotoUploading => _t('Загрузка…', 'Uploading…', '上传中…');
  String get profilePhotoTake => _t('Сделать фото', 'Take photo', '拍照');
  String get profilePhotoChooseLibrary =>
      _t('Выбрать из медиатеки', 'Choose from library', '从相册选择');
  String get profilePhotoRemove => _t('Удалить фото', 'Remove photo', '删除头像');
  String get profilePhotoCancel => _t('Отмена', 'Cancel', '取消');
  String get profilePhotoSave => _t('Сохранить', 'Save', '保存');
  String get profilePhotoPreviewTitle =>
      _t('Фото профиля', 'Profile photo', '头像');
  String get profilePhotoPreviewHint => _t(
    'Изображение будет обрезано по центру в квадрат.',
    'The image will be cropped to a centered square.',
    '图片将按中心裁剪为正方形。',
  );
  String get profileDeletePhotoTitle =>
      _t('Удалить фото профиля?', 'Remove profile photo?', '删除头像？');
  String get profileDeletePhotoBody => _t(
    'Вместо фото будут отображаться ваши инициалы.',
    'Your initials will be shown instead.',
    '将改为显示姓名首字母。',
  );
  String get profileDeletePhotoConfirm => _t('Удалить', 'Remove', '删除');
  String get profilePhotoPermissionTitle =>
      _t('Нужен доступ', 'Permission needed', '需要权限');
  String get profilePhotoLibraryPermissionBody => _t(
    'Чтобы выбрать фото, разрешите доступ к медиатеке в настройках устройства.',
    'To choose a photo, allow photo library access in Settings.',
    '请在系统设置中允许访问相册以选择照片。',
  );
  String get profilePhotoCameraPermissionBody => _t(
    'Чтобы сделать фото, разрешите доступ к камере в настройках устройства.',
    'To take a photo, allow camera access in Settings.',
    '请在系统设置中允许访问相机以拍照。',
  );
  String get profilePhotoOpenSettings =>
      _t('Открыть настройки', 'Open Settings', '打开设置');
  String get profilePhotoUploadFailedTitle =>
      _t('Не удалось загрузить', 'Upload failed', '上传失败');
  String get profilePhotoUploadFailedBody => _t(
    'Проверьте соединение и попробуйте ещё раз.',
    'Check your connection and try again.',
    '请检查网络后重试。',
  );
  String get profilePhotoRetry => _t('Повторить', 'Retry', '重试');
  String get profilePhotoErrorTitle =>
      _t('Фото профиля', 'Profile photo', '头像');
  String get profilePhotoErrorGeneric => _t(
    'Не удалось обновить фото профиля. Попробуйте ещё раз.',
    'Couldn’t update your profile photo. Try again.',
    '无法更新头像，请重试。',
  );
  String get profilePhotoErrorProcess => _t(
    'Не удалось обработать изображение. Выберите другое фото.',
    'Couldn’t process this image. Choose another photo.',
    '无法处理该图片，请换一张。',
  );
  String get profileEnablePush =>
      _t('Разрешить push-уведомления', 'Allow push notifications', '允许推送通知');
  String get profileOpenNotificationSettings =>
      _t('Открыть настройки', 'Open Settings', '打开设置');
  String get profilePushDeniedHint => _t(
    'Уведомления запрещены. Разрешите их в настройках системы.',
    'Notifications are blocked. Enable them in system settings.',
    '通知已被禁用，请在系统设置中开启。',
  );
  String get profileDeclinePush => _t('Не сейчас', 'Not now', '暂不');
  String get profilePushPermissionTitle =>
      _t('Разрешение системы', 'System permission', '系统权限');
  String get profilePushPermissionHint => _t(
    'Статус push-уведомлений на этом устройстве.',
    'Push notification status on this device.',
    '此设备的推送通知状态。',
  );
  String get profilePushPermissionUpdated => _t(
    'Разрешение на уведомления обновлено',
    'Notification permission updated',
    '通知权限已更新',
  );
  String get profilePushPermissionDenied =>
      _t('Разрешение не выдано', 'Permission not granted', '未获得权限');
  String get profilePushStatusGranted => _t('Разрешены', 'Allowed', '已允许');
  String get profilePushStatusDenied => _t('Запрещены', 'Blocked', '已禁止');
  String get profilePushStatusUnknown => _t('Не настроены', 'Not set', '未设置');
  String get profilePushEnabledHint => _t(
    'Push используется для бронирований, купонов и сообщений.',
    'Push is used for bookings, coupons, and messages.',
    '推送用于预订、优惠券和消息提醒。',
  );
  String get profileClearLocalData =>
      _t('Очистить локальные данные', 'Clear local data', '清除本地数据');
  String get profileClearLocalDataTitle =>
      _t('Очистить локальные данные?', 'Clear local data?', '清除本地数据？');
  String get profileClearLocalDataBody => _t(
    'Сохранённые места и локальные настройки на этом устройстве будут удалены.',
    'Saved places and local settings on this device will be removed.',
    '将删除此设备上的已收藏地点和本地设置。',
  );
  String get profileClearLocalDataDone => _t(
    'Локальные настройки и сохранения очищены',
    'Local settings and saves cleared',
    '本地设置与收藏已清除',
  );
  String get profilePrivacyLocationTitle => _t('Геопозиция', 'Location', '定位');
  String get profilePrivacyLocationBody => _t(
    'Используется только для построения маршрута и поиска мест рядом.',
    'Used only for directions and finding places nearby.',
    '仅用于规划路线和查找附近地点。',
  );
  String get profilePrivacyLocalTitle =>
      _t('Локальные данные', 'Local data', '本地数据');
  String get profilePrivacyLocalBody => _t(
    'Сохранённые места и настройки гостя остаются на этом устройстве.',
    'Saved places and guest settings stay on this device.',
    '已收藏地点和游客设置仅保存在本设备。',
  );
  String get profileAboutAppName => 'Ateno';
  String get profileAboutVersionLabel => _t('Версия', 'Version', '版本');
  String get profilePrivacyPolicy =>
      _t('Политика конфиденциальности', 'Privacy Policy', '隐私政策');
  String get profileTermsOfUse =>
      _t('Условия использования', 'Terms of Use', '使用条款');
  String get profileHelpIntroTitle =>
      _t('Чем помочь?', 'How can we help?', '需要帮助吗？');
  String get profileHelpIntroBody => _t(
    'Популярные вопросы о картах, адресах и поездках.',
    'Popular questions about maps, addresses, and trips.',
    '关于地图、地址和行程的常见问题。',
  );
  String get profileAccountSettingsSemantics =>
      _t('Открыть настройки аккаунта', 'Open account settings', '打开账户设置');
  String get profileSignInSemantics =>
      _t('Войти в аккаунт', 'Sign in to your account', '登录账户');
  String get profileOpenTripsSemantics =>
      _t('Открыть вкладку Поездки', 'Open Trips tab', '打开行程页');
  String get profileIdentityGuestSemantics => _t(
    'Гостевой профиль. Войдите, чтобы сохранять данные между устройствами',
    'Guest profile. Sign in to sync data across devices',
    '游客资料。登录后可在多设备同步数据',
  );
  String profileIdentitySignedInSemantics(String name, String subtitle) => _t(
    'Аккаунт $name. $subtitle. Открыть настройки аккаунта',
    'Account $name. $subtitle. Open account settings',
    '账户 $name。$subtitle。打开账户设置',
  );
  String profileCitySemantics(String city) =>
      _t('Текущий город: $city', 'Current city: $city', '当前城市：$city');
  String profileLanguageSemantics(String language) => _t(
    'Язык приложения: $language',
    'App language: $language',
    '应用语言：$language',
  );
  String profileAppearanceSemantics(String value) =>
      _t('Оформление: $value', 'Appearance: $value', '外观：$value');
  String profileSavedCountSemantics(int count) =>
      count <= 0 ? profileSavedPlaces : '$profileSavedPlaces, $count';
  String get profileLanguageSaved =>
      _t('Язык сохранён', 'Language saved', '语言已保存');

  // Onboarding
  String get onboardingBack => _t('Назад', 'Back', '返回');
  String get onboardingContinue => _t('Продолжить', 'Continue', '继续');
  String get onboardingFinish => _t('Начать', 'Get started', '开始');
  String onboardingStepOf(int step, int total) =>
      _t('$step из $total', '$step of $total', '$step / $total');
  String get onboardingNameTitle =>
      _t('Как вас зовут?', 'What’s your name?', '怎么称呼您？');
  String get onboardingNameSubtitle => _t(
    'Имя появится в профиле и поможет персонализировать поездку.',
    'Your name appears in your profile and helps personalize the trip.',
    '姓名会显示在个人资料中，并用于个性化行程。',
  );
  String get onboardingNamePlaceholder => _t('Ваше имя', 'Your name', '您的姓名');
  String get onboardingCityTitle =>
      _t('Куда едете?', 'Where are you going?', '您要去哪里？');
  String get onboardingCitySubtitle => _t(
    'Выберите город — так мы подберём места и маршруты рядом.',
    'Pick a city so we can recommend nearby places and routes.',
    '选择城市，我们会为您推荐附近的地点和路线。',
  );
  String get onboardingInterestsTitle =>
      _t('Что вам интересно?', 'What are you into?', '您感兴趣什么？');
  String get onboardingInterestsSubtitle => _t(
    'Отметьте категории — рекомендации станут точнее.',
    'Select categories to make recommendations more accurate.',
    '勾选兴趣分类，推荐会更精准。',
  );

  // Messaging
  String get messages => _t('Сообщения', 'Messages', '消息');
  String get plans => _t('Планы', 'Plans', '计划');
  String get tripsSubtitle => _t(
    'Сообщения, бронирования и сохранённые места',
    'Messages, bookings, and saved places',
    '消息、预订与已收藏地点',
  );
  String get messagesEncrypted =>
      _t('Соединение защищено', 'Connection secured', '连接已加密');
  String get messagesEmptyTitle =>
      _t('Диалогов пока нет', 'No conversations yet', '暂无对话');
  String get messagesEmptyBody => _t(
    'Откройте карточку заведения и нажмите «Написать бизнесу» — переписка появится здесь.',
    'Open a place and tap “Message business” — the chat will show up here.',
    '打开商家详情并点击“联系商家”，对话会出现在这里。',
  );
  String get messagesEmptyCompose => _t(
    'Начните диалог с заведением — первое сообщение создаст переписку.',
    'Start a chat with a business — your first message creates the thread.',
    '开始与商家对话——第一条消息会创建会话。',
  );
  String get messagesLoading => _t('Загрузка…', 'Loading…', '加载中…');
  String get messagesRetry => _t('Повторить', 'Retry', '重试');
  String get messagesRefresh => _t('Обновить', 'Refresh', '刷新');
  String get messagesExplorePlaces =>
      _t('Смотреть места', 'Browse places', '浏览地点');
  String get messagesGuestTitle => _t(
    'Войдите, чтобы писать бизнесам',
    'Sign in to message businesses',
    '登录后联系商家',
  );
  String get messagesGuestBody => _t(
    'Переписка и уведомления доступны после входа. В гостевом режиме сообщения не синхронизируются.',
    'Chats and notifications need an account. Guest mode can’t sync messages.',
    '登录后可使用聊天与通知。游客模式无法同步消息。',
  );
  String get bookingsGuestTitle => _t(
    'Войдите, чтобы видеть бронирования',
    'Sign in to see your bookings',
    '登录后查看预订',
  );
  String get bookingsGuestBody => _t(
    'Подтверждения, QR и статус записей хранятся в аккаунте.',
    'Confirmations, QR codes, and booking status live in your account.',
    '确认信息、二维码和预订状态保存在账户中。',
  );
  String get chatOnline => _t('в сети', 'online', '在线');
  String get chatOffline => _t('не в сети', 'offline', '离线');
  String get chatEmpty => _t(
    'Пока нет сообщений\nНапишите первое сообщение бизнесу',
    'No messages yet\nSend the first message to the business',
    '暂无消息\n给商家发送第一条消息',
  );
  String get chatMessageHint => _t('Сообщение…', 'Message…', '输入消息…');
  String get chatSend => _t('Отправить', 'Send', '发送');
  String get chatSaveEdit => _t('Сохранить', 'Save', '保存');
  String get chatEditing =>
      _t('Редактирование сообщения', 'Editing message', '正在编辑消息');
  String get chatCancel => _t('Отмена', 'Cancel', '取消');
  String get chatCopy => _t('Копировать', 'Copy', '复制');
  String get chatEdit => _t('Править', 'Edit', '编辑');
  String get chatDelete => _t('Удалить', 'Delete', '删除');
  String get chatReport => _t('Пожаловаться', 'Report', '举报');
  String get chatEncryptionTitle =>
      _t('Безопасное соединение', 'Secure connection', '安全连接');
  String get chatEncryptionBody => _t(
    'Сообщения между вашим устройством и сервисом передаются по защищённому соединению. Это помогает защитить данные от перехвата во время передачи.\n\nМы постоянно работаем над улучшением безопасности сервиса.',
    'Messages between your device and the service travel over a secure connection. This helps protect data from interception in transit.\n\nWe continuously improve the security of the service.',
    '您的设备与服务之间通过加密连接传输消息，有助于防止传输过程中被截获。\n\n我们会持续提升服务安全性。',
  );
  String get chatConnectionProtected =>
      _t('Соединение защищено', 'Connection secured', '连接已加密');
  String get chatConnectionProtectedLong => _t(
    'Сообщения передаются по защищённому соединению',
    'Messages are sent over a secure connection',
    '消息通过加密连接传输',
  );
  String get chatPhoto => _t('Фото', 'Photo', '照片');
  String get chatVideo => _t('Видео', 'Video', '视频');
  String get chatVoice => _t('Голос', 'Voice', '语音');
  String get chatLocation => _t('Геопозиция', 'Location', '位置');
  String get chatLocationTitle =>
      _t('Отправить геопозицию', 'Send location', '发送位置');
  String get chatLocationSubtitle => _t(
    'Выберите место или точку на карте',
    'Choose a place or a point on the map',
    '选择地点或在地图上选点',
  );
  String get chatLocationGpsFailed => _t(
    'Не удалось определить GPS. Выберите точку вручную.',
    'Couldn’t get GPS. Pick a point manually.',
    '无法获取 GPS，请手动选点。',
  );
  String get chatLocationUnavailableTitle =>
      _t('Геопозиция недоступна', 'Location unavailable', '无法获取位置');
  String get chatLocationUnavailableBody => _t(
    'Проверьте разрешение или выберите место вручную.',
    'Check permission or choose a place manually.',
    '请检查权限，或手动选择地点。',
  );
  String get chatLocationServicesOff => _t(
    'Службы геолокации выключены. Включите их в настройках устройства.',
    'Location services are off. Turn them on in device settings.',
    '定位服务已关闭，请在系统设置中开启。',
  );
  String get chatLocationDenied => _t(
    'Нужен доступ к геолокации, чтобы отправить текущее место.',
    'Location access is needed to send your current place.',
    '需要定位权限才能发送当前位置。',
  );
  String get chatLocationDeniedForever => _t(
    'Геолокация запрещена. Разрешите её в настройках приложения.',
    'Location is blocked. Allow it in app settings.',
    '定位权限已被禁用，请在应用设置中开启。',
  );
  String get chatLocationRetry => _t('Повторить', 'Retry', '重试');
  String get chatLocationOpenSettings =>
      _t('Открыть настройки', 'Open Settings', '打开设置');
  String get chatLocationUseMine =>
      _t('Использовать мою геопозицию', 'Use my location', '使用我的位置');
  String get chatLocationSearchHint =>
      _t('Найти место или адрес', 'Find a place or address', '搜索地点或地址');
  String get chatLocationSearchUnsupported => _t(
    'Поиск адресов пока недоступен — выберите точку на карте или из списка.',
    'Address search isn’t available yet — pick a map point or a list item.',
    '暂不支持地址搜索——请在地图上选点或从列表选择。',
  );
  String get chatLocationMapHint => _t(
    'Перемещайте карту, чтобы выбрать точку',
    'Move the map to choose a point',
    '移动地图以选择位置',
  );
  String get chatLocationSelected =>
      _t('Выбранное место', 'Selected place', '已选地点');
  String get chatLocationPopular =>
      _t('Популярные рядом', 'Popular nearby', '附近热门');
  String get chatLocationManual =>
      _t('Ввести координаты вручную', 'Enter coordinates', '手动输入坐标');
  String get chatLocationApplyCoords => _t('Применить', 'Apply', '应用');
  String get chatLocationInvalidCoords => _t(
    'Введите корректные широту (−90…90) и долготу (−180…180).',
    'Enter a valid latitude (−90…90) and longitude (−180…180).',
    '请输入有效的纬度（−90…90）和经度（−180…180）。',
  );
  String get chatLocationCurrent =>
      _t('Текущее местоположение', 'Current location', '当前位置');
  String get chatLocationLat => _t('Широта', 'Latitude', '纬度');
  String get chatLocationLng => _t('Долгота', 'Longitude', '经度');
  String get chatLocationSend =>
      _t('Отправить это место', 'Send this place', '发送此位置');
  String get chatLocationMyLabel => _t('Моя геолокация', 'My location', '我的位置');
  String get chatLocationLocating =>
      _t('Определяем геопозицию…', 'Getting location…', '正在定位…');
  String get chatToday => _t('Сегодня', 'Today', '今天');
  String get chatYesterday => _t('Вчера', 'Yesterday', '昨天');
  String get chatEdited => _t('изменено', 'edited', '已编辑');
  String get chatDeleted => _t('Сообщение удалено', 'Message deleted', '消息已删除');
  String get chatSent => _t('отправлено', 'sent', '已发送');
  String get chatRead => _t('прочитано', 'read', '已读');
  String get chatBusinessInfo => _t('О заведении', 'About the place', '商家信息');
  String get chatBusinessUnavailable => _t(
    'Карточка заведения пока недоступна.',
    'Place details aren’t available yet.',
    '商家详情暂不可用。',
  );
  String get chatBusinessOpenCard => _t('Страница места', 'Place page', '地点页面');
  String get chatBusinessRoute => _t('Маршрут', 'Directions', '路线');
  String get chatBusinessBook => _t('Забронировать', 'Book', '预订');
  String get chatBusinessAddress => _t('Адрес', 'Address', '地址');
  String get chatBusinessCategory => _t('Категория', 'Category', '分类');
  String get chatBusinessHours => _t('Сейчас', 'Now', '当前');
  String get chatBusinessOpen => _t('Открыто', 'Open', '营业中');
  String get chatBusinessOpenNow => _t('Открыто сейчас', 'Open now', '正在营业');
  String get chatBusinessClosed => _t('Закрыто', 'Closed', '已打烊');
  String get chatBusinessRating => _t('Рейтинг', 'Rating', '评分');
  String get chatBusinessResponds =>
      _t('отвечает в чате', 'replies in chat', '会回复消息');
  String get chatBusinessOffline => _t('не в сети', 'offline', '离线');
  String get chatBusinessMore => _t('Ещё', 'More', '更多');
  String get chatBusinessLess => _t('Свернуть', 'Show less', '收起');
  String get chatBusinessCopyAddress =>
      _t('Скопировать адрес', 'Copy address', '复制地址');
  String get chatBusinessReportPlace =>
      _t('Пожаловаться на место', 'Report place', '举报地点');
  String get chatMessagesProtected =>
      _t('Соединение защищено', 'Connection secured', '连接已加密');

  String chatBusinessReviews(int count) => switch (_lang) {
    'en' => count == 1 ? '$count review' : '$count reviews',
    'zh' => '$count 条评价',
    _ =>
      count == 1
          ? '$count отзыв'
          : (count > 1 && count < 5)
          ? '$count отзыва'
          : '$count отзывов',
  };

  String tripsUnreadSemantics(int count) {
    if (count <= 0) return trips;
    return switch (_lang) {
      'en' =>
        count == 1
            ? '$trips, 1 unread message'
            : '$trips, $count unread messages',
      'zh' => '$trips，有 $count 条未读消息',
      _ =>
        count == 1
            ? '$trips, 1 непрочитанное сообщение'
            : count < 5
            ? '$trips, $count непрочитанных сообщения'
            : '$trips, $count непрочитанных сообщений',
    };
  }

  String unreadBadgeLabel(int count) {
    if (count <= 0) return '';
    if (count > 99) return '99+';
    return '$count';
  }

  // Booking create flow
  String get bookingFlowTitle => _t('Бронирование', 'Booking', '预订');
  String get bookingFlowSubtitle =>
      _t('Выберите детали посещения', 'Choose your visit details', '选择到店详情');
  String get bookingFlowService => _t('Услуга', 'Service', '服务');
  String get bookingFlowLocation => _t('Локация', 'Location', '地点');
  String get bookingFlowDate => _t('Дата', 'Date', '日期');
  String get bookingFlowGuests =>
      _t('Количество гостей', 'Number of guests', '人数');
  String get bookingFlowAvailableTimes =>
      _t('Доступное время', 'Available times', '可选时间');
  String get bookingFlowSummary =>
      _t('Ваше бронирование', 'Your booking', '您的预订');
  String get bookingFlowConfirm =>
      _t('Подтвердить бронирование', 'Confirm booking', '确认预订');
  String bookingFlowConfirmWithPrice(String price) =>
      _t('Подтвердить · $price', 'Confirm · $price', '确认 · $price');
  String get bookingFlowNextDay => _t('на следующий день', 'next day', '次日');
  String get bookingFlowNoTimes => _t(
    'На выбранную дату нет свободного времени. Выберите другой день.',
    'No open times on this date. Pick another day.',
    '当天暂无空位，请换一天试试。',
  );
  String get bookingFlowRetry => _t('Повторить', 'Retry', '重试');
  String get bookingFlowLoadingServices =>
      _t('Загружаем услуги…', 'Loading services…', '正在加载服务…');
  String get bookingFlowLoadingLocations =>
      _t('Загружаем локации…', 'Loading locations…', '正在加载地点…');
  String get bookingFlowLoadingSlots =>
      _t('Загружаем время…', 'Loading times…', '正在加载时段…');
  String get bookingFlowSubmitting =>
      _t('Создаём бронирование…', 'Creating booking…', '正在创建预订…');
  String get bookingFlowIncomplete => _t(
    'Выберите услугу, локацию, дату и время',
    'Choose a service, location, date, and time',
    '请选择服务、地点、日期与时间',
  );
  String get bookingFlowNotConfiguredTitle =>
      _t('Бронирование ещё не настроено', 'Booking isn’t set up yet', '暂未开通预订');
  String bookingFlowNotConfiguredBody(String businessName) => _t(
    '«$businessName» пока не добавил услуги или локации для записи. Можете написать бизнесу — или заглянуть позже.',
    '“$businessName” hasn’t added bookable services or locations yet. Message the business — or check back later.',
    '「$businessName」尚未添加可预约服务或地点。可联系商家，或稍后再试。',
  );
  String get bookingFlowMessageBusiness =>
      _t('Написать бизнесу', 'Message business', '联系商家');
  String get bookingFlowBack => _t('Назад', 'Back', '返回');
  String get bookingFlowSubmitFailed => _t(
    'Не удалось создать бронирование. Попробуйте ещё раз.',
    'Couldn’t create the booking. Please try again.',
    '无法创建预订，请重试。',
  );
  String get bookingFlowStaff => _t('Специалист', 'Specialist', '服务人员');
  String get bookingFlowDecreaseGuests =>
      _t('Уменьшить число гостей', 'Decrease guests', '减少人数');
  String get bookingFlowIncreaseGuests =>
      _t('Увеличить число гостей', 'Increase guests', '增加人数');

  // Venue coupons
  String get couponsVenueTitle =>
      _t('Купоны заведения', 'Venue coupons', '商家优惠券');
  String get couponsGlobalTitle => _t('Купоны', 'Coupons', '优惠券');
  String get couponsBusinessFallback => _t('Заведение', 'Business', '商家');
  String couponsAvailableCount(int count) {
    switch (_lang) {
      case 'en':
        return count == 1 ? '1 available coupon' : '$count available coupons';
      case 'zh':
        return '$count 张可用优惠券';
      default:
        final n = count.abs() % 100;
        final n1 = n % 10;
        if (n > 10 && n < 20) return '$count доступных купонов';
        if (n1 == 1) return '$count доступный купон';
        if (n1 >= 2 && n1 <= 4) return '$count доступных купона';
        return '$count доступных купонов';
    }
  }

  String couponsValidUntil(String date) =>
      _t('Действует до $date', 'Valid until $date', '有效期至 $date');
  String get couponsSaveAction => _t('Сохранить купон', 'Save coupon', '领取优惠券');
  String get couponsSaving => _t('Сохраняем…', 'Saving…', '领取中…');
  String get couponsSavedState => _t('Сохранён', 'Saved', '已领取');
  String get couponsActiveState => _t('Активен', 'Active', '有效');
  String get couponsUsedState => _t('Использован', 'Used', '已使用');
  String get couponsExpiredState =>
      _t('Срок действия истёк', 'Expired', '已过期');
  String get couponsExpiredBadge => _t('Истёк', 'Expired', '已过期');
  String get couponsUnavailableState => _t('Недоступен', 'Unavailable', '不可用');
  String get couponsAvailableState => _t('Доступен', 'Available', '可领取');
  String get couponsOpenWallet =>
      _t('Открыть купон', 'Open coupon', '查看优惠券');
  String get couponsEmptyTitle =>
      _t('Купонов пока нет', 'No coupons yet', '暂无优惠券');
  String get couponsEmptyBodyBusiness => _t(
    'Новые предложения этого заведения появятся здесь.',
    'New offers from this venue will show up here.',
    '该商家的新优惠会出现在这里。',
  );
  String get couponsEmptyBodyGlobal => _t(
    'Сейчас нет активных предложений. Загляните позже.',
    'There are no active offers right now. Check back later.',
    '目前没有可用优惠，稍后再来看看。',
  );
  String get couponsMessageBusiness =>
      _t('Написать бизнесу', 'Message business', '联系商家');
  String get couponsBack => _t('Назад', 'Back', '返回');
  String get couponsLoadFailed => _t(
    'Не удалось загрузить купоны. Попробуйте ещё раз.',
    'Couldn’t load coupons. Please try again.',
    '优惠券加载失败，请重试。',
  );
  String get couponsRetry => _t('Повторить', 'Retry', '重试');
  String get couponsSaveFailed => _t(
    'Не удалось сохранить купон. Попробуйте ещё раз.',
    'Couldn’t save this coupon. Please try again.',
    '领取失败，请重试。',
  );
  String get couponsWalletTitle => _t('Мои купоны', 'My coupons', '我的优惠券');
  String couponsActiveCount(int count) {
    switch (_lang) {
      case 'en':
        return count == 1 ? '1 active coupon' : '$count active coupons';
      case 'zh':
        return '$count 张有效优惠券';
      default:
        final n = count.abs() % 100;
        final n1 = n % 10;
        if (n > 10 && n < 20) return '$count активных купонов';
        if (n1 == 1) return '$count активный купон';
        if (n1 >= 2 && n1 <= 4) return '$count активных купона';
        return '$count активных купонов';
    }
  }

  String get couponsWalletEmptyTitle =>
      _t('Пока пусто', 'Nothing here yet', '还没有优惠券');
  String get couponsWalletEmptyBody => _t(
    'Сохранённых купонов пока нет. Откройте карточку заведения и заберите предложение, когда оно появится.',
    'No saved coupons yet. Open a venue and claim an offer when it appears.',
    '还没有已领取的优惠券。打开商家详情，有优惠时即可领取。',
  );
  String get couponsFindAction => _t('Найти купоны', 'Find coupons', '发现优惠券');
  String get couponsShowQrHint => _t(
    'Покажите QR-код сотруднику заведения',
    'Show this QR code to venue staff',
    '向店员出示此二维码核销',
  );
  String get couponsShowQrAction =>
      _t('Показать QR-код', 'Show QR code', '出示二维码');
  String get couponsCopyCode =>
      _t('Скопировать код', 'Copy code', '复制优惠码');
  String get couponsEnlargeQr => _t('Увеличить QR', 'Enlarge QR', '放大二维码');
  String get couponsCloseQr => _t('Закрыть', 'Close', '关闭');
  String couponsUntilShort(String date) => _t('до $date', 'until $date', '至 $date');
  String get couponsActionsTitle => _t('Действия', 'Actions', '操作');
  String get couponsAddReminder =>
      _t('Добавить напоминание', 'Add reminder', '添加提醒');
  String get couponsAddReminderSubtitle => _t(
    'Напомнить о сроке действия купона',
    'Remind me before this coupon expires',
    '优惠到期前提醒',
  );
  String get couponsAddToGoogleWallet =>
      _t('Добавить в Google Wallet', 'Add to Google Wallet', '加入 Google Wallet');
  String get couponsAlreadyInWallet =>
      _t('Уже в кошельке', 'Already in wallet', '已在钱包中');
  String get couponsDetailTitle =>
      _t('Детали купона', 'Coupon details', '优惠券详情');
  String get couponsCodeLabel => _t('Код купона', 'Coupon code', '优惠码');
  String get couponsAlreadyUsed =>
      _t('Купон уже использован', 'Coupon already used', '优惠券已使用');
  String get couponsExpiredMessage => _t(
    'Срок действия купона истёк',
    'This coupon has expired',
    '优惠券已过期',
  );
  String get couponsRedemptionUnavailable => _t(
    'Использование купона пока недоступно',
    'Coupon redemption is not available yet',
    '暂不支持核销',
  );
  String get couponsTermsTitle => _t('Условия', 'Terms', '使用条件');
  String get couponsTermsValidFrom =>
      _t('Действует с', 'Valid from', '开始日期');
  String get couponsTermsValidUntil =>
      _t('Действует до', 'Valid until', '结束日期');
  String get couponsTermsMinSpend =>
      _t('Минимальный заказ', 'Minimum spend', '最低消费');
  String get couponsTermsMaxDiscount =>
      _t('Максимальная скидка', 'Maximum discount', '最高优惠');
  String get couponsTermsPerUser =>
      _t('Лимит на пользователя', 'Per-user limit', '每人限用');
  String get couponsTermsCombinable =>
      _t('Совмещение', 'Stacking', '叠加规则');
  String get couponsTermsNotCombinable => _t(
    'Нельзя совмещать с другими предложениями',
    'Cannot be combined with other offers',
    '不可与其他优惠叠加',
  );
  String get couponsTermsOther => _t('Подробности', 'Details', '说明');
  String get couponsHistoryTitle => _t('История', 'History', '状态记录');
  String get couponsHistorySaved =>
      _t('Купон сохранён', 'Coupon saved', '已领取');
  String get couponsHistoryUsed =>
      _t('Купон использован', 'Coupon redeemed', '已核销');
  String get couponsHistoryUsePending =>
      _t('Использование', 'Redemption', '核销');
  String get couponsHistoryAwaiting => _t('Ожидается', 'Pending', '待使用');
  String get couponsRemoveAction =>
      _t('Удалить из кошелька', 'Remove from wallet', '移出钱包');
  String get couponsRemoveConfirmTitle =>
      _t('Удалить купон?', 'Remove coupon?', '移出优惠券？');
  String get couponsRemoveConfirmBody => _t(
    'Купон исчезнет из ваших сохранённых. Само предложение у заведения останется.',
    'This removes the coupon from your wallet. The venue offer itself stays available.',
    '只会从你的钱包移除，商家优惠本身仍保留。',
  );
  String get couponsRemovedFeedback =>
      _t('Купон удалён', 'Coupon removed', '已移出');
  String get couponsShareAction => _t('Поделиться', 'Share', '分享');
  String get couponsAddToAppleWallet =>
      _t('Добавить в Apple Wallet', 'Add to Apple Wallet', '加入 Apple Wallet');
  String get couponsDetailLoadFailed => _t(
    'Не удалось загрузить купон',
    'Couldn’t load this coupon',
    '无法加载此优惠券',
  );

  // Booking detail
  String get bookingDetailTitle =>
      _t('Детали бронирования', 'Booking details', '预订详情');
  String get bookingCreatedTitle =>
      _t('Бронирование создано', 'Booking created', '预订已创建');
  String get bookingCreatedBannerTitle => _t('Готово', 'All set', '完成');
  String get bookingCreatedBannerBody => _t(
    'Запись сохранена. Добавьте её в календарь или Wallet, чтобы не забыть визит.',
    'Your booking is saved. Add it to Calendar or Wallet so you don’t miss the visit.',
    '预订已保存。可加入日历或钱包，以免错过到店时间。',
  );
  String get bookingLoadError => _t(
    'Не удалось загрузить бронирование',
    'Couldn’t load this booking',
    '无法加载此预订',
  );
  String get bookingIdLabel => _t('Код брони', 'Booking ID', '预订编号');
  String get bookingQrCaption => _t(
    'Покажите QR на входе для отметки',
    'Show this QR at the entrance to check in',
    '到店时出示此二维码完成签到',
  );
  String get bookingCopyCode => _t('Скопировать', 'Copy', '复制');
  String get bookingCopyBookingNumber =>
      _t('Скопировать номер бронирования', 'Copy booking number', '复制预订编号');
  String get bookingShare => _t('Поделиться', 'Share', '分享');
  String get bookingSaveImage => _t('Сохранить', 'Save', '保存');
  String get bookingSaveQr => _t('Сохранить QR-код', 'Save QR code', '保存二维码');
  String get bookingCodeCopied => _t('Код скопирован', 'Code copied', '编号已复制');
  String get bookingQrSaved =>
      _t('QR готов к сохранению', 'QR ready to save', '二维码已准备好保存');
  String get bookingQuickActions =>
      _t('Быстрые действия', 'Quick actions', '快捷操作');
  String get bookingWalletSubtitle =>
      _t('Пропуск с QR для входа', 'Pass with QR for check-in', '含二维码的入场凭证');
  String get bookingWalletAdded => _t('Добавлено', 'Added', '已添加');
  String get bookingWalletUnavailable => _t(
    'Недоступно на этом устройстве',
    'Unavailable on this device',
    '此设备不可用',
  );
  String get bookingWalletPreviewSkipped => _t(
    'Режим preview: в Apple Wallet ничего не добавляется — нужен боевой API и .pkpass.',
    'Preview mode: nothing is added to Apple Wallet — needs a live API and .pkpass.',
    '预览模式：不会真正加入 Apple Wallet，需正式 API 与 .pkpass。',
  );
  String get bookingFooterWallet => _t('Wallet', 'Wallet', '钱包');
  String get bookingFooterCalendar => _t('Календарь', 'Calendar', '日历');
  String get bookingFooterShare => _t('Поделиться', 'Share', '分享');
  String get bookingMoreMenu => _t('Ещё', 'More', '更多');
  String get bookingMenuGoogleCalendar =>
      _t('Google Calendar', 'Google Calendar', 'Google 日历');
  String get bookingMenuAppleCalendar =>
      _t('Apple Calendar', 'Apple Calendar', '日历');
  String get bookingMenuOutlook => _t('Outlook', 'Outlook', 'Outlook');
  String get bookingChooseCalendar =>
      _t('Добавить в календарь', 'Add to calendar', '添加到日历');
  String get bookingAppleCalendarUnavailable =>
      _t('Доступно на iPhone', 'Available on iPhone', '仅支持 iPhone');
  String get bookingAppleCalendarSubtitle => _t(
    'Создать событие в Календаре',
    'Create an event in Calendar',
    '添加到“日历”',
  );
  String get bookingGoogleCalendarSubtitle => _t(
    'Открыть в Google Calendar',
    'Open in Google Calendar',
    '在 Google 日历中打开',
  );
  String get bookingOutlookSubtitle =>
      _t('Открыть в Outlook', 'Open in Outlook', '在 Outlook 中打开');
  String get bookingCalendarOpened => _t(
    'Календарь открыт — подтвердите событие.',
    'Calendar opened — confirm the event.',
    '日历已打开 — 请确认事件。',
  );
  String get bookingTimelineTitle => _t('Статус', 'Status', '状态');
  String get bookingTimelineCreated => _t('Создано', 'Created', '已创建');
  String get bookingTimelineJustNow => _t('Только что', 'Just now', '刚刚');
  String get bookingTimelineVisit => _t('Визит', 'Visit', '到店');
  String get bookingTimelineVisitHint =>
      _t('Покажите QR при входе', 'Show your QR at the entrance', '到店出示二维码');
  String get bookingManageTitle =>
      _t('Управление бронированием', 'Manage booking', '管理预订');
  String get bookingManageMenu =>
      _t('Управление бронированием', 'Manage booking', '管理预订');
  String get bookingRefresh => _t('Обновить', 'Refresh', '刷新');
  String get bookingReschedule =>
      _t('Перенести бронирование', 'Reschedule booking', '改期');
  String get bookingRescheduleScreenTitle =>
      _t('Перенос бронирования', 'Reschedule booking', '改期');
  String get bookingRescheduleSubtitle => _t(
    'Выберите новую дату и доступное время',
    'Pick a new date and available time',
    '选择新的日期和可用时间',
  );
  String get bookingSelectDate => _t('Дата', 'Date', '日期');
  String get bookingSelectTime => _t('Время', 'Time', '时间');
  String get bookingNoSlots => _t(
    'На этот день нет свободных слотов. Выберите другую дату.',
    'No open slots on this day. Try another date.',
    '当天暂无空位，请换一天试试。',
  );
  String get bookingLoadingSlots =>
      _t('Загружаем слоты…', 'Loading slots…', '正在加载时段…');
  String get bookingConfirmReschedule =>
      _t('Подтвердить перенос', 'Confirm reschedule', '确认改期');
  String get bookingSubmitting => _t('Сохраняем…', 'Saving…', '保存中…');
  String get bookingRescheduleConfirm => _t('Сохранить', 'Save', '保存');
  String get bookingReschedulePickerTitle =>
      _t('Новая дата визита', 'New visit time', '新的到店时间');
  String get bookingRescheduled =>
      _t('Бронирование перенесено.', 'Booking rescheduled.', '预订已改期。');
  String get bookingWaitlist =>
      _t('Встать в лист ожидания', 'Join waitlist', '加入候补名单');
  String get bookingWaitlistScreenTitle =>
      _t('Лист ожидания', 'Waitlist', '候补名单');
  String get bookingWaitlistSubtitle => _t(
    'Если появится место раньше — мы сообщим',
    'If an earlier slot opens up, we’ll notify you',
    '如有更早空位将通知你',
  );
  String get bookingPreferredDate =>
      _t('Желаемая дата', 'Preferred date', '期望日期');
  String get bookingPartySize => _t('Гостей', 'Guests', '人数');
  String get bookingJoinWaitlistConfirm =>
      _t('Встать в лист ожидания', 'Join waitlist', '加入候补名单');
  String get bookingWaitlistJoined =>
      _t('Вы в листе ожидания.', 'You’re on the waitlist.', '已加入候补名单。');
  String get bookingCancel =>
      _t('Отменить бронирование', 'Cancel booking', '取消预订');
  String get bookingCancelSubtitle =>
      _t('Отменить это бронирование', 'Cancel this booking', '取消此预订');
  String get bookingCancelTitle =>
      _t('Отменить бронирование?', 'Cancel booking?', '取消预订？');
  String get bookingCancelBody => _t(
    'Запись будет отменена. При необходимости вы сможете создать новое бронирование.',
    'This booking will be cancelled. You can create a new one later if needed.',
    '预订将被取消。如需可稍后重新预约。',
  );
  String get bookingCancelConfirm =>
      _t('Отменить запись', 'Cancel booking', '取消预订');
  String get bookingCancelled =>
      _t('Бронирование отменено.', 'Booking cancelled.', '预订已取消。');
  String get bookingShareCoupon => _t('Поделиться', 'Share', '分享');
  String bookingQrExpires(String when) =>
      _t('Действует до $when', 'Valid until $when', '有效期至 $when');
  String bookingTimelineStatusBody(String status) {
    final upper = status.toUpperCase();
    if (upper == 'CONFIRMED') {
      return _t(
        'Заведение подтвердило запись',
        'The venue confirmed your booking',
        '商家已确认预订',
      );
    }
    if (upper == 'PENDING') {
      return _t(
        'Ожидает подтверждения заведения',
        'Waiting for the venue to confirm',
        '等待商家确认',
      );
    }
    if (upper == 'COMPLETED') {
      return _t('Визит завершён', 'Visit completed', '到店已完成');
    }
    if (upper.startsWith('CANCEL')) {
      return _t('Бронирование отменено', 'Booking cancelled', '预订已取消');
    }
    return status;
  }
}

class AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const AppStringsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'ru' ||
      locale.languageCode == 'en' ||
      locale.languageCode == 'zh';

  @override
  Future<AppStrings> load(Locale locale) async =>
      AppStrings.forCode(locale.languageCode);

  @override
  bool shouldReload(covariant AppStringsDelegate old) => false;
}
