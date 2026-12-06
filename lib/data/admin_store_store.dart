import 'package:flutter/foundation.dart';

import '../models/business.dart';

/// Admin hesabı ilə əlavə edilən mağazalar.
///
/// Backend hələ olmadığı üçün bu mağazalar yalnız yaddaşda saxlanılır:
/// tətbiq bağlananda silinir, serverə göndərilmir.
class AdminStores {
  AdminStores._();

  static final ValueNotifier<List<Business>> added =
      ValueNotifier<List<Business>>(const <Business>[]);

  static void add(Business business) {
    added.value = List<Business>.unmodifiable(<Business>[
      ...added.value,
      business,
    ]);
  }

  static void clear() => added.value = const <Business>[];
}
