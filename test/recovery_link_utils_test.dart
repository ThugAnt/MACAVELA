import 'package:flutter_test/flutter_test.dart';
import 'package:macavela/core/recovery_link_utils.dart';

void main() {
  test('bərpa linki tanınır', () {
    expect(
      isPasswordResetLink(Uri.parse('macavela://reset-password?code=abc')),
      isTrue,
    );
    expect(
      isPasswordResetLink(
        Uri.parse('macavela://reset-password#access_token=x&type=recovery'),
      ),
      isTrue,
    );
    expect(isPasswordResetLink(Uri.parse('https://macavela.az/reset')), isFalse);
    expect(isPasswordResetLink(Uri.parse('macavela://other')), isFalse);
  });

  test('link xətası Azərbaycanca qaytarılır', () {
    expect(
      recoveryLinkError(Uri.parse('macavela://reset-password?code=abc')),
      isNull,
    );
    expect(
      recoveryLinkError(
        Uri.parse(
          'macavela://reset-password#error=access_denied'
          '&error_code=otp_expired&error_description=Email+link+is+invalid',
        ),
      ),
      'Linkin vaxtı bitib. Yeni link istəyin.',
    );
    expect(
      recoveryLinkError(
        Uri.parse('macavela://reset-password?error=access_denied'),
      ),
      'Link etibarsızdır və ya artıq istifadə olunub.',
    );
  });

  test('parametrlər sorğu və fraqmentdən oxunur', () {
    final p = recoveryLinkParams(
      Uri.parse('macavela://reset-password?code=1#type=recovery'),
    );
    expect(p['code'], '1');
    expect(p['type'], 'recovery');
  });
}
