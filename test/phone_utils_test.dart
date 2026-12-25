import 'package:flutter_test/flutter_test.dart';
import 'package:macavela/core/phone_utils.dart';

void main() {
  test('Azərbaycan nömrələri E.164 formatına çevrilir', () {
    expect(normalizePhoneE164('0501234567'), '+994501234567');
    expect(normalizePhoneE164('501234567'), '+994501234567');
    expect(normalizePhoneE164('994501234567'), '+994501234567');
    expect(normalizePhoneE164('+994 50 123 45 67'), '+994501234567');
    expect(normalizePhoneE164('+994-50-123-45-67'), '+994501234567');
    expect(normalizePhoneE164('00994501234567'), '+994501234567');
  });

  test('Beynəlxalq nömrələr yalnız + ilə qəbul olunur', () {
    expect(normalizePhoneE164('+90 532 123 45 67'), '+905321234567');
    expect(normalizePhoneE164('905321234567'), isNull);
    expect(normalizePhoneE164('+0123456789'), isNull);
    expect(normalizePhoneE164('+99450123'), isNull);
    expect(normalizePhoneE164('abc'), isNull);
    expect(normalizePhoneE164(''), isNull);
  });

  test('formatPhoneE164 oxunaqlı formada göstərir', () {
    expect(formatPhoneE164('+994501234567'), '+994 50 123 45 67');
    expect(formatPhoneE164('+905321234567'), '+905321234567');
  });
}
