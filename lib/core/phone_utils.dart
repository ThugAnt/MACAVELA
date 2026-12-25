/// Telefon nömrəsini beynəlxalq E.164 formatına gətirir.
///
/// Dəstəklənən nümunələr:
/// - `0501234567` → `+994501234567`
/// - `501234567` → `+994501234567`
/// - `994501234567` → `+994501234567`
/// - `+994 50 123 45 67` → `+994501234567`
/// - Başqa ölkə nömrələri yalnız `+` ilə (`+905...`).
///
/// Uyğun olmayan dəyər üçün `null` qaytarır.
String? normalizePhoneE164(String input) {
  var s = input.trim().replaceAll(RegExp(r'[\s\-().]'), '');
  if (s.isEmpty) return null;
  if (s.startsWith('00')) s = '+${s.substring(2)}';

  if (s.startsWith('+')) {
    final digits = s.substring(1);
    if (!RegExp(r'^[1-9][0-9]{7,14}$').hasMatch(digits)) return null;
    // Azərbaycan nömrəsi +994 + 9 rəqəm olmalıdır.
    if (digits.startsWith('994') && digits.length != 12) return null;
    return '+$digits';
  }

  final digits = s.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 10 && digits.startsWith('0')) {
    return '+994${digits.substring(1)}';
  }
  if (digits.length == 9) return '+994$digits';
  if (digits.length == 12 && digits.startsWith('994')) return '+$digits';
  return null;
}

/// +994 mobil nömrəsini oxunaqlı formada göstərir: `+994 50 123 45 67`.
String formatPhoneE164(String e164) {
  if (!e164.startsWith('+994')) return e164;
  final digits = e164.substring(1);
  if (digits.length != 12) return e164;
  return '+994 ${digits.substring(3, 5)} '
      '${digits.substring(5, 8)} ${digits.substring(8, 10)} '
      '${digits.substring(10, 12)}';
}
