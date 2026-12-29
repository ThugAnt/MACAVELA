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
    themeMode.value =
        Prefs.getString(_themeKey) == ThemeMode.dark.name
            ? ThemeMode.dark
            : ThemeMode.light;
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
    var text = _values[key]?[language] ?? _values[key]?[AppLanguage.az] ?? key;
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
          'MACAVELA tətbiqi bələdçilərə tərəfdaş mağazalardan qazandıqları komissiyanı izləmək imkanı verir.\n\n1. Tətbiqdə göstərilən balans və çek məlumatları məlumat xarakteri daşıyır; rəsmi hesablaşma serverdə aparılır.\n\n2. Bələdçi hesabı yalnız administrator təsdiqindən sonra aktivləşir. Şəxsi məlumatların qorunması və düzgün istifadəsi istifadəçinin öhdəliyidir.\n\n3. Turistin ödəniş kartı barədə yalnız son 8 rəqəm göstərilir; tam kart məlumatları saxlanılmır.\n\n4. Tətbiqdən istifadə etməklə siz ödəniş, komissiya və məxfilik qaydaları ilə razılaşırsınız.',
      AppLanguage.en:
          'The MACAVELA app lets guides track the commission they earn from partner stores.\n\n1. The balance and receipt data shown in the app are informational; official settlements are handled on the server.\n\n2. A guide account is activated only after administrator approval. Protecting and correctly using personal data is the user’s responsibility.\n\n3. Only the last 8 digits of the tourist’s payment card are shown; full card details are not stored.\n\n4. By using the app you agree to the payment, commission and privacy rules.',
      AppLanguage.ru:
          'Приложение MACAVELA позволяет гидам отслеживать комиссию, полученную от партнёрских магазинов.\n\n1. Баланс и данные чеков в приложении носят информационный характер; официальные расчёты выполняются на сервере.\n\n2. Аккаунт гида активируется только после одобрения администратором. Защита и правильное использование личных данных — обязанность пользователя.\n\n3. Показываются только последние 8 цифр платёжной карты туриста; полные данные карты не хранятся.\n\n4. Используя приложение, вы соглашаетесь с правилами оплаты, комиссии и конфиденциальности.',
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
}
