import 'package:flutter/foundation.dart';

import '../core/prefs.dart';
import '../models/sb_models.dart';

/// Bələdçinin şəxsi və peşəkar məlumatları (vəsiqə üçün).
class GuideProfile {
  const GuideProfile({
    required this.fullName,
    required this.phone,
    required this.email,
    required this.birthYear,
    required this.fin,
    required this.idNumber,
    required this.experienceSince,
    required this.languages,
    required this.cardNumber,
  });

  final String fullName;
  final String phone;
  final String email;
  final int birthYear;
  final String fin;
  final String idNumber;
  final int experienceSince;
  final List<String> languages;

  /// 16 rəqəmli kart nömrəsi.
  final String cardNumber;

  static GuideProfile _current = const GuideProfile(
    fullName: '',
    phone: '',
    email: '',
    birthYear: 0,
    fin: '',
    idNumber: '',
    experienceSince: 0,
    languages: <String>[],
    cardNumber: '0000000000000000',
  );

  /// Cari istifadəçi: serverdən gələn məlumatla doldurulur (`Api.me()`).
  static GuideProfile get current => _current;

  /// Serverdən gələn profil məlumatını tətbiqə ötürür.
  static void sync(GuideInfo me) {
    _current = GuideProfile(
      fullName: me.fullName.isEmpty ? me.email : me.fullName,
      phone: me.phone,
      email: me.email,
      birthYear: 0,
      fin: '',
      idNumber: me.guideCode,
      experienceSince: 0,
      languages: const <String>[],
      cardNumber: _digitsFrom(me.guideCode.isEmpty ? me.email : me.guideCode),
    );
  }

  /// Hesab kodundan sabit 16 rəqəmli kart nömrəsi düzəldir.
  static String _digitsFrom(String seed) {
    if (seed.isEmpty) return '0000000000000000';
    var hash = 0;
    final buffer = StringBuffer();
    for (var i = 0; i < seed.length; i++) {
      hash = (hash * 31 + seed.codeUnitAt(i)) & 0x7fffffff;
    }
    var value = hash;
    while (buffer.length < 16) {
      value = (value * 1103515245 + 12345) & 0x7fffffff;
      buffer.write((value % 10).toString());
    }
    return buffer.toString();
  }

  int get experienceYears {
    final years = DateTime.now().year - experienceSince;
    return years < 0 ? 0 : years;
  }
}

/// Bələdçi vəsiqəsinin qüvvədə olma müddəti.
///
/// Hər il yanvarın 1-də bələdçinin istəyi ilə bir il əlavə olunur.
class GuideValidity {
  GuideValidity._();

  static const String _key = 'guide_valid_until_v1';

  static final ValueNotifier<DateTime> validUntil =
      ValueNotifier<DateTime>(DateTime(2028, 1, 1));

  static Future<void> load() async {
    final saved = DateTime.tryParse(Prefs.getString(_key) ?? '');
    if (saved != null) validUntil.value = saved;
  }

  static bool get canExtendToday {
    final now = DateTime.now();
    return now.month == 1 && now.day == 1;
  }

  /// Serverdəki etibarlılıq tarixini tətbiqə ötürür.
  static void syncFromServer(DateTime? date) {
    if (date == null) return;
    final current = DateTime(date.year, date.month, date.day);
    if (current == validUntil.value) return;
    validUntil.value = current;
    Prefs.setString(_key, current.toIso8601String());
  }

  /// true -> müddət artırıldı, false -> bu gün icazə yoxdur.
  static bool extendOneYear() {
    if (!canExtendToday) return false;
    final current = validUntil.value;
    final next = DateTime(current.year + 1, current.month, current.day);
    validUntil.value = next;
    Prefs.setString(_key, next.toIso8601String());
    return true;
  }
}

/// "1234567890123456" -> "1234 5678 9012 3456".
String formatCardNumber(String digits) {
  final clean = digits.replaceAll(RegExp(r'\s+'), '');
  final buffer = StringBuffer();
  for (var i = 0; i < clean.length; i++) {
    if (i > 0 && i % 4 == 0) buffer.write(' ');
    buffer.write(clean[i]);
  }
  return buffer.toString();
}

/// "12/28" kimi etibarlılıq tarixi.
String cardExpiry(DateTime date) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(date.month)}/${two(date.year % 100)}';
}
