import 'package:flutter/material.dart';

import 'prefs.dart';

/// Tətbiqdə mövcud olan dillər.
enum AppLanguage {
  az('Azərbaycan', 'AZ'),
  en('English', 'EN'),
  ru('Русский', 'RU');

  const AppLanguage(this.label, this.code);

  final String label;
  final String code;
}

/// İstifadəçi ayarları.
///
/// Dil, görünüş və bildiriş ayarı telefonda saxlanılır: tətbiq
/// bağlanıb açılanda seçimlər itmir.
class AppSettings {
  AppSettings._() {
    language.addListener(_persist);
    themeMode.addListener(_persist);
    notifications.addListener(_persist);
  }

  static final AppSettings instance = AppSettings._();

  static const String _languageKey = 'settings_language';
  static const String _themeKey = 'settings_theme';
  static const String _notificationsKey = 'settings_notifications';

  final ValueNotifier<AppLanguage> language =
      ValueNotifier<AppLanguage>(AppLanguage.az);
  final ValueNotifier<ThemeMode> themeMode =
      ValueNotifier<ThemeMode>(ThemeMode.light);
  final ValueNotifier<bool> notifications = ValueNotifier<bool>(true);

  /// Saxlanmış seçimləri oxuyur. `Prefs.init()`-dan sonra çağırılmalıdır.
  Future<void> load() async {
    final languageCode = Prefs.getString(_languageKey);
    for (final value in AppLanguage.values) {
      if (value.name == languageCode) language.value = value;
    }
    final storedTheme = Prefs.getString(_themeKey);
    // Açılışda standart ağ (açıq) rejim; qaranlıq yalnız seçildikdə açılır.
    themeMode.value = storedTheme == 'dark' ? ThemeMode.dark : ThemeMode.light;
    notifications.value = Prefs.getBool(_notificationsKey, fallback: true);
  }

  void _persist() {
    Prefs.setString(_languageKey, language.value.name);
    Prefs.setString(_themeKey, themeMode.value.name);
    Prefs.setBool(_notificationsKey, notifications.value);
  }
}

/// Dil dəyişdikdə bütün ekranların yenilənməsi üçün.
class AppLocaleScope extends InheritedNotifier<ValueNotifier<AppLanguage>> {
  const AppLocaleScope({
    super.key,
    required ValueNotifier<AppLanguage> notifier,
    required super.child,
  }) : super(notifier: notifier);

  static AppLanguage of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppLocaleScope>();
    return scope?.notifier?.value ?? AppLanguage.az;
  }
}

extension AppLocaleContext on BuildContext {
  AppLanguage get appLanguage => AppLocaleScope.of(this);

  /// Tərcümə: `context.tr('nav.map')`.
  String tr(String key, [Map<String, String>? values]) =>
      AppStrings.lookup(AppLocaleScope.of(this), key, values);
}

/// Bütün interfeys mətnlərinin tərcümələri.
class AppStrings {
  AppStrings._();

  static String lookup(
    AppLanguage language,
    String key, [
    Map<String, String>? values,
  ]) {
    var text = _values[key]?[language] ??
        _extra[key]?[language] ??
        _values[key]?[AppLanguage.az] ??
        _extra[key]?[AppLanguage.az] ??
        key;
    if (values != null) {
      for (final entry in values.entries) {
        text = text.replaceAll('{${entry.key}}', entry.value);
      }
    }
    return text;
  }

  static const Map<String, Map<AppLanguage, String>> _values = {
    // Naviqasiya
    'nav.map': {
      AppLanguage.az: 'Xəritə',
      AppLanguage.en: 'Map',
      AppLanguage.ru: 'Карта',
    },
    'nav.wallet': {
      AppLanguage.az: 'Kartım',
      AppLanguage.en: 'My card',
      AppLanguage.ru: 'Моя карта',
    },
    'nav.receipts': {
      AppLanguage.az: 'Çeklər',
      AppLanguage.en: 'Receipts',
      AppLanguage.ru: 'Чеки',
    },
    'nav.requests': {
      AppLanguage.az: 'Sorğular',
      AppLanguage.en: 'Requests',
      AppLanguage.ru: 'Запросы',
    },
    'nav.scanner': {
      AppLanguage.az: 'Skaner',
      AppLanguage.en: 'Scanner',
      AppLanguage.ru: 'Сканер',
    },
    'nav.profile': {
      AppLanguage.az: 'Profil',
      AppLanguage.en: 'Profile',
      AppLanguage.ru: 'Профиль',
    },

    // Giriş
    'login.subtitle': {
      AppLanguage.az: 'Bələdçi girişi',
      AppLanguage.en: 'Guide sign-in',
      AppLanguage.ru: 'Вход для гида',
    },
    'login.identifier': {
      AppLanguage.az: 'Telefon və ya e-poçt',
      AppLanguage.en: 'Phone or email',
      AppLanguage.ru: 'Телефон или эл. почта',
    },
    'login.password': {
      AppLanguage.az: 'Parol',
      AppLanguage.en: 'Password',
      AppLanguage.ru: 'Пароль',
    },
    'login.notConfigured': {
      AppLanguage.az: 'Server ünvanı təyin olunmayıb (API_BASE_URL).',
      AppLanguage.en: 'Server address is not set (API_BASE_URL).',
      AppLanguage.ru: 'Адрес сервера не задан (API_BASE_URL).',
    },
    'login.submit': {
      AppLanguage.az: 'Daxil ol',
      AppLanguage.en: 'Sign in',
      AppLanguage.ru: 'Войти',
    },
    'login.note': {
      AppLanguage.az:
          'Yeni bələdçi hesabları administrator təsdiqi ilə yaradılır.',
      AppLanguage.en:
          'New guide accounts are created with administrator approval.',
      AppLanguage.ru:
          'Новые аккаунты гидов создаются с одобрения администратора.',
    },
    'login.emptyFields': {
      AppLanguage.az: 'Bütün sahələri doldurun.',
      AppLanguage.en: 'Fill in all fields.',
      AppLanguage.ru: 'Заполните все поля.',
    },

    // Xəritə
    'map.locationServiceOff': {
      AppLanguage.az: 'Cihazda məkan xidməti söndürülüb.',
      AppLanguage.en: 'Location services are turned off on the device.',
      AppLanguage.ru: 'Службы геолокации отключены на устройстве.',
    },
    'map.locationBlocked': {
      AppLanguage.az:
          'Məkan icazəsi bloklanıb. Tətbiq tənzimləmələrindən icazə verin.',
      AppLanguage.en:
          'Location permission is blocked. Allow it in the app settings.',
      AppLanguage.ru:
          'Доступ к геолокации заблокирован. Разрешите его в настройках приложения.',
    },
    'map.locationDenied': {
      AppLanguage.az: 'Məkan icazəsi verilmədi.',
      AppLanguage.en: 'Location permission was not granted.',
      AppLanguage.ru: 'Доступ к геолокации не предоставлен.',
    },
    'map.locationFailed': {
      AppLanguage.az: 'Mövcud məkanı almaq alınmadı. Yenidən cəhd edin.',
      AppLanguage.en: 'Could not get your location. Please try again.',
      AppLanguage.ru:
          'Не удалось определить местоположение. Попробуйте ещё раз.',
    },
    'map.needLocation': {
      AppLanguage.az:
          'Yol xəttini çəkmək üçün əvvəlcə "yerimi tap" ilə məkanınızı təyin edin.',
      AppLanguage.en:
          'Set your location with the "my location" button first to draw a route.',
      AppLanguage.ru:
          'Сначала определите местоположение кнопкой «моё местоположение», чтобы построить маршрут.',
    },
    'map.selectedPlace': {
      AppLanguage.az: 'Seçilmiş məkan',
      AppLanguage.en: 'Selected place',
      AppLanguage.ru: 'Выбранное место',
    },
    'map.routeCalculating': {
      AppLanguage.az: 'Yol xətti hesablanır…',
      AppLanguage.en: 'Calculating the route…',
      AppLanguage.ru: 'Маршрут рассчитывается…',
    },
    'map.chooseMode': {
      AppLanguage.az: 'Rejim seçin: piyada və ya maşınla.',
      AppLanguage.en: 'Choose a mode: walking or driving.',
      AppLanguage.ru: 'Выберите режим: пешком или на машине.',
    },
    'map.walking': {
      AppLanguage.az: 'Piyada',
      AppLanguage.en: 'Walking',
      AppLanguage.ru: 'Пешком',
    },
    'map.driving': {
      AppLanguage.az: 'Maşınla',
      AppLanguage.en: 'Driving',
      AppLanguage.ru: 'На машине',
    },
    'map.closeRoute': {
      AppLanguage.az: 'Yolu bağla',
      AppLanguage.en: 'Close the route',
      AppLanguage.ru: 'Закрыть маршрут',
    },
    'map.loadingStores': {
      AppLanguage.az: 'Mağazalar yüklənir…',
      AppLanguage.en: 'Loading stores…',
      AppLanguage.ru: 'Загрузка магазинов…',
    },
    'map.loadFailed': {
      AppLanguage.az: 'Mağazalar yüklənmədi: {error}',
      AppLanguage.en: 'Could not load stores: {error}',
      AppLanguage.ru: 'Не удалось загрузить магазины: {error}',
    },
    'map.onlineEmpty': {
      AppLanguage.az: 'Xəritə onlayn. Hələ mağaza yoxdur.',
      AppLanguage.en: 'The map is online. There are no stores yet.',
      AppLanguage.ru: 'Карта онлайн. Магазинов пока нет.',
    },
    'map.storeCount': {
      AppLanguage.az: '{count} mağaza xəritədə göstərilir.',
      AppLanguage.en: '{count} stores are shown on the map.',
      AppLanguage.ru: 'На карте показано магазинов: {count}.',
    },
    'map.longPressHint': {
      AppLanguage.az: 'Marşrut üçün xəritəyə uzun basın.',
      AppLanguage.en: 'Long-press the map to get a route.',
      AppLanguage.ru:
          'Нажмите и удерживайте карту, чтобы построить маршрут.',
    },
    'map.refresh': {
      AppLanguage.az: 'Yenilə',
      AppLanguage.en: 'Refresh',
      AppLanguage.ru: 'Обновить',
    },
    'map.addStore': {
      AppLanguage.az: 'Mağaza əlavə et (admin)',
      AppLanguage.en: 'Add a store (admin)',
      AppLanguage.ru: 'Добавить магазин (админ)',
    },
    'map.myLocation': {
      AppLanguage.az: 'Yerimi tap',
      AppLanguage.en: 'Find my location',
      AppLanguage.ru: 'Найти меня',
    },
    'map.storeAdded': {
      AppLanguage.az: 'Mağaza əlavə edildi.',
      AppLanguage.en: 'Store added.',
      AppLanguage.ru: 'Магазин добавлен.',
    },
    'map.routeFailed': {
      AppLanguage.az: 'Marşrut alınmadı. İnternet bağlantısını yoxlayın.',
      AppLanguage.en: 'Could not get a route. Check your connection.',
      AppLanguage.ru: 'Не удалось построить маршрут. Проверьте интернет.',
    },

    // Mağaza kartı
    'sheet.walkingRoute': {
      AppLanguage.az: 'Piyada yol',
      AppLanguage.en: 'Walking route',
      AppLanguage.ru: 'Пеший маршрут',
    },
    'sheet.driving': {
      AppLanguage.az: 'Maşınla',
      AppLanguage.en: 'Driving',
      AppLanguage.ru: 'На машине',
    },
    'sheet.popular': {
      AppLanguage.az: 'Məşhur və çox satan məhsullar',
      AppLanguage.en: 'Popular and best-selling products',
      AppLanguage.ru: 'Популярные и самые продаваемые товары',
    },
    'sheet.noProducts': {
      AppLanguage.az:
          'Bu mağaza üçün məhsul məlumatı hələ əlavə edilməyib.',
      AppLanguage.en:
          'No products have been added for this store yet.',
      AppLanguage.ru: 'Для этого магазина товары ещё не добавлены.',
    },
    'sheet.commission': {
      AppLanguage.az: 'Komissiya',
      AppLanguage.en: 'Commission',
      AppLanguage.ru: 'Комиссия',
    },
    'sheet.sales': {
      AppLanguage.az: '{count} satış',
      AppLanguage.en: '{count} sales',
      AppLanguage.ru: 'Продаж: {count}',
    },
    'sheet.newProduct': {
      AppLanguage.az: 'Yeni məhsul',
      AppLanguage.en: 'New product',
      AppLanguage.ru: 'Новый товар',
    },

    // Mağaza əlavə etmə
    'add.title': {
      AppLanguage.az: 'Mağaza əlavə et',
      AppLanguage.en: 'Add a store',
      AppLanguage.ru: 'Добавить магазин',
    },
    'add.save': {
      AppLanguage.az: 'Yadda saxla',
      AppLanguage.en: 'Save',
      AppLanguage.ru: 'Сохранить',
    },
    'add.note': {
      AppLanguage.az:
          'Bu mağaza yalnız admin sessiyasında yaddaşda saxlanılır; tətbiq bağlananda silinir və serverə göndərilmir.',
      AppLanguage.en:
          'This store is kept in memory only during the admin session; it is deleted when the app closes and is not sent to the server.',
      AppLanguage.ru:
          'Этот магазин хранится в памяти только в сессии администратора; при закрытии приложения он удаляется и не отправляется на сервер.',
    },
    'add.name': {
      AppLanguage.az: 'Mağaza adı',
      AppLanguage.en: 'Store name',
      AppLanguage.ru: 'Название магазина',
    },
    'add.nameRequired': {
      AppLanguage.az: 'Ad yazın',
      AppLanguage.en: 'Enter a name',
      AppLanguage.ru: 'Введите название',
    },
    'add.info': {
      AppLanguage.az: 'Mağaza məlumatı',
      AppLanguage.en: 'Store description',
      AppLanguage.ru: 'Описание магазина',
    },
    'add.address': {
      AppLanguage.az: 'Ünvan (küçə, bina)',
      AppLanguage.en: 'Address (street, building)',
      AppLanguage.ru: 'Адрес (улица, дом)',
    },
    'add.commission': {
      AppLanguage.az: 'Komissiya faizi',
      AppLanguage.en: 'Commission rate',
      AppLanguage.ru: 'Ставка комиссии',
    },
    'add.commissionInvalid': {
      AppLanguage.az: 'Rəqəm yazın (məsələn 12)',
      AppLanguage.en: 'Enter a number (for example 12)',
      AppLanguage.ru: 'Введите число (например 12)',
    },
    'add.commissionRange': {
      AppLanguage.az: '0–100 arası olmalıdır',
      AppLanguage.en: 'Must be between 0 and 100',
      AppLanguage.ru: 'Должно быть от 0 до 100',
    },
    'add.cover': {
      AppLanguage.az: 'Mağaza şəkli (ünvan)',
      AppLanguage.en: 'Store image (URL)',
      AppLanguage.ru: 'Фото магазина (ссылка)',
    },
    'add.coverHelper': {
      AppLanguage.az: 'https:// ilə başlayan şəkil ünvanı',
      AppLanguage.en: 'Image URL starting with https://',
      AppLanguage.ru: 'Ссылка на изображение, начинающаяся с https://',
    },
    'add.location': {
      AppLanguage.az: 'Məkan',
      AppLanguage.en: 'Location',
      AppLanguage.ru: 'Местоположение',
    },
    'add.locationHint': {
      AppLanguage.az:
          'Xəritəni sürüşdürün — mərkəzdəki nişan mağazanın yeri olacaq.',
      AppLanguage.en:
          'Move the map — the pin in the centre will be the store location.',
      AppLanguage.ru:
          'Перемещайте карту — метка в центре станет местоположением магазина.',
    },
    'add.picked': {
      AppLanguage.az: 'Seçilmiş məkan: {lat}, {lng}',
      AppLanguage.en: 'Selected location: {lat}, {lng}',
      AppLanguage.ru: 'Выбранное место: {lat}, {lng}',
    },
    'add.products': {
      AppLanguage.az: 'Məhsullar',
      AppLanguage.en: 'Products',
      AppLanguage.ru: 'Товары',
    },
    'add.addProduct': {
      AppLanguage.az: 'Məhsul',
      AppLanguage.en: 'Product',
      AppLanguage.ru: 'Товар',
    },
    'add.productN': {
      AppLanguage.az: 'Məhsul {n}',
      AppLanguage.en: 'Product {n}',
      AppLanguage.ru: 'Товар {n}',
    },
    'add.delete': {
      AppLanguage.az: 'Sil',
      AppLanguage.en: 'Delete',
      AppLanguage.ru: 'Удалить',
    },
    'add.productName': {
      AppLanguage.az: 'Məhsulun adı',
      AppLanguage.en: 'Product name',
      AppLanguage.ru: 'Название товара',
    },
    'add.price': {
      AppLanguage.az: 'Qiymət',
      AppLanguage.en: 'Price',
      AppLanguage.ru: 'Цена',
    },
    'add.priceInvalid': {
      AppLanguage.az: 'Qiymət rəqəmlə yazılmalıdır',
      AppLanguage.en: 'Price must be a number',
      AppLanguage.ru: 'Цена должна быть числом',
    },
    'add.productImage': {
      AppLanguage.az: 'Məhsul şəkli (ünvan)',
      AppLanguage.en: 'Product image (URL)',
      AppLanguage.ru: 'Фото товара (ссылка)',
    },
    'add.submit': {
      AppLanguage.az: 'Mağazanı əlavə et',
      AppLanguage.en: 'Add the store',
      AppLanguage.ru: 'Добавить магазин',
    },

    // Çeklər
    'receipts.header': {
      AppLanguage.az: 'Çeklər',
      AppLanguage.en: 'Receipts',
      AppLanguage.ru: 'Чеки',
    },
    'receipts.hint': {
      AppLanguage.az: 'Çekə toxunaraq məlumatları görün.',
      AppLanguage.en: 'Tap a receipt to see its details.',
      AppLanguage.ru: 'Нажмите на чек, чтобы увидеть подробности.',
    },
    'receipts.empty': {
      AppLanguage.az: 'Hələ əməliyyat yoxdur.',
      AppLanguage.en: 'No transactions yet.',
      AppLanguage.ru: 'Операций пока нет.',
    },
    'receipt.title': {
      AppLanguage.az: 'Çek məlumatları',
      AppLanguage.en: 'Receipt details',
      AppLanguage.ru: 'Данные чека',
    },
    'receipt.store': {
      AppLanguage.az: 'Mağaza',
      AppLanguage.en: 'Store',
      AppLanguage.ru: 'Магазин',
    },
    'receipt.date': {
      AppLanguage.az: 'Tarix',
      AppLanguage.en: 'Date',
      AppLanguage.ru: 'Дата',
    },
    'receipt.status': {
      AppLanguage.az: 'Status',
      AppLanguage.en: 'Status',
      AppLanguage.ru: 'Статус',
    },
    'receipt.tourist': {
      AppLanguage.az: 'Turist',
      AppLanguage.en: 'Tourist',
      AppLanguage.ru: 'Турист',
    },
    'receipt.card': {
      AppLanguage.az: 'Kartın son 8 rəqəmi',
      AppLanguage.en: 'Last 8 card digits',
      AppLanguage.ru: 'Последние 8 цифр карты',
    },
    'receipt.items': {
      AppLanguage.az: 'Məhsullar',
      AppLanguage.en: 'Products',
      AppLanguage.ru: 'Товары',
    },
    'receipt.qty': {
      AppLanguage.az: '{qty} ədəd',
      AppLanguage.en: 'qty {qty}',
      AppLanguage.ru: '{qty} шт.',
    },
    'receipt.subtotal': {
      AppLanguage.az: 'Məhsulların cəmi',
      AppLanguage.en: 'Items total',
      AppLanguage.ru: 'Итого за товары',
    },
    'receipt.earning': {
      AppLanguage.az: 'Bələdçi qazancı',
      AppLanguage.en: 'Guide earnings',
      AppLanguage.ru: 'Заработок гида',
    },
    'receipt.total': {
      AppLanguage.az: 'Ödəniş',
      AppLanguage.en: 'Payment',
      AppLanguage.ru: 'Оплата',
    },
    'receipt.number': {
      AppLanguage.az: 'Çek nömrəsi',
      AppLanguage.en: 'Receipt number',
      AppLanguage.ru: 'Номер чека',
    },
    'receipt.noItems': {
      AppLanguage.az: 'Məhsul siyahısı göstərilmir.',
      AppLanguage.en: 'No item list available.',
      AppLanguage.ru: 'Список товаров недоступен.',
    },

    // Statuslar
    'status.draft': {
      AppLanguage.az: 'Qaralama',
      AppLanguage.en: 'Draft',
      AppLanguage.ru: 'Черновик',
    },
    'status.pending': {
      AppLanguage.az: 'Gözləyir',
      AppLanguage.en: 'Pending',
      AppLanguage.ru: 'Ожидает',
    },
    'status.approved': {
      AppLanguage.az: 'Təsdiqlənib',
      AppLanguage.en: 'Approved',
      AppLanguage.ru: 'Одобрено',
    },
    'status.rejected': {
      AppLanguage.az: 'Rədd edilib',
      AppLanguage.en: 'Rejected',
      AppLanguage.ru: 'Отклонено',
    },
    'status.paid': {
      AppLanguage.az: 'Ödənilib',
      AppLanguage.en: 'Paid',
      AppLanguage.ru: 'Оплачено',
    },
    'status.reversed': {
      AppLanguage.az: 'Geri çevrilib',
      AppLanguage.en: 'Reversed',
      AppLanguage.ru: 'Возвращено',
    },
    'status.disputed': {
      AppLanguage.az: 'Mübahisəli',
      AppLanguage.en: 'Disputed',
      AppLanguage.ru: 'Спор',
    },

    // Balans / kart
    'balance.available': {
      AppLanguage.az: 'Mövcud balans',
      AppLanguage.en: 'Available balance',
      AppLanguage.ru: 'Доступный баланс',
    },
    'balance.pending': {
      AppLanguage.az: 'Gözləmədə olan',
      AppLanguage.en: 'Pending',
      AppLanguage.ru: 'В ожидании',
    },
    'balance.paid': {
      AppLanguage.az: 'Ödənilmiş',
      AppLanguage.en: 'Paid',
      AppLanguage.ru: 'Оплачено',
    },
    'balance.total': {
      AppLanguage.az: 'Ümumi qazanc',
      AppLanguage.en: 'Total earnings',
      AppLanguage.ru: 'Общий доход',
    },
    'balance.cancelled': {
      AppLanguage.az: 'Ləğv edilmiş',
      AppLanguage.en: 'Cancelled',
      AppLanguage.ru: 'Отменено',
    },
    'balance.pendingTitle': {
      AppLanguage.az: 'Gözlənilən məbləğlər',
      AppLanguage.en: 'Pending amounts',
      AppLanguage.ru: 'Ожидаемые суммы',
    },
    'balance.paidTitle': {
      AppLanguage.az: 'Ödənilmiş məbləğlər',
      AppLanguage.en: 'Paid amounts',
      AppLanguage.ru: 'Оплаченные суммы',
    },
    'balance.cancelledTitle': {
      AppLanguage.az: 'Ləğv edilmiş məbləğlər',
      AppLanguage.en: 'Cancelled amounts',
      AppLanguage.ru: 'Отменённые суммы',
    },
    'balance.totalTitle': {
      AppLanguage.az: 'Bütün əməliyyatlar',
      AppLanguage.en: 'All transactions',
      AppLanguage.ru: 'Все операции',
    },
    'balance.empty': {
      AppLanguage.az: 'Bu bölmədə əməliyyat yoxdur.',
      AppLanguage.en: 'There are no transactions in this section.',
      AppLanguage.ru: 'В этом разделе нет операций.',
    },
    'balance.cardNumber': {
      AppLanguage.az: 'KART NÖMRƏSİ',
      AppLanguage.en: 'CARD NUMBER',
      AppLanguage.ru: 'НОМЕР КАРТЫ',
    },
    'balance.cardHolder': {
      AppLanguage.az: 'KART SAHİBİ',
      AppLanguage.en: 'CARD HOLDER',
      AppLanguage.ru: 'ВЛАДЕЛЕЦ КАРТЫ',
    },
    'balance.validThru': {
      AppLanguage.az: 'ETİBARLILIQ',
      AppLanguage.en: 'VALID THRU',
      AppLanguage.ru: 'ДЕЙСТВУЕТ ДО',
    },
    'balance.seeDetails': {
      AppLanguage.az: 'Ətraflı',
      AppLanguage.en: 'Details',
      AppLanguage.ru: 'Подробнее',
    },

    // Profil
    'profile.admin': {
      AppLanguage.az: 'Administrator',
      AppLanguage.en: 'Administrator',
      AppLanguage.ru: 'Администратор',
    },
    'profile.guide': {
      AppLanguage.az: 'Bələdçi',
      AppLanguage.en: 'Guide',
      AppLanguage.ru: 'Гид',
    },
    'profile.adminNote': {
      AppLanguage.az: 'Server administrator hesabı',
      AppLanguage.en: 'Server administrator account',
      AppLanguage.ru: 'Аккаунт администратора сервера',
    },
    'profile.guideNote': {
      AppLanguage.az: 'Server hesabı ilə daxil olunub',
      AppLanguage.en: 'Signed in with a server account',
      AppLanguage.ru: 'Выполнен вход через серверный аккаунт',
    },
    'profile.idCountry': {
      AppLanguage.az: 'AZƏRBAYCAN RESPUBLİKASI',
      AppLanguage.en: 'REPUBLIC OF AZERBAIJAN',
      AppLanguage.ru: 'АЗЕРБАЙДЖАНСКАЯ РЕСПУБЛИКА',
    },
    'profile.idTitle': {
      AppLanguage.az: 'BƏLƏDÇİ VƏSİQƏSİ',
      AppLanguage.en: 'GUIDE IDENTITY CARD',
      AppLanguage.ru: 'УДОСТОВЕРЕНИЕ ГИДА',
    },
    'profile.fullName': {
      AppLanguage.az: 'Ad Soyad',
      AppLanguage.en: 'Full name',
      AppLanguage.ru: 'ФИО',
    },
    'profile.birthYear': {
      AppLanguage.az: 'Doğum ili',
      AppLanguage.en: 'Birth year',
      AppLanguage.ru: 'Год рождения',
    },
    'profile.fin': {
      AppLanguage.az: 'FİN kod',
      AppLanguage.en: 'FIN code',
      AppLanguage.ru: 'FIN-код',
    },
    'profile.phone': {
      AppLanguage.az: 'Mobil nömrə',
      AppLanguage.en: 'Mobile',
      AppLanguage.ru: 'Мобильный',
    },
    'profile.email': {
      AppLanguage.az: 'Elektron poçt',
      AppLanguage.en: 'Email',
      AppLanguage.ru: 'Эл. почта',
    },
    'profile.idNumber': {
      AppLanguage.az: 'Vəsiqə nömrəsi',
      AppLanguage.en: 'ID number',
      AppLanguage.ru: 'Номер удостоверения',
    },
    'profile.experience': {
      AppLanguage.az: 'Rəsmi bələdçilik təcrübəsi',
      AppLanguage.en: 'Official guiding experience',
      AppLanguage.ru: 'Официальный опыт гида',
    },
    'profile.experienceValue': {
      AppLanguage.az: '{since} ildən • {years} il',
      AppLanguage.en: 'Since {since} • {years} years',
      AppLanguage.ru: 'С {since} • {years} лет',
    },
    'profile.languages': {
      AppLanguage.az: 'Bildiyi dillər',
      AppLanguage.en: 'Languages',
      AppLanguage.ru: 'Языки',
    },
    'profile.validity': {
      AppLanguage.az: 'Bələdçi kimi yararlılıq müddəti',
      AppLanguage.en: 'Valid as a guide until',
      AppLanguage.ru: 'Срок действия как гида',
    },
    'profile.extend': {
      AppLanguage.az: '1 il uzat',
      AppLanguage.en: 'Extend 1 year',
      AppLanguage.ru: 'Продлить на 1 год',
    },
    'profile.extendOnlyJan1': {
      AppLanguage.az: 'Uzatma yalnız yanvarın 1-də mümkündür.',
      AppLanguage.en: 'Extension is possible only on January 1.',
      AppLanguage.ru: 'Продление возможно только 1 января.',
    },
    'profile.extended': {
      AppLanguage.az: 'Müddət 1 il artırıldı.',
      AppLanguage.en: 'Validity extended by 1 year.',
      AppLanguage.ru: 'Срок продлён на 1 год.',
    },
    'profile.extendHint': {
      AppLanguage.az:
          'Hər il yanvarın 1-də bələdçinin istəyi ilə 1 il əlavə olunur.',
      AppLanguage.en:
          'On January 1 each year, one year can be added at the guide’s request.',
      AppLanguage.ru:
          'Каждое 1 января по желанию гида можно добавить один год.',
    },
    'profile.settings': {
      AppLanguage.az: 'Ayarlar',
      AppLanguage.en: 'Settings',
      AppLanguage.ru: 'Настройки',
    },
    'profile.settingsHint': {
      AppLanguage.az: 'Dil, görünüş, bildirişlər, şərtlər və gizlilik',
      AppLanguage.en: 'Language, appearance, notifications, terms and privacy',
      AppLanguage.ru: 'Язык, оформление, уведомления, условия и конфиденциальность',
    },
    'profile.logout': {
      AppLanguage.az: 'Çıxış',
      AppLanguage.en: 'Sign out',
      AppLanguage.ru: 'Выйти',
    },
    'profile.version': {
      AppLanguage.az: 'Versiya {version}',
      AppLanguage.en: 'Version {version}',
      AppLanguage.ru: 'Версия {version}',
    },
    'profile.adminModeTitle': {
      AppLanguage.az: 'Admin test rejimi',
      AppLanguage.en: 'Admin test mode',
      AppLanguage.ru: 'Тестовый режим администратора',
    },
    'profile.adminModeBody': {
      AppLanguage.az:
          'Xəritədəki tərəfdaşlar, balans və çeklər nümunə məlumatlardır. Onlar serverə göndərilmir və real hesab kimi sayılmır.',
      AppLanguage.en:
          'The partners, balance and receipts on the map are sample data. They are not sent to the server and do not count as a real account.',
      AppLanguage.ru:
          'Партнёры на карте, баланс и чеки — примерные данные. Они не отправляются на сервер и не считаются реальным аккаунтом.',
    },

    // Ayarlar
    'settings.title': {
      AppLanguage.az: 'Ayarlar',
      AppLanguage.en: 'Settings',
      AppLanguage.ru: 'Настройки',
    },
    'settings.language': {
      AppLanguage.az: 'Dil',
      AppLanguage.en: 'Language',
      AppLanguage.ru: 'Язык',
    },
    'settings.appearance': {
      AppLanguage.az: 'Görünüş',
      AppLanguage.en: 'Appearance',
      AppLanguage.ru: 'Оформление',
    },
    'settings.dark': {
      AppLanguage.az: 'Qaranlıq rejim',
      AppLanguage.en: 'Dark mode',
      AppLanguage.ru: 'Тёмная тема',
    },
    'settings.darkHint': {
      AppLanguage.az: 'Ağ və qara rejim arasında keçid',
      AppLanguage.en: 'Switch between light and dark mode',
      AppLanguage.ru: 'Переключение между светлой и тёмной темой',
    },
    'settings.themeLight': {
      AppLanguage.az: 'Açıq',
      AppLanguage.en: 'Light',
      AppLanguage.ru: 'Светлая',
    },
    'settings.themeDark': {
      AppLanguage.az: 'Qaranlıq',
      AppLanguage.en: 'Dark',
      AppLanguage.ru: 'Тёмная',
    },
    'settings.themeSystem': {
      AppLanguage.az: 'Sistem',
      AppLanguage.en: 'System',
      AppLanguage.ru: 'Системная',
    },
    'settings.appearanceHint': {
      AppLanguage.az: 'Tətbiqin bütün ekranları üçün görünüş rejimi',
      AppLanguage.en: 'Appearance mode for every app screen',
      AppLanguage.ru: 'Режим оформления для всех экранов приложения',
    },
    'settings.notifications': {
      AppLanguage.az: 'Bildirişlər',
      AppLanguage.en: 'Notifications',
      AppLanguage.ru: 'Уведомления',
    },
    'settings.notificationsOn': {
      AppLanguage.az: 'Bildirişlər yandırılıb',
      AppLanguage.en: 'Notifications are on',
      AppLanguage.ru: 'Уведомления включены',
    },
    'settings.notificationsOff': {
      AppLanguage.az: 'Bildirişlər söndürülüb',
      AppLanguage.en: 'Notifications are off',
      AppLanguage.ru: 'Уведомления выключены',
    },
    'settings.terms': {
      AppLanguage.az: 'Proqram şərtləri',
      AppLanguage.en: 'Terms of use',
      AppLanguage.ru: 'Условия использования',
    },
    'settings.privacy': {
      AppLanguage.az: 'Gizlilik siyasəti',
      AppLanguage.en: 'Privacy policy',
      AppLanguage.ru: 'Политика конфиденциальности',
    },
    'settings.privacyHint': {
      AppLanguage.az: 'Məlumatların toplanması və qorunması qaydaları',
      AppLanguage.en: 'How we collect and protect your data',
      AppLanguage.ru: 'Как мы собираем и защищаем ваши данные',
    },
    'settings.about': {
      AppLanguage.az: 'Tətbiq haqqında',
      AppLanguage.en: 'About the app',
      AppLanguage.ru: 'О приложении',
    },
    'terms.title': {
      AppLanguage.az: 'Proqram şərtləri',
      AppLanguage.en: 'Terms of use',
      AppLanguage.ru: 'Условия использования',
    },
    'terms.body': {
      AppLanguage.az:
          'MACAVELA — bələdçilər, mağaza sahibləri və adminlər üçün tətbiqdir. Tətbiqdən istifadə etməklə aşağıdakı şərtləri qəbul edirsiniz.\n\n1. Hesablar. Qeydiyyat zamanı ad, soyad, telefon və e-poçt göstərilir. Bələdçi və mağaza sahibi hesabları yalnız administrator təsdiqindən sonra aktivləşir. Giriş məlumatlarının təhlükəsizliyi və məlumatların düzgünlüyü istifadəçinin öhdəliyidir.\n\n2. Bələdçi hesabı. Bələdçi xəritədə tərəfdaş mağazaları görür, QR kod və ya kamera ilə çek sorğusu göndərir, komissiya balansını izləyir və nağdlaşdırma sorğusu yarada bilər. Tətbiqdə göstərilən balans və çek məlumatları məlumat xarakteri daşıyır; rəsmi hesablaşma serverdə aparılır.\n\n3. Mağaza sahibi hesabı. Mağaza sahibi öz mağazasını və məhsullarını idarə edir, bələdçilərin çek sorğularını təsdiqləyir və ya rədd edir, ödənişi qeyd edir. Hər hesaba standart olaraq 1 mağaza verilir; əlavə mağaza yalnız administrator icazəsi ilə yaradılır.\n\n4. Komissiya və ödənişlər. Komissiya qaydaları administrator tərəfindən müəyyən edilir və yalnız təsdiqlənmiş əməliyyatlara tətbiq olunur. Turistin ödəniş kartı barədə yalnız son 8 rəqəm göstərilir; tam kart məlumatları saxlanılmır.\n\n5. Hesabın məhdudlaşdırılması. Qaydalar pozulduqda administrator hesabı məhdudlaşdıra, dondurun və ya silə bilər. İstifadəçi öz hesabını istənilən vaxt Ayarlar → Hesabımı sil vasitəsi ilə silə bilər.\n\n6. Məxfilik. Məlumatların toplanması, istifadəsi və qorunması Gizlilik siyasəti ilə tənzimlənir.\n\n7. Dəyişikliklər. Tətbiq yenilənə və funksiyalar dəyişə bilər. Şərtlərin yeni versiyası tətbiqdə yayımlanır; sonrakı istifadə yeni şərtlərin qəbulu sayılır.\n\n8. Tətbiq 18 yaşdan kiçik şəxslər üçün nəzərdə tutulmayıb. Sual və müraciətlər üçün: admin@macavela.az.',
      AppLanguage.en:
          'MACAVELA is an app for guides, store owners and administrators. By using the app you accept the following terms.\n\n1. Accounts. Registration requires a first name, surname, phone and email. Guide and store owner accounts become active only after administrator approval. Keeping login details safe and providing correct information is the user’s responsibility.\n\n2. Guide account. A guide can see partner stores on the map, send receipt requests by QR code or camera, track the commission balance and create cash out requests. Balance and receipt data in the app are informational; official settlements are handled on the server.\n\n3. Store owner account. A store owner manages their store and products, approves or rejects guide receipt requests and marks payments. Each account gets 1 store by default; an additional store can be created only with administrator permission.\n\n4. Commission and payments. Commission rules are set by the administrator and apply only to approved transactions. Only the last 8 digits of the tourist’s payment card are shown; full card details are not stored.\n\n5. Account restrictions. If the rules are violated, the administrator may restrict, freeze or delete the account. A user can delete their account at any time in Settings → Delete my account.\n\n6. Privacy. Collection, use and protection of data are governed by the Privacy policy.\n\n7. Changes. The app may be updated and features may change. A new version of the terms is published in the app; continued use means acceptance of the new terms.\n\n8. The app is not intended for users under 18. For questions and requests: admin@macavela.az.',
      AppLanguage.ru:
          'MACAVELA — приложение для гидов, владельцев магазинов и администраторов. Используя приложение, вы принимаете следующие условия.\n\n1. Аккаунты. При регистрации указываются имя, фамилия, телефон и эл. почта. Аккаунты гида и владельца магазина активируются только после одобрения администратором. Безопасность данных для входа и корректность информации — обязанность пользователя.\n\n2. Аккаунт гида. Гид видит партнёрские магазины на карте, отправляет запросы чеков по QR-коду или через камеру, отслеживает баланс комиссии и может запросить вывод средств. Баланс и данные чеков в приложении носят информационный характер; официальные расчёты выполняются на сервере.\n\n3. Аккаунт владельца магазина. Владелец управляет своим магазином и товарами, подтверждает или отклоняет запросы чеков от гидов и отмечает оплату. По умолчанию каждому аккаунту доступен 1 магазин; дополнительный магазин создаётся только с разрешения администратора.\n\n4. Комиссия и платежи. Правила комиссии устанавливает администратор; они применяются только к подтверждённым операциям. Показываются только последние 8 цифр платёжной карты туриста; полные данные карты не хранятся.\n\n5. Ограничения аккаунта. При нарушении правил администратор может ограничить, заморозить или удалить аккаунт. Пользователь может удалить аккаунт в любое время в Настройки → Удалить мой аккаунт.\n\n6. Конфиденциальность. Сбор, использование и защита данных регулируются Политикой конфиденциальности.\n\n7. Изменения. Приложение может обновляться, функции могут меняться. Новая версия условий публикуется в приложении; дальнейшее использование означает принятие новых условий.\n\n8. Приложение не предназначено для лиц младше 18 лет. Вопросы и обращения: admin@macavela.az.',
    },
    'terms.privacyHeading': {
      AppLanguage.az: 'Gizlilik siyasəti',
      AppLanguage.en: 'Privacy policy',
      AppLanguage.ru: 'Политика конфиденциальности',
    },
    'terms.legalHeading': {
      AppLanguage.az: 'Hüquqi sənədlər',
      AppLanguage.en: 'Legal documents',
      AppLanguage.ru: 'Правовые документы',
    },
    'terms.deleteAccountLink': {
      AppLanguage.az: 'Hesabın silinməsi',
      AppLanguage.en: 'Account deletion',
      AppLanguage.ru: 'Удаление аккаунта',
    },
    'terms.linkFailed': {
      AppLanguage.az: 'Linki açmaq alınmadı.',
      AppLanguage.en: 'Could not open the link.',
      AppLanguage.ru: 'Не удалось открыть ссылку.',
    },
    'terms.privacyBody': {
      AppLanguage.az:
          'MACAVELA bələdçilərə tərəfdaş mağazalardan qazandıqları komissiyanı izləməyə, mağaza sahiblərinə isə çekləri təsdiqləməyə imkan verir. Məlumatların idarə edicisi MACAVELA komandasıdır. Əlaqə: admin@macavela.az.\n\n1. Topladığımız məlumatlar: hesab məlumatları (ad, e-poçt, telefon, rol, qorunan parol), profil məlumatları (şəkil, bələdçi kodu, müddət), əməliyyat məlumatları (çeklər, məbləğlər, mağaza adı, turistin adı və kartın yalnız son 8 rəqəmi), yalnız xəritə üçün cihazın yeri (tarixçə saxlanılmır), QR və şəkil üçün kamera, push bildirişi üçün cihaz tokeni. Tam kart məlumatları saxlanılmır.\n\n2. İstifadə: məlumatlar yalnız hesabı idarə etmək, komissiyanı hesablamaq və göstərmək, çekləri təsdiqləmək, bildiriş göndərmək və təhlükəsizliyi təmin etmək üçün istifadə olunur. Məlumatlar satılmır və reklam üçün üçüncü tərəflərə verilmir.\n\n3. Xidmət təminatçıları: Supabase (hesab, baza, fayl saxlama) və Google Firebase Cloud Messaging (push bildirişləri).\n\n4. Saxlama və təhlükəsizlik: hesab məlumatları hesab silinənə qədər saxlanılır. Bağlantılar HTTPS ilə şifrələnir, sessiya cihazın təhlükəsiz yaddaşında saxlanılır.\n\n5. Hüquqlarınız: hesabı istənilən vaxt Ayarlar → Hesabımı sil vasitəsi ilə silə bilərsiniz və ya admin@macavela.az ünvanına yaza bilərsiniz.\n\n6. Tətbiq 18 yaşdan kiçik şəxslər üçün nəzərdə tutulmayıb. Siyasət yenilənə bilər; yeni versiya tarixlə birlikdə yayımlanır.',
      AppLanguage.en:
          'MACAVELA helps guides track commissions from partner stores and helps store owners approve receipts. Data controller: MACAVELA team. Contact: admin@macavela.az.\n\n1. Data we collect: account data (name, email, phone, role, protected password), profile data (avatar, guide code, validity), transaction data (receipts, amounts, store name, tourist name and only the last 8 card digits), device location only to show the map (no location history), camera only for QR and photos, device token for push notifications. Full card data is never stored.\n\n2. Use: to operate the account, calculate and show commissions, approve receipts, send notifications and keep the service secure. We do not sell data or share it for advertising.\n\n3. Processors: Supabase (accounts, database, file storage) and Google Firebase Cloud Messaging (push notifications).\n\n4. Retention and security: account data is kept until the account is deleted. Data is sent over HTTPS and sessions are stored in secure device storage.\n\n5. Your rights: you can delete your account at any time in Settings → Delete my account or email admin@macavela.az.\n\n6. The app is not intended for users under 18. The policy may be updated; a new version is published with its date.',
      AppLanguage.ru:
          'MACAVELA помогает гидам отслеживать комиссию от партнёрских магазинов, а владельцам магазинов — подтверждать чеки. Контролёр данных: команда MACAVELA. Контакт: admin@macavela.az.\n\n1. Какие данные мы собираем: данные аккаунта (имя, эл. почта, телефон, роль, защищённый пароль), данные профиля (фото, код гида, срок действия), данные операций (чеки, суммы, название магазина, имя туриста и только последние 8 цифр карты), местоположение устройства только для карты (история не хранится), камера только для QR и фото, токен устройства для push-уведомлений. Полные данные карты не хранятся.\n\n2. Использование: данные нужны только для работы аккаунта, расчёта и показа комиссии, подтверждения чеков, отправки уведомлений и безопасности. Данные не продаются и не передаются для рекламы.\n\n3. Поставщики услуг: Supabase (аккаунты, база, файлы) и Google Firebase Cloud Messaging (push-уведомления).\n\n4. Хранение и безопасность: данные аккаунта хранятся до его удаления. Соединения защищены HTTPS, сессия хранится в защищённой памяти устройства.\n\n5. Ваши права: аккаунт можно удалить в любое время в Настройки → Удалить мой аккаунт или написать на admin@macavela.az.\n\n6. Приложение не предназначено для лиц младше 18 лет. Политика может обновляться; новая версия публикуется с датой.',
    },

    // Nağdlaşdırma
    'cashout.title': {
      AppLanguage.az: 'Nağdlaşdırma',
      AppLanguage.en: 'Cash out',
      AppLanguage.ru: 'Вывод средств',
    },
    'cashout.button': {
      AppLanguage.az: 'Nağdlaşdırma',
      AppLanguage.en: 'Cash out',
      AppLanguage.ru: 'Вывести средства',
    },
    'cashout.cardInfo': {
      AppLanguage.az: 'Kart məlumatları',
      AppLanguage.en: 'Card details',
      AppLanguage.ru: 'Данные карты',
    },
    'cashout.amount': {
      AppLanguage.az: 'Məbləğ (AZN)',
      AppLanguage.en: 'Amount (AZN)',
      AppLanguage.ru: 'Сумма (AZN)',
    },
    'cashout.cardNumber': {
      AppLanguage.az: 'Kart nömrəsi (16 rəqəm)',
      AppLanguage.en: 'Card number (16 digits)',
      AppLanguage.ru: 'Номер карты (16 цифр)',
    },
    'cashout.expiry': {
      AppLanguage.az: 'Bitmə müddəti (AA/İİ)',
      AppLanguage.en: 'Expiry date (MM/YY)',
      AppLanguage.ru: 'Срок действия (ММ/ГГ)',
    },
    'cashout.sendCode': {
      AppLanguage.az: 'Kodu göndər',
      AppLanguage.en: 'Send the code',
      AppLanguage.ru: 'Отправить код',
    },
    'cashout.note': {
      AppLanguage.az:
          'Kodu göndərdikdən sonra kart sahibinin nömrəsinə 4 rəqəmli bildiriş gələcək. Nağdlaşdırma yalnız kod təsdiqləndikdən sonra tamamlanır.',
      AppLanguage.en:
          'After sending, a 4-digit notification goes to the card holder’s phone. The cash out is completed only after the code is confirmed.',
      AppLanguage.ru:
          'После отправки на телефон владельца карты придёт 4-значное уведомление. Вывод завершается только после подтверждения кода.',
    },
    'cashout.invalidCard': {
      AppLanguage.az: 'Kart nömrəsi 16 rəqəm olmalıdır.',
      AppLanguage.en: 'The card number must be 16 digits.',
      AppLanguage.ru: 'Номер карты должен состоять из 16 цифр.',
    },
    'cashout.invalidExpiry': {
      AppLanguage.az:
          'Bitmə müddəti AA/İİ formatında olmalı və keçmişdə qalmamalıdır.',
      AppLanguage.en:
          'The expiry must be in MM/YY format and not in the past.',
      AppLanguage.ru:
          'Срок действия должен быть в формате ММ/ГГ и не в прошлом.',
    },
    'cashout.invalidAmount': {
      AppLanguage.az:
          'Məbləğ müsbət olmalı və mövcud balansdan çox olmamalıdır.',
      AppLanguage.en:
          'The amount must be positive and not more than the available balance.',
      AppLanguage.ru:
          'Сумма должна быть положительной и не превышать доступный баланс.',
    },
    'cashout.sent': {
      AppLanguage.az: 'Kart sahibinə 4 rəqəmli bildiriş göndərildi.',
      AppLanguage.en: 'A 4-digit notification was sent to the card holder.',
      AppLanguage.ru:
          'Владельцу карты отправлено 4-значное уведомление.',
    },
    'cashout.notification': {
      AppLanguage.az:
          'Bildiriş (test rejimi: SMS şlüzü qoşulmayıb, kod burada göstərilir):',
      AppLanguage.en:
          'Notification (test mode: no SMS gateway is connected, the code is shown here):',
      AppLanguage.ru:
          'Уведомление (тестовый режим: SMS-шлюз не подключён, код показан здесь):',
    },
    'cashout.codeIs': {
      AppLanguage.az: 'Təsdiq kodu: {code}',
      AppLanguage.en: 'Confirmation code: {code}',
      AppLanguage.ru: 'Код подтверждения: {code}',
    },
    'cashout.code': {
      AppLanguage.az: 'Təsdiq kodu (4 rəqəm)',
      AppLanguage.en: 'Confirmation code (4 digits)',
      AppLanguage.ru: 'Код подтверждения (4 цифры)',
    },
    'cashout.confirm': {
      AppLanguage.az: 'Təsdiqlə və nağdlaşdır',
      AppLanguage.en: 'Confirm and cash out',
      AppLanguage.ru: 'Подтвердить и вывести',
    },
    'cashout.resend': {
      AppLanguage.az: 'Kodu yenidən göndər',
      AppLanguage.en: 'Resend the code',
      AppLanguage.ru: 'Отправить код снова',
    },
    'cashout.resent': {
      AppLanguage.az: 'Yeni kod göndərildi.',
      AppLanguage.en: 'A new code was sent.',
      AppLanguage.ru: 'Новый код отправлен.',
    },
    'cashout.wrongCode': {
      AppLanguage.az: 'Kod yanlışdır. Yenidən yoxlayın.',
      AppLanguage.en: 'The code is incorrect. Please check it again.',
      AppLanguage.ru: 'Неверный код. Проверьте ещё раз.',
    },
    'cashout.done': {
      AppLanguage.az: 'Nağdlaşdırma tamamlandı',
      AppLanguage.en: 'Cash out completed',
      AppLanguage.ru: 'Вывод средств выполнен',
    },
    'cashout.doneBody': {
      AppLanguage.az: '{amount} məbləğində vəsait {card} kartına göndərildi.',
      AppLanguage.en: '{amount} was sent to the card {card}.',
      AppLanguage.ru: 'Сумма {amount} отправлена на карту {card}.',
    },
    'cashout.close': {
      AppLanguage.az: 'Bağla',
      AppLanguage.en: 'Close',
      AppLanguage.ru: 'Закрыть',
    },
    'cashout.newRequest': {
      AppLanguage.az: 'Yeni nağdlaşdırma',
      AppLanguage.en: 'New cash out',
      AppLanguage.ru: 'Новый вывод',
    },
    'cashout.history': {
      AppLanguage.az: 'Nağdlaşdırma tarixçəsi',
      AppLanguage.en: 'Cash out history',
      AppLanguage.ru: 'История выводов',
    },
    'cashout.historyEmpty': {
      AppLanguage.az: 'Hələ nağdlaşdırma aparılmayıb.',
      AppLanguage.en: 'No cash out has been made yet.',
      AppLanguage.ru: 'Выводов пока не было.',
    },
    'cashout.withdrawn': {
      AppLanguage.az: 'Nağdlaşdırılıb',
      AppLanguage.en: 'Cashed out',
      AppLanguage.ru: 'Выведено',
    },

    // Çek axtarışı və PDF
    'receipts.searchHint': {
      AppLanguage.az: 'Çeklərdə axtar: mağaza, turist, məhsul',
      AppLanguage.en: 'Search receipts: store, tourist, product',
      AppLanguage.ru: 'Поиск чеков: магазин, турист, товар',
    },
    'receipts.searchClear': {
      AppLanguage.az: 'Axtarışı təmizlə',
      AppLanguage.en: 'Clear the search',
      AppLanguage.ru: 'Очистить поиск',
    },
    'receipts.noMatch': {
      AppLanguage.az: 'Axtarışa uyğun çek tapılmadı.',
      AppLanguage.en: 'No receipts match your search.',
      AppLanguage.ru: 'По запросу чеки не найдены.',
    },
    'receipts.pdf': {
      AppLanguage.az: 'PDF kimi yüklə',
      AppLanguage.en: 'Download as PDF',
      AppLanguage.ru: 'Скачать как PDF',
    },
    'receipts.pdfAll': {
      AppLanguage.az: 'Çekləri PDF kimi yüklə',
      AppLanguage.en: 'Download receipts as PDF',
      AppLanguage.ru: 'Скачать чеки в PDF',
    },
    'receipts.pdfEmpty': {
      AppLanguage.az: 'Yükləmək üçün çek yoxdur.',
      AppLanguage.en: 'There are no receipts to download.',
      AppLanguage.ru: 'Нет чеков для скачивания.',
    },
    'receipts.pdfFailed': {
      AppLanguage.az: 'PDF hazırlanmadı: {error}',
      AppLanguage.en: 'Could not create the PDF: {error}',
      AppLanguage.ru: 'Не удалось создать PDF: {error}',
    },
    'pdf.subtitle': {
      AppLanguage.az: 'Bələdçi çekləri',
      AppLanguage.en: 'Guide receipts',
      AppLanguage.ru: 'Чеки гида',
    },

    // Xəritədə məkan axtarışı
    'map.searchHint': {
      AppLanguage.az: 'Məkan və ya mağaza axtar',
      AppLanguage.en: 'Search a place or a store',
      AppLanguage.ru: 'Поиск места или магазина',
    },
    'map.searchClear': {
      AppLanguage.az: 'Axtarışı təmizlə',
      AppLanguage.en: 'Clear the search',
      AppLanguage.ru: 'Очистить поиск',
    },
    'map.searchEmpty': {
      AppLanguage.az: 'Uyğun məkan tapılmadı.',
      AppLanguage.en: 'No matching place was found.',
      AppLanguage.ru: 'Подходящих мест не найдено.',
    },
    'map.storesSection': {
      AppLanguage.az: 'Tərəfdaş mağazalar',
      AppLanguage.en: 'Partner stores',
      AppLanguage.ru: 'Партнёрские магазины',
    },
    'map.placesSection': {
      AppLanguage.az: 'Xəritədəki məkanlar',
      AppLanguage.en: 'Places on the map',
      AppLanguage.ru: 'Места на карте',
    },
    'map.placeSearching': {
      AppLanguage.az: 'Məkanlar axtarılır…',
      AppLanguage.en: 'Searching places…',
      AppLanguage.ru: 'Поиск мест…',
    },
    'map.placeSearchFailed': {
      AppLanguage.az: 'Onlayn məkan axtarışı əlçatmazdır.',
      AppLanguage.en: 'Online place search is unavailable.',
      AppLanguage.ru: 'Онлайн-поиск мест недоступен.',
    },
    'map.placeRoute': {
      AppLanguage.az: 'Yol göstər',
      AppLanguage.en: 'Show the route',
      AppLanguage.ru: 'Показать маршрут',
    },
    'map.placeClose': {
      AppLanguage.az: 'Məkanı bağla',
      AppLanguage.en: 'Close the place',
      AppLanguage.ru: 'Закрыть место',
    },

    // Skaner (QR / NFC)
    'scanner.title': {
      AppLanguage.az: 'QR və NFC skaner',
      AppLanguage.en: 'QR and NFC scanner',
      AppLanguage.ru: 'QR и NFC сканер',
    },
    'scanner.subtitle': {
      AppLanguage.az: 'Mağazanın terminalı ilə əlaqə üçün',
      AppLanguage.en: 'To connect with the store terminal',
      AppLanguage.ru: 'Для связи с терминалом магазина',
    },
    'scanner.tabNfc': {
      AppLanguage.az: 'NFC',
      AppLanguage.en: 'NFC',
      AppLanguage.ru: 'NFC',
    },
    'scanner.tabCamera': {
      AppLanguage.az: 'Kamera',
      AppLanguage.en: 'Camera',
      AppLanguage.ru: 'Камера',
    },
    'scanner.cardNumber': {
      AppLanguage.az: 'Kart nömrəsi',
      AppLanguage.en: 'Card number',
      AppLanguage.ru: 'Номер карты',
    },
    'scanner.cardHolder': {
      AppLanguage.az: 'Kart sahibi',
      AppLanguage.en: 'Card holder',
      AppLanguage.ru: 'Владелец карты',
    },
    'scanner.validThru': {
      AppLanguage.az: 'Qüvvədədir',
      AppLanguage.en: 'Valid thru',
      AppLanguage.ru: 'Действует до',
    },
    'scanner.noPayment': {
      AppLanguage.az:
          'Bu tətbiqdə ödəniş edilmir — kart yalnız mağazanın terminalında oxunur.',
      AppLanguage.en:
          'No payment happens in this app — the card is only read at the store terminal.',
      AppLanguage.ru:
          'В приложении нет оплаты — карта только считывается на терминале магазина.',
    },
    'scanner.nfcChecking': {
      AppLanguage.az: 'NFC yoxlanılır…',
      AppLanguage.en: 'Checking NFC…',
      AppLanguage.ru: 'Проверка NFC…',
    },
    'scanner.nfcReady': {
      AppLanguage.az: 'NFC hazırdır',
      AppLanguage.en: 'NFC is ready',
      AppLanguage.ru: 'NFC готов',
    },
    'scanner.nfcDisabled': {
      AppLanguage.az:
          'Cihazda NFC söndürülüb. Telefonun tənzimləmələrindən yandırın.',
      AppLanguage.en:
          'NFC is turned off on the device. Turn it on in the phone settings.',
      AppLanguage.ru:
          'NFC отключён на устройстве. Включите его в настройках телефона.',
    },
    'scanner.nfcUnsupported': {
      AppLanguage.az: 'Bu cihaz NFC dəstəkləmir.',
      AppLanguage.en: 'This device does not support NFC.',
      AppLanguage.ru: 'Это устройство не поддерживает NFC.',
    },
    'scanner.nfcFailed': {
      AppLanguage.az: 'Kart oxunmadı: {error}',
      AppLanguage.en: 'Could not read the card: {error}',
      AppLanguage.ru: 'Не удалось прочитать карту: {error}',
    },
    'scanner.readCard': {
      AppLanguage.az: 'Kartı oxut',
      AppLanguage.en: 'Read the card',
      AppLanguage.ru: 'Считать карту',
    },
    'scanner.reading': {
      AppLanguage.az: 'Oxunur… dayandırmaq üçün toxunun',
      AppLanguage.en: 'Reading… tap to stop',
      AppLanguage.ru: 'Считывание… нажмите, чтобы остановить',
    },
    'scanner.noStore': {
      AppLanguage.az: 'Terminal üçün mağaza məlumatı tapılmadı.',
      AppLanguage.en: 'No store data was found for the terminal.',
      AppLanguage.ru: 'Данные магазина для терминала не найдены.',
    },
    'scanner.cameraHint': {
      AppLanguage.az: 'QR kodu çərçivənin içinə yerləşdirin',
      AppLanguage.en: 'Place the QR code inside the frame',
      AppLanguage.ru: 'Поместите QR-код внутрь рамки',
    },
    'scanner.cameraDenied': {
      AppLanguage.az:
          'Kameraya icazə verilmədi və ya kamera açılmadı. Tətbiq tənzimləmələrindən icazə verin.',
      AppLanguage.en:
          'Camera permission was denied or the camera did not open. Allow it in the app settings.',
      AppLanguage.ru:
          'Доступ к камере запрещён или камера не открылась. Разрешите доступ в настройках приложения.',
    },
    'scanner.qrDetected': {
      AppLanguage.az: 'QR kod oxundu',
      AppLanguage.en: 'QR code scanned',
      AppLanguage.ru: 'QR-код считан',
    },
    'scanner.scanAgain': {
      AppLanguage.az: 'Yenidən skan et',
      AppLanguage.en: 'Scan again',
      AppLanguage.ru: 'Сканировать снова',
    },
    'scanner.torchOn': {
      AppLanguage.az: 'İşığı yandır',
      AppLanguage.en: 'Turn the light on',
      AppLanguage.ru: 'Включить подсветку',
    },
    'scanner.torchOff': {
      AppLanguage.az: 'İşığı söndür',
      AppLanguage.en: 'Turn the light off',
      AppLanguage.ru: 'Выключить подсветку',
    },
    'scanner.purchaseTitle': {
      AppLanguage.az: 'Alış məlumatı',
      AppLanguage.en: 'Purchase details',
      AppLanguage.ru: 'Данные покупки',
    },
    'scanner.demoBadge': {
      AppLanguage.az: 'NÜMUNƏ',
      AppLanguage.en: 'SAMPLE',
      AppLanguage.ru: 'ПРИМЕР',
    },
    'scanner.demoNote': {
      AppLanguage.az:
          'Nümunə məlumat: real POS terminalı hələ qoşulmayıb. Terminal qoşulandan sonra kart oxunanda yalnız həmin alışın məlumatı avtomatik gələcək.',
      AppLanguage.en:
          'Sample data: a real POS terminal is not connected yet. Once it is, reading the card will bring the details of that purchase only.',
      AppLanguage.ru:
          'Примерные данные: реальный POS-терминал пока не подключён. После подключения при считывании карты придут данные только этой покупки.',
    },
    'scanner.store': {
      AppLanguage.az: 'Mağaza',
      AppLanguage.en: 'Store',
      AppLanguage.ru: 'Магазин',
    },
    'scanner.amount': {
      AppLanguage.az: 'Alış məbləği',
      AppLanguage.en: 'Purchase amount',
      AppLanguage.ru: 'Сумма покупки',
    },
    'scanner.commission': {
      AppLanguage.az: 'Komissiya',
      AppLanguage.en: 'Commission',
      AppLanguage.ru: 'Комиссия',
    },
    'scanner.bonus': {
      AppLanguage.az: 'Bonus balı',
      AppLanguage.en: 'Bonus points',
      AppLanguage.ru: 'Бонусные баллы',
    },
    'scanner.card': {
      AppLanguage.az: 'Kart',
      AppLanguage.en: 'Card',
      AppLanguage.ru: 'Карта',
    },
    'scanner.time': {
      AppLanguage.az: 'Vaxt',
      AppLanguage.en: 'Time',
      AppLanguage.ru: 'Время',
    },
    'scanner.close': {
      AppLanguage.az: 'Bağla',
      AppLanguage.en: 'Close',
      AppLanguage.ru: 'Закрыть',
    },

    // Skan tarixçəsi və kodun mənası
    'scanner.history': {
      AppLanguage.az: 'Skan tarixçəsi',
      AppLanguage.en: 'Scan history',
      AppLanguage.ru: 'История сканирований',
    },
    'scanner.historyEmpty': {
      AppLanguage.az: 'Hələ heç bir kod oxunmayıb.',
      AppLanguage.en: 'No codes have been scanned yet.',
      AppLanguage.ru: 'Коды ещё не сканировались.',
    },
    'scanner.clearHistory': {
      AppLanguage.az: 'Tarixçəni təmizlə',
      AppLanguage.en: 'Clear the history',
      AppLanguage.ru: 'Очистить историю',
    },
    'scanner.clearHistoryAsk': {
      AppLanguage.az: 'Bütün skan tarixçəsi silinsin?',
      AppLanguage.en: 'Delete the whole scan history?',
      AppLanguage.ru: 'Удалить всю историю сканирований?',
    },
    'scanner.historyCleared': {
      AppLanguage.az: 'Skan tarixçəsi təmizləndi.',
      AppLanguage.en: 'Scan history cleared.',
      AppLanguage.ru: 'История сканирований очищена.',
    },
    'scanner.clear': {
      AppLanguage.az: 'Təmizlə',
      AppLanguage.en: 'Clear',
      AppLanguage.ru: 'Очистить',
    },
    'scanner.cancel': {
      AppLanguage.az: 'Ləğv et',
      AppLanguage.en: 'Cancel',
      AppLanguage.ru: 'Отмена',
    },
    'scanner.openLink': {
      AppLanguage.az: 'Linki aç',
      AppLanguage.en: 'Open the link',
      AppLanguage.ru: 'Открыть ссылку',
    },
    'scanner.openLinkFailed': {
      AppLanguage.az: 'Linki açmaq alınmadı.',
      AppLanguage.en: 'Could not open the link.',
      AppLanguage.ru: 'Не удалось открыть ссылку.',
    },
    'scanner.openReceipt': {
      AppLanguage.az: 'Çeki aç',
      AppLanguage.en: 'Open the receipt',
      AppLanguage.ru: 'Открыть чек',
    },
    'scanner.copy': {
      AppLanguage.az: 'Kopyala',
      AppLanguage.en: 'Copy',
      AppLanguage.ru: 'Копировать',
    },
    'scanner.copied': {
      AppLanguage.az: 'Kopyalandı.',
      AppLanguage.en: 'Copied.',
      AppLanguage.ru: 'Скопировано.',
    },
    'scanner.qrTypeLink': {
      AppLanguage.az: 'Keçid (link)',
      AppLanguage.en: 'Link',
      AppLanguage.ru: 'Ссылка',
    },
    'scanner.qrTypeStore': {
      AppLanguage.az: 'Mağaza kodu',
      AppLanguage.en: 'Store code',
      AppLanguage.ru: 'Код магазина',
    },
    'scanner.qrTypeReceipt': {
      AppLanguage.az: 'Çek kodu',
      AppLanguage.en: 'Receipt code',
      AppLanguage.ru: 'Код чека',
    },
    'scanner.qrTypeWifi': {
      AppLanguage.az: 'Wi-Fi şəbəkəsi',
      AppLanguage.en: 'Wi-Fi network',
      AppLanguage.ru: 'Сеть Wi-Fi',
    },
    'scanner.qrTypeContact': {
      AppLanguage.az: 'Kontakt',
      AppLanguage.en: 'Contact',
      AppLanguage.ru: 'Контакт',
    },
    'scanner.qrTypePhone': {
      AppLanguage.az: 'Telefon nömrəsi',
      AppLanguage.en: 'Phone number',
      AppLanguage.ru: 'Номер телефона',
    },
    'scanner.qrTypeEmail': {
      AppLanguage.az: 'E-poçt',
      AppLanguage.en: 'Email',
      AppLanguage.ru: 'Эл. почта',
    },
    'scanner.qrTypeText': {
      AppLanguage.az: 'Mətn',
      AppLanguage.en: 'Text',
      AppLanguage.ru: 'Текст',
    },

    // Bildirişlər
    'notifications.title': {
      AppLanguage.az: 'Bildirişlər',
      AppLanguage.en: 'Notifications',
      AppLanguage.ru: 'Уведомления',
    },
    'notifications.empty': {
      AppLanguage.az: 'Hələ bildiriş yoxdur.',
      AppLanguage.en: 'No notifications yet.',
      AppLanguage.ru: 'Уведомлений пока нет.',
    },
    'notifications.emptyShort': {
      AppLanguage.az: 'Yeni bildiriş yoxdur',
      AppLanguage.en: 'No new notifications',
      AppLanguage.ru: 'Новых уведомлений нет',
    },
    'notifications.unread': {
      AppLanguage.az: '{count} oxunmamış bildiriş',
      AppLanguage.en: '{count} unread notifications',
      AppLanguage.ru: '{count} непрочитанных',
    },
    'notifications.markAllRead': {
      AppLanguage.az: 'Hamısını oxunmuş et',
      AppLanguage.en: 'Mark all as read',
      AppLanguage.ru: 'Отметить всё прочитанным',
    },
    'notifications.clear': {
      AppLanguage.az: 'Bildirişləri təmizlə',
      AppLanguage.en: 'Clear notifications',
      AppLanguage.ru: 'Очистить уведомления',
    },
    'notifications.newReceiptTitle': {
      AppLanguage.az: 'Yeni komissiya',
      AppLanguage.en: 'New commission',
      AppLanguage.ru: 'Новая комиссия',
    },
    'notifications.newReceiptBody': {
      AppLanguage.az:
          '{store}: {amount} alış üçün komissiya {commission}.',
      AppLanguage.en:
          '{store}: commission {commission} for a {amount} purchase.',
      AppLanguage.ru:
          '{store}: комиссия {commission} за покупку {amount}.',
    },
    'notifications.cashOutTitle': {
      AppLanguage.az: 'Nağdlaşdırma tamamlandı',
      AppLanguage.en: 'Cash out completed',
      AppLanguage.ru: 'Вывод средств выполнен',
    },
    'notifications.cashOutBody': {
      AppLanguage.az: '{amount} kartınıza göndərildi.',
      AppLanguage.en: '{amount} was sent to your card.',
      AppLanguage.ru: '{amount} отправлено на вашу карту.',
    },
    'notifications.inAppNote': {
      AppLanguage.az:
          'Bildirişlər tətbiq daxilində göstərilir və telefonda saxlanılır. Telefon bağlı olanda gələn bildiriş (real push) üçün server qoşulmalıdır.',
      AppLanguage.en:
          'Notifications are shown inside the app and saved on the phone. Notifications that arrive while the app is closed (real push) need a connected server.',
      AppLanguage.ru:
          'Уведомления показываются внутри приложения и сохраняются на телефоне. Для уведомлений при закрытом приложении (настоящий push) нужен сервер.',
    },

    // Çek filtrləri
    'receipts.count': {
      AppLanguage.az: '{count} çek',
      AppLanguage.en: '{count} receipts',
      AppLanguage.ru: 'Чеков: {count}',
    },
    'receipts.filterAll': {
      AppLanguage.az: 'Hamısı',
      AppLanguage.en: 'All',
      AppLanguage.ru: 'Все',
    },
    'receipts.periodAll': {
      AppLanguage.az: 'Bütün dövr',
      AppLanguage.en: 'All time',
      AppLanguage.ru: 'Всё время',
    },
    'receipts.periodMonth': {
      AppLanguage.az: 'Bu ay',
      AppLanguage.en: 'This month',
      AppLanguage.ru: 'Этот месяц',
    },
    'receipts.periodQuarter': {
      AppLanguage.az: 'Son 3 ay',
      AppLanguage.en: 'Last 3 months',
      AppLanguage.ru: 'Последние 3 месяца',
    },
    'receipts.periodYear': {
      AppLanguage.az: 'Bu il',
      AppLanguage.en: 'This year',
      AppLanguage.ru: 'Этот год',
    },
    'receipts.sortAmount': {
      AppLanguage.az: 'Məbləğə görə',
      AppLanguage.en: 'By amount',
      AppLanguage.ru: 'По сумме',
    },
  };

  /// Sonradan əlavə edilmiş tərcümələr.
  static const Map<String, Map<AppLanguage, String>> _extra = {
    'add.category': {AppLanguage.az: 'Kateqoriya', AppLanguage.en: 'Category', AppLanguage.ru: 'Категория'},
    'add.coverShort': {AppLanguage.az: 'Mağaza şəkli', AppLanguage.en: 'Store photo', AppLanguage.ru: 'Фото магазина'},
    'add.pinHint': {AppLanguage.az: 'Mağaza xəritədə bu stikerlə görünəcək.', AppLanguage.en: 'The store will appear on the map with this sticker.', AppLanguage.ru: 'Магазин будет показан на карте с этой меткой.'},
    'add.pinTitle': {AppLanguage.az: 'Xəritə görüntüsü təyin et', AppLanguage.en: 'Choose the map sticker', AppLanguage.ru: 'Выбрать метку на карте'},
    'add.productImageShort': {AppLanguage.az: 'Məhsul şəkli', AppLanguage.en: 'Product photo', AppLanguage.ru: 'Фото товара'},
    'add.saveFailed': {AppLanguage.az: 'Mağaza serverə yazılmadı: {error}', AppLanguage.en: 'Could not save the store to the server: {error}', AppLanguage.ru: 'Не удалось сохранить магазин на сервере: {error}'},
    'add.saved': {AppLanguage.az: 'Mağaza serverə yazıldı.', AppLanguage.en: 'The store was saved to the server.', AppLanguage.ru: 'Магазин сохранён на сервере.'},
    'add.serverRejected': {AppLanguage.az: 'Server mağazanı qəbul etmədi.', AppLanguage.en: 'The server did not accept the store.', AppLanguage.ru: 'Сервер не принял магазин.'},
    'add.visibilityNote': {AppLanguage.az: 'Əlavə etdiyiniz mağaza və şəkillər bütün istifadəçilərə görünür.', AppLanguage.en: 'The store and photos you add are visible to all users.', AppLanguage.ru: 'Добавленный вами магазин и фото видны всем пользователям.'},
    'admin.accountApproved': {AppLanguage.az: 'Hesab {role} kimi təsdiqləndi.', AppLanguage.en: 'The account was approved as {role}.', AppLanguage.ru: 'Аккаунт одобрен как {role}.'},
    'admin.accountRejected': {AppLanguage.az: 'Hesab rədd edildi.', AppLanguage.en: 'The account was rejected.', AppLanguage.ru: 'Аккаунт отклонён.'},
    'admin.accountRequests': {AppLanguage.az: 'Hesab sorğuları', AppLanguage.en: 'Account requests', AppLanguage.ru: 'Запросы аккаунтов'},
    'admin.accountRequestsHint': {AppLanguage.az: 'Qeydiyyatdan keçən istifadəçilər. Qəbul edilən hesab tətbiqin bütün bölmələrini istifadəçi hüquqları ilə açır.', AppLanguage.en: 'Registered users. An approved account opens all app sections with user rights.', AppLanguage.ru: 'Зарегистрированные пользователи. Одобренный аккаунт открывает все разделы приложения с правами пользователя.'},
    'admin.accountRequestsLoginNeeded': {AppLanguage.az: 'Hesab sorğularını idarə etmək üçün serverdən admin hüququna malik hesabla daxil olun.', AppLanguage.en: 'Sign in with a server admin account to manage account requests.', AppLanguage.ru: 'Войдите с серверным аккаунтом администратора, чтобы управлять запросами аккаунтов.'},
    'admin.approveAdmin': {AppLanguage.az: 'Admin kimi təsdiqlə', AppLanguage.en: 'Approve as admin', AppLanguage.ru: 'Одобрить как администратора'},
    'admin.approveBusiness': {AppLanguage.az: 'Mağaza sahibi kimi təsdiqlə', AppLanguage.en: 'Approve as store owner', AppLanguage.ru: 'Одобрить как владельца магазина'},
    'admin.approveGuide': {AppLanguage.az: 'Bələdçi kimi təsdiqlə', AppLanguage.en: 'Approve as guide', AppLanguage.ru: 'Одобрить как гида'},
    'admin.extMessage': {AppLanguage.az: '"{name}" adlı istifadəçi +1 illik bələdçilik tələb edir.', AppLanguage.en: 'The user "{name}" requests a +1 year guide extension.', AppLanguage.ru: 'Пользователь «{name}» запрашивает продление на +1 год.'},
    'admin.extensionApproved': {AppLanguage.az: 'Bələdçilik müddəti 1 il uzadıldı.', AppLanguage.en: 'Guide validity was extended by 1 year.', AppLanguage.ru: 'Срок гида продлён на 1 год.'},
    'admin.extensionRejected': {AppLanguage.az: 'Uzatma sorğusu rədd edildi.', AppLanguage.en: 'The extension request was rejected.', AppLanguage.ru: 'Запрос на продление отклонён.'},
    'admin.extensionRequests': {AppLanguage.az: 'Bələdçilik uzatma sorğuları', AppLanguage.en: 'Guide extension requests', AppLanguage.ru: 'Запросы на продление срока гида'},
    'admin.extensionRequestsLoginNeeded': {AppLanguage.az: 'Uzatma sorğularını görmək üçün server admin girişi tələb olunur (Supabase).', AppLanguage.en: 'Server admin sign-in is required to see extension requests (Supabase).', AppLanguage.ru: 'Для просмотра запросов на продление нужен вход администратора сервера (Supabase).'},
    'admin.extensionRequestsShort': {AppLanguage.az: 'Uzatma sorğuları', AppLanguage.en: 'Extension requests', AppLanguage.ru: 'Запросы на продление'},
    'admin.fiscalIdLine': {AppLanguage.az: 'Fiskal ID: {id}', AppLanguage.en: 'Fiscal ID: {id}', AppLanguage.ru: 'Фискальный ID: {id}'},
    'admin.manageStores': {AppLanguage.az: 'Mağazaları idarə et', AppLanguage.en: 'Manage stores', AppLanguage.ru: 'Управление магазинами'},
    'admin.manageStoresHint': {AppLanguage.az: 'Mağazanı dondur, mağazanı sil, məhsulları redaktə et', AppLanguage.en: 'Freeze a store, delete a store, edit products', AppLanguage.ru: 'Заморозить магазин, удалить магазин, редактировать товары'},
    'admin.manageUsers': {AppLanguage.az: 'İstifadəçiləri idarə et', AppLanguage.en: 'Manage users', AppLanguage.ru: 'Управление пользователями'},
    'admin.manageUsersHint': {AppLanguage.az: 'Hesabı dondur, hesabı sil, məlumatlara bax', AppLanguage.en: 'Freeze an account, delete an account, view details', AppLanguage.ru: 'Заморозить аккаунт, удалить аккаунт, посмотреть данные'},
    'admin.noAccountRequests': {AppLanguage.az: 'Yeni hesab sorğusu yoxdur.', AppLanguage.en: 'No new account requests.', AppLanguage.ru: 'Новых запросов аккаунтов нет.'},
    'admin.noExtensionRequests': {AppLanguage.az: 'Gözləyən uzatma sorğusu yoxdur.', AppLanguage.en: 'No pending extension requests.', AppLanguage.ru: 'Нет ожидающих запросов на продление.'},
    'admin.noReceiptRequests': {AppLanguage.az: 'Gözləyən çek sorğusu yoxdur.', AppLanguage.en: 'No pending receipt requests.', AppLanguage.ru: 'Нет ожидающих запросов чеков.'},
    'admin.noStoreRequests': {AppLanguage.az: 'Gözləyən mağaza sorğusu yoxdur.', AppLanguage.en: 'No pending store requests.', AppLanguage.ru: 'Нет ожидающих запросов магазинов.'},
    'admin.notAccepted': {AppLanguage.az: 'Server bu dəyişikliyi qəbul etmədi. Yenidən cəhd edin.', AppLanguage.en: 'The server did not accept this change. Try again.', AppLanguage.ru: 'Сервер не принял это изменение. Попробуйте снова.'},
    'admin.pendingTotal': {AppLanguage.az: 'Gözləyən sorğu: {total}', AppLanguage.en: 'Pending requests: {total}', AppLanguage.ru: 'Ожидающих запросов: {total}'},
    'admin.reasonEmpty': {AppLanguage.az: 'Səbəbi yazın.', AppLanguage.en: 'Enter a reason.', AppLanguage.ru: 'Напишите причину.'},
    'admin.reasonRequired': {AppLanguage.az: 'Səbəb (məcburidir)', AppLanguage.en: 'Reason (required)', AppLanguage.ru: 'Причина (обязательно)'},
    'admin.receiptApproved': {AppLanguage.az: 'Çek təsdiqləndi.', AppLanguage.en: 'The receipt was approved.', AppLanguage.ru: 'Чек одобрен.'},
    'admin.receiptHistory': {AppLanguage.az: 'Tarixçə', AppLanguage.en: 'History', AppLanguage.ru: 'История'},
    'admin.receiptHistoryTitle': {AppLanguage.az: 'Çek sorğuları tarixçəsi', AppLanguage.en: 'Receipt request history', AppLanguage.ru: 'История запросов чеков'},
    'admin.noReceiptHistory': {AppLanguage.az: 'Keçmiş çek sorğusu yoxdur.', AppLanguage.en: 'No past receipt requests.', AppLanguage.ru: 'Прошлых запросов чеков нет.'},
    'admin.receiptRejected': {AppLanguage.az: 'Çek rədd edildi.', AppLanguage.en: 'The receipt was rejected.', AppLanguage.ru: 'Чек отклонён.'},
    'admin.receiptRequests': {AppLanguage.az: 'Çek sorğuları', AppLanguage.en: 'Receipt requests', AppLanguage.ru: 'Запросы чеков'},
    'admin.regRole': {AppLanguage.az: 'Qeydiyyat: {role}', AppLanguage.en: 'Registered as: {role}', AppLanguage.ru: 'Регистрация: {role}'},
    'admin.rejectReceiptTitle': {AppLanguage.az: 'Çeki rədd et', AppLanguage.en: 'Reject the receipt', AppLanguage.ru: 'Отклонить чек'},
    'admin.reply': {AppLanguage.az: 'Cavab ver', AppLanguage.en: 'Reply', AppLanguage.ru: 'Ответить'},
    'admin.replyEmpty': {AppLanguage.az: 'Cavabı yazın.', AppLanguage.en: 'Write a reply.', AppLanguage.ru: 'Напишите ответ.'},
    'admin.replyRequired': {AppLanguage.az: 'Cavab (məcburidir)', AppLanguage.en: 'Reply (required)', AppLanguage.ru: 'Ответ (обязательно)'},
    'admin.replySent': {AppLanguage.az: 'Cavab göndərildi.', AppLanguage.en: 'The reply was sent.', AppLanguage.ru: 'Ответ отправлен.'},
    'admin.sessionRequired': {AppLanguage.az: 'Admin sessiyası tələb olunur.', AppLanguage.en: 'An admin session is required.', AppLanguage.ru: 'Требуется сессия администратора.'},
    'admin.storeApproved': {AppLanguage.az: 'Mağaza icazəsi verildi.', AppLanguage.en: 'Store permission was granted.', AppLanguage.ru: 'Разрешение на магазин выдано.'},
    'admin.storeMessage': {AppLanguage.az: '"{name}" əlavə mağaza yaratmaq istəyir.', AppLanguage.en: '"{name}" wants to create an additional store.', AppLanguage.ru: '«{name}» хочет создать дополнительный магазин.'},
    'admin.storeRejected': {AppLanguage.az: 'Mağaza sorğusu rədd edildi.', AppLanguage.en: 'The store request was rejected.', AppLanguage.ru: 'Запрос магазина отклонён.'},
    'admin.storeRequests': {AppLanguage.az: 'Mağaza sorğuları', AppLanguage.en: 'Store requests', AppLanguage.ru: 'Запросы магазинов'},
    'admin.storeRequestsHint': {AppLanguage.az: 'Mağaza sahibləri əlavə mağaza üçün icazə istəyir. Təsdiqdən sonra bir mağaza yaratmaq hüququ açılır.', AppLanguage.en: 'Store owners ask for permission for an additional store. After approval, the right to create one store opens.', AppLanguage.ru: 'Владельцы магазинов просят разрешение на дополнительный магазин. После одобрения открывается право создать один магазин.'},
    'admin.storeRequestsLoginNeeded': {AppLanguage.az: 'Mağaza sorğularını görmək üçün server admin girişi tələb olunur (Supabase).', AppLanguage.en: 'Server admin sign-in is required to see store requests (Supabase).', AppLanguage.ru: 'Для просмотра запросов магазинов нужен вход администратора сервера (Supabase).'},
    'api.badCredentials': {AppLanguage.az: 'İstifadəçi adı və ya parol yanlışdır.', AppLanguage.en: 'Wrong username or password.', AppLanguage.ru: 'Неверное имя пользователя или пароль.'},
    'api.badResponse': {AppLanguage.az: 'Serverdən gözlənilməz cavab gəldi.', AppLanguage.en: 'The server returned an unexpected response.', AppLanguage.ru: 'Сервер вернул неожиданный ответ.'},
    'api.emailTaken': {AppLanguage.az: 'Bu e-poçt artıq qeydiyyatdan keçib.', AppLanguage.en: 'This email is already registered.', AppLanguage.ru: 'Этот адрес уже зарегистрирован.'},
    'api.loginFailed': {AppLanguage.az: 'Giriş alınmadı. Məlumatları yoxlayın.', AppLanguage.en: 'Sign-in failed. Check your details.', AppLanguage.ru: 'Вход не выполнен. Проверьте данные.'},
    'api.loginRejected': {AppLanguage.az: 'Giriş rədd edildi.', AppLanguage.en: 'Sign-in was rejected.', AppLanguage.ru: 'Вход отклонён.'},
    'api.network': {AppLanguage.az: 'Şəbəkə xətası. İnternet bağlantısını yoxlayın.', AppLanguage.en: 'Network error. Check your internet connection.', AppLanguage.ru: 'Ошибка сети. Проверьте подключение к интернету.'},
    'api.noCommissionRule': {AppLanguage.az: 'Bu obyekt üçün aktiv komissiya qaydası yoxdur.', AppLanguage.en: 'There is no active commission rule for this business.', AppLanguage.ru: 'Для этого объекта нет активного правила комиссии.'},
    'api.receiptDuplicate': {AppLanguage.az: 'Bu qəbz artıq daxil edilib.', AppLanguage.en: 'This receipt has already been entered.', AppLanguage.ru: 'Этот чек уже введён.'},
    'api.serverError': {AppLanguage.az: 'Server xətası ({code}).', AppLanguage.en: 'Server error ({code}).', AppLanguage.ru: 'Ошибка сервера ({code}).'},
    'api.serverErrorRetry': {AppLanguage.az: 'Server xətası. Yenidən cəhd edin.', AppLanguage.en: 'Server error. Try again.', AppLanguage.ru: 'Ошибка сервера. Попробуйте снова.'},
    'api.serverNotSet': {AppLanguage.az: 'Server ünvanı təyin olunmayıb.', AppLanguage.en: 'Server address is not set.', AppLanguage.ru: 'Адрес сервера не задан.'},
    'api.sessionEnded': {AppLanguage.az: 'Sessiya bitib', AppLanguage.en: 'The session has expired', AppLanguage.ru: 'Сессия истекла'},
    'api.sessionExpired': {AppLanguage.az: 'Sessiya bitib. Yenidən daxil olun.', AppLanguage.en: 'The session has expired. Sign in again.', AppLanguage.ru: 'Сессия истекла. Войдите снова.'},
    'api.wrongEmailPassword': {AppLanguage.az: 'E-poçt və ya parol yanlışdır.', AppLanguage.en: 'Wrong email or password.', AppLanguage.ru: 'Неверный адрес почты или пароль.'},
    'appeal.accepted': {AppLanguage.az: 'Müraciət qeydə alındı.', AppLanguage.en: 'The appeal was recorded.', AppLanguage.ru: 'Обращение принято.'},
    'appeal.adminTitle': {AppLanguage.az: 'Adminə müraciətlər', AppLanguage.en: 'Appeals to the admin', AppLanguage.ru: 'Обращения к администратору'},
    'appeal.closed': {AppLanguage.az: 'Müraciət bağlandı.', AppLanguage.en: 'The appeal was closed.', AppLanguage.ru: 'Обращение закрыто.'},
    'appeal.empty': {AppLanguage.az: 'Müraciətin mətnini yazın.', AppLanguage.en: 'Write the message text.', AppLanguage.ru: 'Напишите текст обращения.'},
    'appeal.field': {AppLanguage.az: 'Müraciətin mətni', AppLanguage.en: 'Message text', AppLanguage.ru: 'Текст обращения'},
    'appeal.hint': {AppLanguage.az: 'Sualınızı və ya sorğunuzu yazın. Müraciət adminə bildiriş kimi gedir.', AppLanguage.en: 'Write your question or request. The appeal goes to the admin as a notification.', AppLanguage.ru: 'Напишите ваш вопрос или запрос. Обращение приходит администратору как уведомление.'},
    'appeal.none': {AppLanguage.az: 'Müraciət yoxdur.', AppLanguage.en: 'No appeals.', AppLanguage.ru: 'Обращений нет.'},
    'appeal.sent': {AppLanguage.az: 'Müraciət adminə göndərildi.', AppLanguage.en: 'The appeal was sent to the admin.', AppLanguage.ru: 'Обращение отправлено администратору.'},
    'appeal.title': {AppLanguage.az: 'Adminə müraciət', AppLanguage.en: 'Appeal to the admin', AppLanguage.ru: 'Обращение к администратору'},
    'auth.accountType': {AppLanguage.az: 'Hesabın növü', AppLanguage.en: 'Account type', AppLanguage.ru: 'Тип аккаунта'},
    'auth.haveAccount': {AppLanguage.az: 'Hesabınız var? Daxil olun', AppLanguage.en: 'Already have an account? Sign in', AppLanguage.ru: 'Уже есть аккаунт? Войдите'},
    'auth.loginTitle': {AppLanguage.az: 'Hesabınıza daxil olun', AppLanguage.en: 'Sign in to your account', AppLanguage.ru: 'Войдите в аккаунт'},
    'auth.noAccount': {AppLanguage.az: 'Hesabınız yoxdur? Qeydiyyatdan keçin', AppLanguage.en: "Don't have an account? Sign up", AppLanguage.ru: 'Нет аккаунта? Зарегистрируйтесь'},
    'auth.register': {AppLanguage.az: 'Qeydiyyatdan keç', AppLanguage.en: 'Sign up', AppLanguage.ru: 'Зарегистрироваться'},
    'auth.registerTitle': {AppLanguage.az: 'Yeni hesab yaradın', AppLanguage.en: 'Create a new account', AppLanguage.ru: 'Создайте новый аккаунт'},
    'auth.businessNote': {AppLanguage.az: 'Mağaza sahibi hesabı admin təsdiqindən sonra açılır.', AppLanguage.en: 'A store owner account opens after admin approval.', AppLanguage.ru: 'Аккаунт владельца магазина открывается после одобрения администратора.'},
    'auth.checkEmail': {AppLanguage.az: 'Qeydiyyat alındı. E-poçtunuza gələn təsdiq linkinə basın, sonra daxil olun.', AppLanguage.en: 'Registration received. Click the confirmation link in your email, then sign in.', AppLanguage.ru: 'Регистрация получена. Нажмите ссылку подтверждения в письме, затем войдите.'},
    'auth.firstName': {AppLanguage.az: 'Ad', AppLanguage.en: 'First name', AppLanguage.ru: 'Имя'},
    'auth.lastName': {AppLanguage.az: 'Soyad', AppLanguage.en: 'Surname', AppLanguage.ru: 'Фамилия'},
    'auth.firstNameRequired': {AppLanguage.az: 'Adınızı yazın', AppLanguage.en: 'Enter your first name', AppLanguage.ru: 'Введите имя'},
    'auth.lastNameRequired': {AppLanguage.az: 'Soyadınızı yazın', AppLanguage.en: 'Enter your surname', AppLanguage.ru: 'Введите фамилию'},
    'auth.privacyAccept': {AppLanguage.az: 'Gizlilik siyasətini oxudum və qəbul edirəm', AppLanguage.en: 'I have read and accept the Privacy policy', AppLanguage.ru: 'Я прочитал(а) и принимаю Политику конфиденциальности'},
    'auth.privacyLink': {AppLanguage.az: 'Gizlilik siyasəti', AppLanguage.en: 'Privacy policy', AppLanguage.ru: 'Политика конфиденциальности'},
    'auth.privacyRequired': {AppLanguage.az: 'Qeydiyyat üçün gizlilik siyasətini qəbul edin.', AppLanguage.en: 'Accept the Privacy policy to register.', AppLanguage.ru: 'Для регистрации примите Политику конфиденциальности.'},
    'auth.fullName': {AppLanguage.az: 'Ad, soyad', AppLanguage.en: 'Full name', AppLanguage.ru: 'Имя, фамилия'},
    'auth.invalidEmail': {AppLanguage.az: 'Düzgün e-poçt yazın', AppLanguage.en: 'Enter a valid email', AppLanguage.ru: 'Введите правильный адрес почты'},
    'auth.nameRequired': {AppLanguage.az: 'Adınızı yazın', AppLanguage.en: 'Enter your name', AppLanguage.ru: 'Введите имя'},
    'auth.passwordShort': {AppLanguage.az: 'Parol ən azı 6 simvol olmalıdır', AppLanguage.en: 'The password must be at least 6 characters', AppLanguage.ru: 'Пароль должен быть не короче 6 символов'},
    'auth.phone': {AppLanguage.az: 'Telefon', AppLanguage.en: 'Phone', AppLanguage.ru: 'Телефон'},
    'biz.amount': {AppLanguage.az: 'Məbləğ: {amount}', AppLanguage.en: 'Amount: {amount}', AppLanguage.ru: 'Сумма: {amount}'},
    'biz.code': {AppLanguage.az: 'Kod: {code}', AppLanguage.en: 'Code: {code}', AppLanguage.ru: 'Код: {code}'},
    'biz.commissionNote': {AppLanguage.az: 'Komissiya serverdə hesablanır.', AppLanguage.en: 'The commission is calculated on the server.', AppLanguage.ru: 'Комиссия рассчитывается на сервере.'},
    'biz.creditedAmount': {AppLanguage.az: 'Hesaba alınan məbləğ (AZN)', AppLanguage.en: 'Credited amount (AZN)', AppLanguage.ru: 'Зачисленная сумма (AZN)'},
    'biz.deleteStore': {AppLanguage.az: 'Mağazanı sil', AppLanguage.en: 'Delete the store', AppLanguage.ru: 'Удалить магазин'},
    'biz.deleteStoreConfirm': {AppLanguage.az: '{name} silinsin? Mağaza və məhsulları istifadəçilərə görünməyəcək. Yenidən mağaza yaratmaq üçün adminə sorğu göndərməlisiniz.', AppLanguage.en: 'Delete {name}? The store and its products will not be visible to users. To create a store again, you must send a request to the admin.', AppLanguage.ru: 'Удалить {name}? Магазин и его товары не будут видны пользователям. Чтобы снова создать магазин, нужно отправить запрос администратору.'},
    'biz.guideAmount': {AppLanguage.az: 'Bələdçinin yazdığı məbləğ: {amount}', AppLanguage.en: 'Amount entered by the guide: {amount}', AppLanguage.ru: 'Сумма, указанная гидом: {amount}'},
    'biz.history': {AppLanguage.az: 'Keçmiş əməliyyatlar', AppLanguage.en: 'Past transactions', AppLanguage.ru: 'Прошлые операции'},
    'biz.historyEmpty': {AppLanguage.az: 'Tarixçə boşdur.', AppLanguage.en: 'The history is empty.', AppLanguage.ru: 'История пуста.'},
    'biz.limit': {AppLanguage.az: '1 mağaza limitiniz var. Ayarlardan adminə sorğu göndərin.', AppLanguage.en: 'You have a limit of 1 store. Send a request to the admin from Settings.', AppLanguage.ru: 'У вас лимит 1 магазин. Отправьте запрос администратору из настроек.'},
    'biz.linkFailed': {AppLanguage.az: 'Mağaza istifadəçiyə bağlanmadı.', AppLanguage.en: 'The store was not linked to the user.', AppLanguage.ru: 'Магазин не привязан к пользователю.'},
    'biz.noPendingTxns': {AppLanguage.az: 'Gözləyən sorğu yoxdur.', AppLanguage.en: 'No pending requests.', AppLanguage.ru: 'Нет ожидающих запросов.'},
    'biz.noStores': {AppLanguage.az: 'Mağazanız yoxdur. İlk mağazanızı əlavə edin.', AppLanguage.en: 'You have no store. Add your first store.', AppLanguage.ru: 'У вас нет магазина. Добавьте первый магазин.'},
    'biz.object': {AppLanguage.az: 'Obyekt', AppLanguage.en: 'Business', AppLanguage.ru: 'Объект'},
    'biz.overdueNote': {AppLanguage.az: 'Xatırlatma: {count} çekin ödənişi gecikir.', AppLanguage.en: 'Reminder: payment is overdue for {count} receipts.', AppLanguage.ru: 'Напоминание: оплата просрочена по {count} чекам.'},
    'biz.paid': {AppLanguage.az: 'Ödədim', AppLanguage.en: 'I paid', AppLanguage.ru: 'Я оплатил'},
    'biz.paymentMarked': {AppLanguage.az: 'Ödəniş qeyd olundu. Bələdçi "Aldım" düyməsini basmalıdır.', AppLanguage.en: 'Payment was recorded. The guide must tap "Received".', AppLanguage.ru: 'Оплата отмечена. Гид должен нажать «Получил».'},
    'biz.pendingTxns': {AppLanguage.az: 'Təsdiq gözləyən sorğular ({count})', AppLanguage.en: 'Requests awaiting approval ({count})', AppLanguage.ru: 'Запросы, ожидающие одобрения ({count})'},
    'biz.receiptApproved': {AppLanguage.az: 'Çek təsdiqləndi. Ödənişi gün sonuna qədər edin.', AppLanguage.en: 'The receipt was approved. Make the payment by the end of the day.', AppLanguage.ru: 'Чек одобрен. Оплатите до конца дня.'},
    'biz.receiptRef': {AppLanguage.az: 'Qəbz: {ref}', AppLanguage.en: 'Receipt: {ref}', AppLanguage.ru: 'Чек: {ref}'},
    'biz.receiptRequests': {AppLanguage.az: 'Çek sorğuları ({count})', AppLanguage.en: 'Receipt requests ({count})', AppLanguage.ru: 'Запросы чеков ({count})'},
    'biz.secondStoreAsk': {AppLanguage.az: 'Əlavə mağaza üçün ayarlardan adminə müraciət et', AppLanguage.en: 'Ask the admin for an additional store in Settings', AppLanguage.ru: 'Запросите у администратора дополнительный магазин в настройках'},
    'biz.storeDeleted': {AppLanguage.az: 'Mağaza silindi.', AppLanguage.en: 'The store was deleted.', AppLanguage.ru: 'Магазин удалён.'},
    'biz.txnApproved': {AppLanguage.az: 'Əməliyyat təsdiqləndi.', AppLanguage.en: 'The transaction was approved.', AppLanguage.ru: 'Операция подтверждена.'},
    'biz.txnRejected': {AppLanguage.az: 'Əməliyyat rədd edildi.', AppLanguage.en: 'The transaction was rejected.', AppLanguage.ru: 'Операция отклонена.'},
    'cat.cafe': {AppLanguage.az: 'Kafe', AppLanguage.en: 'Cafe', AppLanguage.ru: 'Кафе'},
    'cat.other': {AppLanguage.az: 'Digər', AppLanguage.en: 'Other', AppLanguage.ru: 'Другое'},
    'cat.pub': {AppLanguage.az: 'Pub / bar', AppLanguage.en: 'Pub / bar', AppLanguage.ru: 'Паб / бар'},
    'cat.restaurant': {AppLanguage.az: 'Restoran', AppLanguage.en: 'Restaurant', AppLanguage.ru: 'Ресторан'},
    'cat.shop': {AppLanguage.az: 'Mağaza', AppLanguage.en: 'Store', AppLanguage.ru: 'Магазин'},
    'cat.souvenir': {AppLanguage.az: 'Suvenir', AppLanguage.en: 'Souvenir', AppLanguage.ru: 'Сувениры'},
    'cat.transport': {AppLanguage.az: 'Nəqliyyat', AppLanguage.en: 'Transport', AppLanguage.ru: 'Транспорт'},
    'common.approve': {AppLanguage.az: 'Təsdiq et', AppLanguage.en: 'Approve', AppLanguage.ru: 'Одобрить'},
    'common.cancel': {AppLanguage.az: 'Ləğv et', AppLanguage.en: 'Cancel', AppLanguage.ru: 'Отмена'},
    'common.confirm': {AppLanguage.az: 'Təsdiqlə', AppLanguage.en: 'Confirm', AppLanguage.ru: 'Подтвердить'},
    'common.delete': {AppLanguage.az: 'Sil', AppLanguage.en: 'Delete', AppLanguage.ru: 'Удалить'},
    'common.invalidAmount': {AppLanguage.az: 'Məbləği düzgün yazın.', AppLanguage.en: 'Enter a correct amount.', AppLanguage.ru: 'Введите правильную сумму.'},
    'common.noName': {AppLanguage.az: 'Ad qeyd olunmayıb', AppLanguage.en: 'Name not set', AppLanguage.ru: 'Имя не указано'},
    'common.notCalculated': {AppLanguage.az: 'Hələ hesablanmayıb', AppLanguage.en: 'Not calculated yet', AppLanguage.ru: 'Ещё не рассчитано'},
    'common.photoAdd': {AppLanguage.az: 'Şəkil əlavə et', AppLanguage.en: 'Add a photo', AppLanguage.ru: 'Добавить фото'},
    'common.refresh': {AppLanguage.az: 'Yenilə', AppLanguage.en: 'Refresh', AppLanguage.ru: 'Обновить'},
    'common.reject': {AppLanguage.az: 'Rədd et', AppLanguage.en: 'Reject', AppLanguage.ru: 'Отклонить'},
    'common.retry': {AppLanguage.az: 'Yenidən', AppLanguage.en: 'Retry', AppLanguage.ru: 'Повторить'},
    'common.retryCheck': {AppLanguage.az: 'Yenidən yoxla', AppLanguage.en: 'Try again', AppLanguage.ru: 'Повторить'},
    'common.save': {AppLanguage.az: 'Yadda saxla', AppLanguage.en: 'Save', AppLanguage.ru: 'Сохранить'},
    'common.send': {AppLanguage.az: 'Göndər', AppLanguage.en: 'Send', AppLanguage.ru: 'Отправить'},
    'common.user': {AppLanguage.az: 'İstifadəçi', AppLanguage.en: 'User', AppLanguage.ru: 'Пользователь'},
    'guideId.brand': {AppLanguage.az: 'MACAVELA · BƏLƏDÇİ', AppLanguage.en: 'MACAVELA · GUIDE', AppLanguage.ru: 'MACAVELA · ГИД'},
    'guideId.note': {AppLanguage.az: 'Vəsiqə tətbiq daxilində göstərilir. Rəsmi bələdçi məlumatları serverdə saxlanılır; şəxsi məlumatlar üçüncü şəxslərlə paylaşılmır.', AppLanguage.en: 'The ID card is shown inside the app. Official guide data is stored on the server; personal data is not shared with third parties.', AppLanguage.ru: 'Удостоверение показывается внутри приложения. Официальные данные гида хранятся на сервере; личные данные не передаются третьим лицам.'},
    'guideId.pending': {AppLanguage.az: 'Hesabınız təsdiq gözləyir. Vəsiqə administrator təsdiqindən sonra tam qüvvəyə minir.', AppLanguage.en: 'Your account is awaiting approval. The ID card becomes fully valid after administrator approval.', AppLanguage.ru: 'Ваш аккаунт ожидает одобрения. Удостоверение полностью действует после одобрения администратором.'},
    'home.accountDeleted': {AppLanguage.az: 'Hesab silinib', AppLanguage.en: 'Account deleted', AppLanguage.ru: 'Аккаунт удалён'},
    'home.accountDeletedBody': {AppLanguage.az: 'Sizin hesabınız admin tərəfindən silinib. Tətbiqdən istifadə mümkün deyil.', AppLanguage.en: 'Your account was deleted by the admin. The app can no longer be used.', AppLanguage.ru: 'Ваш аккаунт удалён администратором. Пользоваться приложением невозможно.'},
    'home.accountFrozen': {AppLanguage.az: 'Hesabınız admin tərəfindən dondurulub', AppLanguage.en: 'Your account is frozen by the admin', AppLanguage.ru: 'Ваш аккаунт заморожен администратором'},
    'home.accountFrozenBody': {AppLanguage.az: 'Hesabınız admin tərəfindən dondurulub. Hesab açılana qədər tətbiqdən istifadə mümkün deyil.', AppLanguage.en: 'Your account is frozen by the admin. The app cannot be used until the account is opened.', AppLanguage.ru: 'Ваш аккаунт заморожен администратором. Пользоваться приложением нельзя до открытия аккаунта.'},
    'image.added': {AppLanguage.az: 'Şəkil əlavə olunub.', AppLanguage.en: 'Photo added.', AppLanguage.ru: 'Фото добавлено.'},
    'image.adminOnly': {AppLanguage.az: 'Şəkil yükləmək üçün server admin hesabı ilə daxil olun.', AppLanguage.en: 'Sign in with a server admin account to upload a photo.', AppLanguage.ru: 'Войдите с серверным аккаунтом администратора, чтобы загрузить фото.'},
    'image.loadFailed': {AppLanguage.az: 'Şəkil yüklənmədi.', AppLanguage.en: 'The image did not load.', AppLanguage.ru: 'Изображение не загрузилось.'},
    'image.none': {AppLanguage.az: 'Şəkil seçilməyib.', AppLanguage.en: 'No photo selected.', AppLanguage.ru: 'Фото не выбрано.'},
    'loading.failed': {AppLanguage.az: 'Tətbiq açılmadı. İnterneti yoxlayın.', AppLanguage.en: 'The app did not open. Check your internet.', AppLanguage.ru: 'Приложение не открылось. Проверьте интернет.'},
    'loading.loading': {AppLanguage.az: 'Yüklənir...', AppLanguage.en: 'Loading...', AppLanguage.ru: 'Загрузка...'},
    'loading.tagline': {AppLanguage.az: 'Bələdçi platforması', AppLanguage.en: 'Guide platform', AppLanguage.ru: 'Платформа для гидов'},
    'logout.confirm': {AppLanguage.az: 'Çıx', AppLanguage.en: 'Sign out', AppLanguage.ru: 'Выйти'},
    'logout.stay': {AppLanguage.az: 'Qal', AppLanguage.en: 'Stay', AppLanguage.ru: 'Остаться'},
    'logout.title': {AppLanguage.az: 'Çıxmaq istədiyinizdən əminsiniz?', AppLanguage.en: 'Are you sure you want to sign out?', AppLanguage.ru: 'Вы уверены, что хотите выйти?'},
    'map.guideOnly': {AppLanguage.az: 'Çek sorğusu üçün bələdçi hesabı ilə daxil olun.', AppLanguage.en: 'Sign in with a guide account to send a receipt request.', AppLanguage.ru: 'Войдите с аккаунтом гида, чтобы отправить запрос чека.'},
    'map.request': {AppLanguage.az: 'Tələb et', AppLanguage.en: 'Request', AppLanguage.ru: 'Запросить'},
    'map.requestSent': {AppLanguage.az: 'Sorğu göndərildi. Statusu "Çeklər" bölməsində görəcəksiniz.', AppLanguage.en: 'The request was sent. You can see its status in the "Receipts" section.', AppLanguage.ru: 'Запрос отправлен. Статус будет виден в разделе «Чеки».'},
    'nav.receiptsShort': {AppLanguage.az: 'Çek', AppLanguage.en: 'Receipt', AppLanguage.ru: 'Чек'},
    'pdf.business': {AppLanguage.az: 'Obyekt', AppLanguage.en: 'Business', AppLanguage.ru: 'Объект'},
    'pdf.note': {AppLanguage.az: 'Komissiya məbləği serverdə hesablanır. Bu sənəd məlumat xarakteri daşıyır.', AppLanguage.en: 'The commission amount is calculated on the server. This document is for information only.', AppLanguage.ru: 'Сумма комиссии рассчитывается на сервере. Этот документ носит информационный характер.'},
    'pdf.title': {AppLanguage.az: 'Çek məlumatı', AppLanguage.en: 'Receipt details', AppLanguage.ru: 'Данные чека'},
    'profile.codeNotSet': {AppLanguage.az: 'Hələ təyin olunmayıb', AppLanguage.en: 'Not set yet', AppLanguage.ru: 'Ещё не назначен'},
    'profile.edit': {AppLanguage.az: 'Məlumatları redaktə et', AppLanguage.en: 'Edit details', AppLanguage.ru: 'Редактировать данные'},
    'profile.editHint': {AppLanguage.az: 'Ad, soyad və telefon', AppLanguage.en: 'Name and phone', AppLanguage.ru: 'Имя, фамилия и телефон'},
    'profile.extendRequestNote': {AppLanguage.az: 'Sorğu adminə göndərilir; təsdiqdən sonra 1 il əlavə olunur.', AppLanguage.en: 'The request is sent to the admin; after approval one year is added.', AppLanguage.ru: 'Запрос отправляется администратору; после одобрения добавляется один год.'},
    'profile.extensionSent': {AppLanguage.az: '"{name}" adlı istifadəçi +1 illik bələdçilik tələb edir. Sorğu adminə göndərildi.', AppLanguage.en: 'The user "{name}" requests a +1 year guide extension. The request was sent to the admin.', AppLanguage.ru: 'Пользователь «{name}» запрашивает продление на +1 год. Запрос отправлен администратору.'},
    'profile.guideCode': {AppLanguage.az: 'Bələdçi kodu', AppLanguage.en: 'Guide code', AppLanguage.ru: 'Код гида'},
    'profile.guideId': {AppLanguage.az: 'Bələdçi vəsiqəsi', AppLanguage.en: 'Guide ID card', AppLanguage.ru: 'Удостоверение гида'},
    'profile.nameRequired': {AppLanguage.az: 'Adınızı yazın.', AppLanguage.en: 'Enter your name.', AppLanguage.ru: 'Введите имя.'},
    'profile.noName': {AppLanguage.az: 'Ad yoxdur', AppLanguage.en: 'No name', AppLanguage.ru: 'Нет имени'},
    'profile.pendingNote': {AppLanguage.az: 'Hesabınız təsdiq gözləyir. Təsdiqdən sonra alış qeydə ala biləcəksiniz.', AppLanguage.en: 'Your account is awaiting approval. After approval you can record purchases.', AppLanguage.ru: 'Ваш аккаунт ожидает одобрения. После одобрения вы сможете записывать покупки.'},
    'profile.saved': {AppLanguage.az: 'Məlumatlar yeniləndi.', AppLanguage.en: 'Details updated.', AppLanguage.ru: 'Данные обновлены.'},
    'purchase.amount': {AppLanguage.az: 'Alış məbləği (AZN)', AppLanguage.en: 'Purchase amount (AZN)', AppLanguage.ru: 'Сумма покупки (AZN)'},
    'purchase.cardLast4': {AppLanguage.az: 'Kartın son 4 rəqəmini yazın.', AppLanguage.en: 'Enter the last 4 digits of the card.', AppLanguage.ru: 'Введите последние 4 цифры карты.'},
    'purchase.cardLast8': {AppLanguage.az: 'Kartın son 8 rəqəmi (istəyə bağlı)', AppLanguage.en: 'Last 8 card digits (optional)', AppLanguage.ru: 'Последние 8 цифр карты (необязательно)'},
    'purchase.note': {AppLanguage.az: 'Komissiya serverdə hesablanır və obyekt təsdiqindən sonra balansınıza düşür.', AppLanguage.en: 'The commission is calculated on the server and goes to your balance after the business confirms.', AppLanguage.ru: 'Комиссия рассчитывается на сервере и поступает на ваш баланс после подтверждения объекта.'},
    'purchase.receipt': {AppLanguage.az: 'Qəbz nömrəsi', AppLanguage.en: 'Receipt number', AppLanguage.ru: 'Номер чека'},
    'purchase.receiptHint': {AppLanguage.az: 'Məs. 0012345', AppLanguage.en: 'e.g. 0012345', AppLanguage.ru: 'Напр. 0012345'},
    'purchase.receiptRequired': {AppLanguage.az: 'Qəbz nömrəsini yazın.', AppLanguage.en: 'Enter the receipt number.', AppLanguage.ru: 'Введите номер чека.'},
    'purchase.title': {AppLanguage.az: 'Alış qeydə al', AppLanguage.en: 'Record a purchase', AppLanguage.ru: 'Записать покупку'},
    'purchase.tourist': {AppLanguage.az: 'Turistin adı (istəyə bağlı)', AppLanguage.en: 'Tourist name (optional)', AppLanguage.ru: 'Имя туриста (необязательно)'},
    'receipt.amount': {AppLanguage.az: 'Məbləğ', AppLanguage.en: 'Amount', AppLanguage.ru: 'Сумма'},
    'receipt.eligible': {AppLanguage.az: 'Hesaba alınan', AppLanguage.en: 'Credited', AppLanguage.ru: 'Зачислено'},
    'receipt.fiscalId': {AppLanguage.az: 'Fiskal ID', AppLanguage.en: 'Fiscal ID', AppLanguage.ru: 'Фискальный ID'},
    'receipt.fiscalTitle': {AppLanguage.az: 'FİSKAL ÇEK', AppLanguage.en: 'FISCAL RECEIPT', AppLanguage.ru: 'ФИСКАЛЬНЫЙ ЧЕК'},
    'receipt.note': {AppLanguage.az: 'Qeyd', AppLanguage.en: 'Note', AppLanguage.ru: 'Примечание'},
    'receipt.presentedBy': {AppLanguage.az: 'Təqdim edən', AppLanguage.en: 'Presented by', AppLanguage.ru: 'Представил'},
    'receipt.receiptRef': {AppLanguage.az: 'Qəbz', AppLanguage.en: 'Receipt', AppLanguage.ru: 'Чек'},
    'req.amountNoQr': {AppLanguage.az: 'QR-də yoxdur — 3-cü addımda yazın', AppLanguage.en: 'Not in the QR — enter it in step 3', AppLanguage.ru: 'Нет в QR — введите на шаге 3'},
    'req.cameraFailed': {AppLanguage.az: 'Kamera açılmadı: {error}', AppLanguage.en: 'The camera did not open: {error}', AppLanguage.ru: 'Камера не открылась: {error}'},
    'req.cameraHint': {AppLanguage.az: 'Kameranı çekin QR koduna tutun', AppLanguage.en: 'Point the camera at the receipt QR code', AppLanguage.ru: 'Наведите камеру на QR-код чека'},
    'req.fiscalTooLong': {AppLanguage.az: 'Fiskal ID çox uzundur. QR kodu yenidən oxudun.', AppLanguage.en: 'The fiscal ID is too long. Scan the QR code again.', AppLanguage.ru: 'Фискальный ID слишком длинный. Отсканируйте QR-код снова.'},
    'req.invalidTotal': {AppLanguage.az: 'Yekun məbləği düzgün yazın.', AppLanguage.en: 'Enter a correct total amount.', AppLanguage.ru: 'Введите правильную итоговую сумму.'},
    'req.notInQr': {AppLanguage.az: 'QR-də yoxdur', AppLanguage.en: 'Not in the QR', AppLanguage.ru: 'Нет в QR'},
    'req.note': {AppLanguage.az: 'Qeyd (istəyə bağlı)', AppLanguage.en: 'Note (optional)', AppLanguage.ru: 'Примечание (необязательно)'},
    'req.paymentNote': {AppLanguage.az: 'Ödəniş tətbiqdən kənarda aparılır. Sahib təsdiqlədikdən sonra məbləği alıb "Aldım" düyməsini basın.', AppLanguage.en: 'Payment happens outside the app. After the owner confirms, receive the amount and tap "Received".', AppLanguage.ru: 'Оплата происходит вне приложения. После подтверждения владельцем получите сумму и нажмите «Получил».'},
    'req.qrNotRead': {AppLanguage.az: 'QR kod oxunmayıb.', AppLanguage.en: 'The QR code was not read.', AppLanguage.ru: 'QR-код не считан.'},
    'req.qrNote': {AppLanguage.az: 'Çek məlumatları avtomatik oxundu. Şəkli çəkib göndərin — sorğu mağaza sahibinin "Çek" bölməsinə düşəcək.', AppLanguage.en: 'Receipt data was read automatically. Take a photo and send it — the request will go to the store owner\'s "Receipts" section.', AppLanguage.ru: 'Данные чека считаны автоматически. Сделайте фото и отправьте — запрос попадёт в раздел «Чеки» владельца магазина.'},
    'req.qrReceipt': {AppLanguage.az: 'QR-dən oxunan çek', AppLanguage.en: 'Receipt read from the QR', AppLanguage.ru: 'Чек, считанный из QR'},
    'req.retakeShot': {AppLanguage.az: 'Şəkli yenidən çək', AppLanguage.en: 'Retake the photo', AppLanguage.ru: 'Переснять фото'},
    'req.scanQrFirst': {AppLanguage.az: 'Əvvəlcə çekin QR kodunu oxudun.', AppLanguage.en: 'Scan the receipt QR code first.', AppLanguage.ru: 'Сначала отсканируйте QR-код чека.'},
    'req.sent': {AppLanguage.az: 'Sorğu {store} mağazasına göndərildi.', AppLanguage.en: 'The request was sent to the store {store}.', AppLanguage.ru: 'Запрос отправлен в магазин {store}.'},
    'req.step1': {AppLanguage.az: '1. Çekin QR kodunu oxudun', AppLanguage.en: '1. Scan the receipt QR code', AppLanguage.ru: '1. Отсканируйте QR-код чека'},
    'req.step2': {AppLanguage.az: '2. Çekin şəklini çəkin', AppLanguage.en: '2. Take a photo of the receipt', AppLanguage.ru: '2. Сфотографируйте чек'},
    'req.step3': {AppLanguage.az: '3. Yekun məbləğ', AppLanguage.en: '3. Total amount', AppLanguage.ru: '3. Итоговая сумма'},
    'req.subtitle': {AppLanguage.az: 'Sorğu bu mağazanın sahibinə göndərilir.', AppLanguage.en: 'The request is sent to this store\'s owner.', AppLanguage.ru: 'Запрос отправляется владельцу этого магазина.'},
    'req.takePhoto': {AppLanguage.az: 'Çekin şəklini çəkin.', AppLanguage.en: 'Take a photo of the receipt.', AppLanguage.ru: 'Сделайте фото чека.'},
    'req.takeShot': {AppLanguage.az: 'Şəkil çək', AppLanguage.en: 'Take a photo', AppLanguage.ru: 'Сделать фото'},
    'req.title': {AppLanguage.az: 'Çek sorğusu', AppLanguage.en: 'Receipt request', AppLanguage.ru: 'Запрос чека'},
    'reqStatus.pending': {AppLanguage.az: 'Gözləyir', AppLanguage.en: 'Pending', AppLanguage.ru: 'Ожидает'},
    'reqStatus.approved': {AppLanguage.az: 'Təsdiqləndi', AppLanguage.en: 'Approved', AppLanguage.ru: 'Подтверждено'},
    'reqStatus.rejected': {AppLanguage.az: 'Rədd edildi', AppLanguage.en: 'Rejected', AppLanguage.ru: 'Отклонено'},
    'reqStatus.paid': {AppLanguage.az: 'Ödənildi', AppLanguage.en: 'Paid', AppLanguage.ru: 'Оплачено'},
    'reqStatus.completed': {AppLanguage.az: 'Tamamlandı', AppLanguage.en: 'Completed', AppLanguage.ru: 'Завершено'},
    'reqStatus.overdue': {AppLanguage.az: 'Gecikir', AppLanguage.en: 'Overdue', AppLanguage.ru: 'Просрочено'},
    'requests.completed': {AppLanguage.az: 'Sorğu tamamlandı.', AppLanguage.en: 'The request was completed.', AppLanguage.ru: 'Запрос завершён.'},
    'requests.dueDate': {AppLanguage.az: 'Ödəniş tarixi: {date}', AppLanguage.en: 'Payment date: {date}', AppLanguage.ru: 'Дата оплаты: {date}'},
    'requests.emptyMine': {AppLanguage.az: 'Hələ çek sorğusu yoxdur.\nXəritədə mağazanı açıb "Tələb et" düyməsini basın.', AppLanguage.en: 'No receipt requests yet.\nOpen a store on the map and tap "Request".', AppLanguage.ru: 'Запросов чеков пока нет.\nОткройте магазин на карте и нажмите «Запросить».'},
    'requests.mine': {AppLanguage.az: 'Çek sorğularım', AppLanguage.en: 'My receipt requests', AppLanguage.ru: 'Мои запросы чеков'},
    'requests.mineCount': {AppLanguage.az: 'Çek sorğularım ({count})', AppLanguage.en: 'My receipt requests ({count})', AppLanguage.ru: 'Мои запросы чеков ({count})'},
    'requests.noneActive': {AppLanguage.az: 'Aktiv çek sorğusu yoxdur.', AppLanguage.en: 'No active receipt requests.', AppLanguage.ru: 'Активных запросов чеков нет.'},
    'requests.overdue': {AppLanguage.az: 'Ödəniş gecikir.', AppLanguage.en: 'Payment is overdue.', AppLanguage.ru: 'Оплата просрочена.'},
    'requests.reason': {AppLanguage.az: 'Səbəb: {reason}', AppLanguage.en: 'Reason: {reason}', AppLanguage.ru: 'Причина: {reason}'},
    'requests.received': {AppLanguage.az: 'Aldım', AppLanguage.en: 'Received', AppLanguage.ru: 'Получил'},
    'role.admin': {AppLanguage.az: 'Admin', AppLanguage.en: 'Admin', AppLanguage.ru: 'Админ'},
    'role.business': {AppLanguage.az: 'Mağaza sahibi', AppLanguage.en: 'Store owner', AppLanguage.ru: 'Владелец магазина'},
    'route.badResponse': {AppLanguage.az: 'Marşrut serveri gözlənilməz cavab verdi.', AppLanguage.en: 'The route server returned an unexpected response.', AppLanguage.ru: 'Сервер маршрутов вернул неожиданный ответ.'},
    'route.failed': {AppLanguage.az: 'Yol xətti alınmadı ({code}).', AppLanguage.en: 'Could not get the route ({code}).', AppLanguage.ru: 'Не удалось получить маршрут ({code}).'},
    'route.hoursMinutes': {AppLanguage.az: '{h} saat {m} dəq', AppLanguage.en: '{h} h {m} min', AppLanguage.ru: '{h} ч {m} мин'},
    'route.minutes': {AppLanguage.az: '{n} dəq', AppLanguage.en: '{n} min', AppLanguage.ru: '{n} мин'},
    'route.noServer': {AppLanguage.az: 'Marşrut serverinə qoşulmaq alınmadı. İnterneti yoxlayın.', AppLanguage.en: 'Could not connect to the route server. Check your internet.', AppLanguage.ru: 'Не удалось подключиться к серверу маршрутов. Проверьте интернет.'},
    'route.notFound': {AppLanguage.az: 'Bu məkan üçün yol tapılmadı.', AppLanguage.en: 'No route was found for this place.', AppLanguage.ru: 'Маршрут для этого места не найден.'},
    'settings.pinSize': {AppLanguage.az: 'Mağaza stikerlərinin ölçüsü', AppLanguage.en: 'Store sticker size', AppLanguage.ru: 'Размер стикеров магазинов'},
    'settings.pinSizeBigger': {AppLanguage.az: 'Mağaza stikerləri xəritənin öz ikonlarından {amount}% böyükdür.', AppLanguage.en: 'Store stickers are {amount}% bigger than the map’s own icons.', AppLanguage.ru: 'Стикеры магазинов на {amount}% больше собственных иконок карты.'},
    'settings.pinSizeSame': {AppLanguage.az: 'Mağaza stikerləri xəritənin öz ikonları ilə eynidir.', AppLanguage.en: 'Store stickers are the same size as the map’s own icons.', AppLanguage.ru: 'Стикеры магазинов такого же размера, как собственные иконки карты.'},
    'settings.pinSizeSmaller': {AppLanguage.az: 'Mağaza stikerləri xəritənin öz ikonlarından {amount}% kiçikdir.', AppLanguage.en: 'Store stickers are {amount}% smaller than the map’s own icons.', AppLanguage.ru: 'Стикеры магазинов на {amount}% меньше собственных иконок карты.'},
    'settings.requestSent': {AppLanguage.az: 'Sorğu adminə göndərildi.', AppLanguage.en: 'The request was sent to the admin.', AppLanguage.ru: 'Запрос отправлен администратору.'},
    'settings.storeAllowed': {AppLanguage.az: 'Əlavə mağaza üçün icazəniz var. Mağaza panelindən yeni mağaza əlavə edin.', AppLanguage.en: 'You have permission for an additional store. Add a new store from the store panel.', AppLanguage.ru: 'У вас есть разрешение на дополнительный магазин. Добавьте новый магазин в панели магазина.'},
    'settings.storeAsk': {AppLanguage.az: 'Əlavə mağaza üçün adminə müraciət et', AppLanguage.en: 'Ask the admin for an additional store', AppLanguage.ru: 'Запросить у администратора дополнительный магазин'},
    'settings.storeCount': {AppLanguage.az: 'Mağazalarınız: {count}. İcazə verilən mağaza sayı: {slots}.', AppLanguage.en: 'Your stores: {count}. Allowed stores: {slots}.', AppLanguage.ru: 'Ваши магазины: {count}. Разрешено магазинов: {slots}.'},
    'settings.storeFirst': {AppLanguage.az: 'Əvvəlcə ilk mağazanızı yaradın.', AppLanguage.en: 'Create your first store first.', AppLanguage.ru: 'Сначала создайте первый магазин.'},
    'settings.storePending': {AppLanguage.az: 'Sorğunuz admin tərəfindən yoxlanılır.', AppLanguage.en: 'Your request is being reviewed by the admin.', AppLanguage.ru: 'Ваш запрос проверяется администратором.'},
    'settings.storePermission': {AppLanguage.az: 'Mağaza icazəsi', AppLanguage.en: 'Store permission', AppLanguage.ru: 'Разрешение на магазин'},
    'settings.storeRule': {AppLanguage.az: 'Hər mağaza sahibi 1 mağaza yarada bilər. Əlavə mağaza üçün adminə müraciət edin.', AppLanguage.en: 'Each store owner can create 1 store. Ask the admin for an additional store.', AppLanguage.ru: 'Каждый владелец может создать 1 магазин. Для дополнительного магазина обратитесь к администратору.'},
    'sheet.commissionNotSet': {AppLanguage.az: 'Komissiya təyin olunmayıb', AppLanguage.en: 'Commission not set', AppLanguage.ru: 'Комиссия не назначена'},
    'sheet.commissionPercent': {AppLanguage.az: 'Komissiya: {value}%', AppLanguage.en: 'Commission: {value}%', AppLanguage.ru: 'Комиссия: {value}%'},
    'sheet.commissionValue': {AppLanguage.az: 'Komissiya: {value} AZN', AppLanguage.en: 'Commission: {value} AZN', AppLanguage.ru: 'Комиссия: {value} AZN'},
    'stores.activate': {AppLanguage.az: 'Aktiv et', AppLanguage.en: 'Activate', AppLanguage.ru: 'Активировать'},
    'stores.activeDone': {AppLanguage.az: 'Mağaza aktivdir.', AppLanguage.en: 'The store is active.', AppLanguage.ru: 'Магазин активен.'},
    'stores.add': {AppLanguage.az: 'Əlavə et', AppLanguage.en: 'Add', AppLanguage.ru: 'Добавить'},
    'stores.deleteConfirm': {AppLanguage.az: '{name} silinsin? Mağaza və məhsulları istifadəçilərə görünməyəcək.', AppLanguage.en: 'Delete {name}? The store and its products will not be visible to users.', AppLanguage.ru: 'Удалить {name}? Магазин и его товары не будут видны пользователям.'},
    'stores.deleteProduct': {AppLanguage.az: 'Məhsulu sil', AppLanguage.en: 'Delete the product', AppLanguage.ru: 'Удалить товар'},
    'stores.deleteProductConfirm': {AppLanguage.az: '{name} məhsulu silinsin?', AppLanguage.en: 'Delete the product {name}?', AppLanguage.ru: 'Удалить товар {name}?'},
    'stores.deletedNote': {AppLanguage.az: 'Bu mağaza silinib. Məhsulları dəyişmək üçün əvvəl onu yenidən aktiv edin.', AppLanguage.en: 'This store is deleted. To change its products, activate it again first.', AppLanguage.ru: 'Этот магазин удалён. Чтобы изменить товары, сначала активируйте его снова.'},
    'stores.edit': {AppLanguage.az: 'Redaktə et', AppLanguage.en: 'Edit', AppLanguage.ru: 'Редактировать'},
    'stores.editProduct': {AppLanguage.az: 'Məhsulu redaktə et', AppLanguage.en: 'Edit the product', AppLanguage.ru: 'Редактировать товар'},
    'stores.empty': {AppLanguage.az: 'Mağaza yoxdur.', AppLanguage.en: 'No stores.', AppLanguage.ru: 'Магазинов нет.'},
    'stores.freeze': {AppLanguage.az: 'Dondur', AppLanguage.en: 'Freeze', AppLanguage.ru: 'Заморозить'},
    'stores.frozenDone': {AppLanguage.az: 'Mağaza donduruldu. İstifadəçilər onu görmür.', AppLanguage.en: 'The store is frozen. Users do not see it.', AppLanguage.ru: 'Магазин заморожен. Пользователи его не видят.'},
    'stores.info': {AppLanguage.az: 'Məlumat', AppLanguage.en: 'Description', AppLanguage.ru: 'Описание'},
    'stores.noProducts': {AppLanguage.az: 'Mağazanın məhsulu yoxdur.', AppLanguage.en: 'The store has no products.', AppLanguage.ru: 'У магазина нет товаров.'},
    'stores.notFound': {AppLanguage.az: 'Mağaza tapılmadı.', AppLanguage.en: 'No store found.', AppLanguage.ru: 'Магазин не найден.'},
    'stores.photoUpdated': {AppLanguage.az: 'Mağaza şəkli yeniləndi.', AppLanguage.en: 'The store photo was updated.', AppLanguage.ru: 'Фото магазина обновлено.'},
    'stores.priceInvalid': {AppLanguage.az: 'Qiymət düzgün deyil.', AppLanguage.en: 'The price is not correct.', AppLanguage.ru: 'Цена указана неверно.'},
    'stores.productAdded': {AppLanguage.az: 'Məhsul əlavə olundu.', AppLanguage.en: 'The product was added.', AppLanguage.ru: 'Товар добавлен.'},
    'stores.productCount': {AppLanguage.az: '{count} məhsul', AppLanguage.en: '{count} products', AppLanguage.ru: 'Товаров: {count}'},
    'stores.productDeleted': {AppLanguage.az: 'Məhsul silindi.', AppLanguage.en: 'The product was deleted.', AppLanguage.ru: 'Товар удалён.'},
    'stores.productNameRequired': {AppLanguage.az: 'Məhsulun adını yazın.', AppLanguage.en: 'Enter the product name.', AppLanguage.ru: 'Введите название товара.'},
    'stores.productsCount': {AppLanguage.az: 'Məhsullar ({count})', AppLanguage.en: 'Products ({count})', AppLanguage.ru: 'Товары ({count})'},
    'stores.productUpdated': {AppLanguage.az: 'Məhsul yeniləndi.', AppLanguage.en: 'The product was updated.', AppLanguage.ru: 'Товар обновлён.'},
    'stores.searchHint': {AppLanguage.az: 'Mağaza adı və ya ünvan ilə axtar', AppLanguage.en: 'Search by store name or address', AppLanguage.ru: 'Поиск по названию или адресу магазина'},
    'users.activate': {AppLanguage.az: 'Hesabı aktiv et', AppLanguage.en: 'Activate the account', AppLanguage.ru: 'Активировать аккаунт'},
    'users.activated': {AppLanguage.az: '{name} yenidən aktivdir.', AppLanguage.en: '{name} is active again.', AppLanguage.ru: '{name} снова активен.'},
    'users.avatar': {AppLanguage.az: 'Profil şəkli', AppLanguage.en: 'Profile photo', AppLanguage.ru: 'Фото профиля'},
    'users.avatarDelete': {AppLanguage.az: 'Şəkli sil', AppLanguage.en: 'Delete the photo', AppLanguage.ru: 'Удалить фото'},
    'users.avatarDeleted': {AppLanguage.az: 'Şəkil silindi.', AppLanguage.en: 'The photo was deleted.', AppLanguage.ru: 'Фото удалено.'},
    'users.avatarUpdated': {AppLanguage.az: 'Şəkil yeniləndi.', AppLanguage.en: 'The photo was updated.', AppLanguage.ru: 'Фото обновлено.'},
    'users.clear': {AppLanguage.az: 'Təmizlə', AppLanguage.en: 'Clear', AppLanguage.ru: 'Очистить'},
    'users.deleteAccount': {AppLanguage.az: 'Hesabı sil', AppLanguage.en: 'Delete the account', AppLanguage.ru: 'Удалить аккаунт'},
    'users.deleteAccountConfirm': {AppLanguage.az: '{name} hesabı silinsin? İstifadəçi tətbiqə daxil ola bilməyəcək və məlumatları görünməyəcək.', AppLanguage.en: 'Delete the account {name}? The user will not be able to sign in and their data will not be shown.', AppLanguage.ru: 'Удалить аккаунт {name}? Пользователь не сможет войти, а его данные не будут видны.'},
    'users.deleted': {AppLanguage.az: '{name} hesabı silindi.', AppLanguage.en: 'The account {name} was deleted.', AppLanguage.ru: 'Аккаунт {name} удалён.'},
    'users.details': {AppLanguage.az: 'Məlumatlara bax', AppLanguage.en: 'View details', AppLanguage.ru: 'Посмотреть данные'},
    'users.empty': {AppLanguage.az: 'İstifadəçi yoxdur.', AppLanguage.en: 'No users.', AppLanguage.ru: 'Пользователей нет.'},
    'users.freeze': {AppLanguage.az: 'Hesabı dondur', AppLanguage.en: 'Freeze the account', AppLanguage.ru: 'Заморозить аккаунт'},
    'users.frozen': {AppLanguage.az: '{name} donduruldu.', AppLanguage.en: '{name} was frozen.', AppLanguage.ru: '{name} заморожен.'},
    'users.noName': {AppLanguage.az: 'Adsız istifadəçi', AppLanguage.en: 'Unnamed user', AppLanguage.ru: 'Пользователь без имени'},
    'users.notFound': {AppLanguage.az: 'İstifadəçi tapılmadı.', AppLanguage.en: 'No user found.', AppLanguage.ru: 'Пользователь не найден.'},
    'users.role': {AppLanguage.az: 'Rol', AppLanguage.en: 'Role', AppLanguage.ru: 'Роль'},
    'users.searchHint': {AppLanguage.az: 'Ad, e-poçt, telefon və ya kod ilə axtar', AppLanguage.en: 'Search by name, email, phone or code', AppLanguage.ru: 'Поиск по имени, почте, телефону или коду'},
    'users.statusActive': {AppLanguage.az: 'Aktiv', AppLanguage.en: 'Active', AppLanguage.ru: 'Активен'},
    'users.statusDeleted': {AppLanguage.az: 'Silinib', AppLanguage.en: 'Deleted', AppLanguage.ru: 'Удалён'},
    'users.statusFrozen': {AppLanguage.az: 'Dondurulub', AppLanguage.en: 'Frozen', AppLanguage.ru: 'Заморожен'},
    'users.validity': {AppLanguage.az: 'Etibarlılıq', AppLanguage.en: 'Validity', AppLanguage.ru: 'Срок действия'},
    'users.verification': {AppLanguage.az: 'Təsdiq', AppLanguage.en: 'Verification', AppLanguage.ru: 'Подтверждение'},
    'biz.myStore': {AppLanguage.az: 'Mağazam', AppLanguage.en: 'My store', AppLanguage.ru: 'Мой магазин'},
    'biz.selectStore': {AppLanguage.az: 'Hansı mağazaya baxmaq istəyirsiniz?', AppLanguage.en: 'Which store would you like to manage?', AppLanguage.ru: 'Каким магазином управлять?'},
    'biz.noOwnedStores': {AppLanguage.az: 'Hələ sizə aid mağaza yoxdur.', AppLanguage.en: 'You do not have any stores yet.', AppLanguage.ru: 'У вас пока нет магазинов.'},
    'biz.noOwnedStoresHint': {AppLanguage.az: 'Yeni mağaza əlavə etmək üçün Çek bölməsindən istifadə edin.', AppLanguage.en: 'Use the Receipts section to add a new store.', AppLanguage.ru: 'Используйте раздел чеков, чтобы добавить магазин.'},
    'biz.storeType': {AppLanguage.az: 'Növ', AppLanguage.en: 'Type', AppLanguage.ru: 'Тип'},
    'verify.pending': {AppLanguage.az: 'Təsdiq gözləyir', AppLanguage.en: 'Pending approval', AppLanguage.ru: 'Ожидает подтверждения'},
    'receipts.pendingRequests': {AppLanguage.az: 'Cavab gözləyən çek sorğuları', AppLanguage.en: 'Receipt requests awaiting a reply', AppLanguage.ru: 'Запросы чеков, ожидающие ответа'},
    'receipts.answeredRequests': {AppLanguage.az: 'Cavalandırılmış çek sorğuları', AppLanguage.en: 'Answered receipt requests', AppLanguage.ru: 'Отвеченные запросы чеков'},
    'receipts.history': {AppLanguage.az: 'Çek tarixçəsi', AppLanguage.en: 'Receipt history', AppLanguage.ru: 'История чеков'},
    'receipts.historyTitle': {AppLanguage.az: 'Çek tarixçəsi', AppLanguage.en: 'Receipt history', AppLanguage.ru: 'История чеков'},
    'receipts.historyEmpty': {AppLanguage.az: 'Keçmiş çek sorğusu yoxdur.', AppLanguage.en: 'No past receipt requests.', AppLanguage.ru: 'Прошлых запросов чеков нет.'},
    'receipts.quickApproved': {AppLanguage.az: 'Təsdiqlənmiş', AppLanguage.en: 'Approved', AppLanguage.ru: 'Подтверждённые'},
    'receipts.quickRejected': {AppLanguage.az: 'Rədd edilmiş', AppLanguage.en: 'Rejected', AppLanguage.ru: 'Отклонённые'},
    'receipts.searchEmpty': {AppLanguage.az: 'Uyğun nəticə yoxdur.', AppLanguage.en: 'No matches.', AppLanguage.ru: 'Нет совпадений.'},
    'biz.transferTitle': {AppLanguage.az: 'Pul köçürməsi', AppLanguage.en: 'Money transfer', AppLanguage.ru: 'Денежный перевод'},
    'biz.transferRecipient': {AppLanguage.az: 'Alan hesab (çeki göndərən)', AppLanguage.en: 'Recipient account (receipt sender)', AppLanguage.ru: 'Счёт получателя (отправитель чека)'},
    'biz.transferAmount': {AppLanguage.az: 'Köçürülən məbləğ', AppLanguage.en: 'Transfer amount', AppLanguage.ru: 'Сумма перевода'},
    'biz.transferNote': {AppLanguage.az: 'Köçürmə yalnız çeki göndərən hesaba edilir. Köçürməni tamamlamasanız, çek təsdiqlənmir və sorğularda qalır.', AppLanguage.en: 'The transfer goes only to the account that sent the receipt. If you do not complete the transfer, the receipt is not approved and stays in requests.', AppLanguage.ru: 'Перевод выполняется только на счёт, отправивший чек. Если не завершить перевод, чек не будет подтверждён и останется в запросах.'},
    'biz.transferConfirm': {AppLanguage.az: 'Köçürməni təsdiqlə', AppLanguage.en: 'Confirm the transfer', AppLanguage.ru: 'Подтвердить перевод'},
    'biz.transferDone': {AppLanguage.az: 'Köçürmə edildi. Çek təsdiqləndi.', AppLanguage.en: 'Transfer done. The receipt was approved.', AppLanguage.ru: 'Перевод выполнен. Чек подтверждён.'},
    'biz.rejectNote': {AppLanguage.az: 'Qeyd (istəyə bağlı)', AppLanguage.en: 'Note (optional)', AppLanguage.ru: 'Примечание (необязательно)'},
    'biz.rejectDefault': {AppLanguage.az: 'Rədd edildi', AppLanguage.en: 'Rejected', AppLanguage.ru: 'Отклонено'},
  };
}
