import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/email_utils.dart';

/// E-poçtla parol bərpası əməliyyatının nəticəsi.
class PasswordResetResponse {
  const PasswordResetResponse({required this.ok, this.message});

  final bool ok;
  final String? message;
}

/// E-poçtla parol bərpası: 6 rəqəmli kod → yeni parol.
///
/// Kod Supabase Auth-un «Reset Password» məktubu ilə göndərilir
/// (`{{ .Token }}`). Bütün yoxlamalar və limitlər Supabase Auth tərəfindədir;
/// kod və parol loglanmır.
class PasswordResetApi {
  PasswordResetApi._();

  static SupabaseClient get _db => Supabase.instance.client;

  /// Parolun minimum uzunluğu (Supabase Auth ilə eyni).
  static const int minPasswordLength = 6;

  /// E-poçta 6 rəqəmli bərpa kodu göndərir.
  ///
  /// Cavab ümumidir: e-poçtun hesabda olub-olmadığı açıqlanmır.
  static Future<PasswordResetResponse> sendCode(String email) async {
    final clean = email.trim();
    if (!isValidEmail(clean)) {
      return const PasswordResetResponse(
        ok: false,
        message: 'Düzgün e-poçt ünvanı yazın.',
      );
    }
    try {
      await _db.auth.resetPasswordForEmail(clean);
      return const PasswordResetResponse(ok: true);
    } on AuthException catch (e) {
      return PasswordResetResponse(ok: false, message: _authMessage(e));
    } catch (_) {
      return const PasswordResetResponse(
        ok: false,
        message: 'Şəbəkə xətası. İnternet bağlantısını yoxlayın.',
      );
    }
  }

  /// E-poçtdakı 6 rəqəmli kodu yoxlayır.
  ///
  /// Uğurlu olarsa Supabase bərpa sessiyası açır; yeni parol yalnız həmin
  /// sessiya ilə təyin olunur.
  static Future<PasswordResetResponse> verifyCode(
    String email,
    String code,
  ) async {
    final clean = email.trim();
    final token = code.replaceAll(RegExp(r'\D'), '');
    if (token.length != 6) {
      return const PasswordResetResponse(
        ok: false,
        message: '6 rəqəmli kodu daxil edin.',
      );
    }
    try {
      await _db.auth.verifyOTP(
        type: OtpType.recovery,
        email: clean,
        token: token,
      );
      return const PasswordResetResponse(ok: true);
    } on AuthException catch (e) {
      return PasswordResetResponse(ok: false, message: _authMessage(e));
    } catch (_) {
      return const PasswordResetResponse(
        ok: false,
        message: 'Şəbəkə xətası. İnternet bağlantısını yoxlayın.',
      );
    }
  }

  /// Yeni parolu təyin edir. Yalnız kod yoxlanandan sonra işləyir.
  static Future<PasswordResetResponse> updatePassword(String password) async {
    if (password.length < minPasswordLength) {
      return const PasswordResetResponse(
        ok: false,
        message: 'Parol ən azı 6 simvol olmalıdır.',
      );
    }
    try {
      await _db.auth.updateUser(UserAttributes(password: password));
      return const PasswordResetResponse(ok: true);
    } on AuthException catch (e) {
      return PasswordResetResponse(ok: false, message: _authMessage(e));
    } catch (_) {
      return const PasswordResetResponse(
        ok: false,
        message: 'Şəbəkə xətası. İnternet bağlantısını yoxlayın.',
      );
    }
  }

  /// Bərpadan imtina edir: bərpa sessiyasını yalnız bu cihazda bağlayır.
  static Future<void> cancel() async {
    try {
      await _db.auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      // Sessiya yoxdursa və ya şəbəkə xətası — nəticə dəyişmir.
    }
  }

  /// Supabase Auth xətalarını Azərbaycanca ümumi mətnlə göstərir.
  static String _authMessage(AuthException e) {
    final m = e.message.toLowerCase();
    if (e.statusCode == '429' ||
        m.contains('rate limit') ||
        m.contains('too many')) {
      return 'Çox tez-tez sorğu. Bir az sonra yenidən cəhd edin.';
    }
    if (m.contains('logged in') ||
        m.contains('session') ||
        m.contains('jwt')) {
      return 'Sessiya bitib. Kodu yenidən göndərin.';
    }
    if (m.contains('expired') ||
        m.contains('token') ||
        m.contains('otp')) {
      return 'Kod yanlışdır və ya vaxtı bitib.';
    }
    if (m.contains('password')) {
      return 'Parol ən azı 6 simvol olmalıdır.';
    }
    if (m.contains('email') && m.contains('invalid')) {
      return 'Düzgün e-poçt ünvanı yazın.';
    }
    return 'Əməliyyat alınmadı. Yenidən cəhd edin.';
  }
}
