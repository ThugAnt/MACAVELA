import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/prefs.dart';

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

  /// Cari istifadəçi: admin sessiyasında nümunə admin profili.
  static GuideProfile get current =>
      ApiClient.instance.isAdmin ? admin : guide;

  static const GuideProfile admin = GuideProfile(
    fullName: 'Administrator',
    phone: '+994 12 000 00 00',
    email: 'admin@macavela.az',
    birthYear: 1990,
    fin: 'ADMIN001',
    idNumber: 'MAC-A-0001',
    experienceSince: 2020,
    languages: ['Azərbaycan', 'İngilis', 'Rus'],
    cardNumber: '1234567890123456',
  );

  static const GuideProfile guide = GuideProfile(
    fullName: 'Aysel Məmmədova',
    phone: '+994 50 246 81 35',
    email: 'aysel.mammadova@macavela.az',
    birthYear: 1994,
    fin: '5KM8A7Q',
    idNumber: 'BG-2024-1187',
    experienceSince: 2019,
    languages: ['Azərbaycan', 'İngilis', 'Rus', 'Türk'],
    cardNumber: '4169738455201174',
  );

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
