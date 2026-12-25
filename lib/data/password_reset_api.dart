import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/email_utils.dart';
import '../core/recovery_link_utils.dart';

/// E-poçtla parol bərpası əməliyyatının nəticəsi.
class PasswordResetResponse {
  const PasswordResetResponse({required this.ok, this.message});

  final bool ok;
  final String? message;
}

/// E-poçtla parol bərpası: bərpa linki → yeni parol.
///
/// Link Supabase Auth-un «Reset Password» məktubu ilə göndərilir və
/// `macavela://reset-password` ünvanına qayıdır. Linklə açılan sessiya
/// yalnız yeni parolu təyin etmək üçün istifadə olunur; link və parol
/// loglanmır.
class PasswordResetApi {
  PasswordResetApi._();

  static SupabaseClient get _db => Supabase.instance.client;

  /// Parolun minimum uzunluğu (Supabase Auth ilə eyni).
  static const int minPasswordLength = 6;

  /// E-poçta bərpa linki göndərir.
  ///
  /// Cavab ümumidir: e-poçtun hesabda olub-olmadığı açıqlanmır.
  static Future<PasswordResetResponse> sendLink(String email) async {
    final clean = email.trim();
    if (!isValidEmail(clean)) {
      return const PasswordResetResponse(
        ok: false,
        message: 'Düzgün e-poçt ünvanı yazın.',
      );
    }
    try {
      await _db.auth.resetPasswordForEmail(
        clean,
        redirectTo: passwordResetRedirect,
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

  /// Bərpa linkindən sessiya açır.
  ///
  /// Link xəta ilə gəlibsə (vaxtı bitib, istifadə olunub), sessiya açılmır.
  static Future<PasswordResetResponse> completeLink(Uri uri) async {
    final linkError = recoveryLinkError(uri);
    if (linkError != null) {
      return PasswordResetResponse(ok: false, message: linkError);
    }
    try {
      await _db.auth.getSessionFromUrl(uri);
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

  /// Yeni parolu təyin edir. Yalnız linklə açılmış sessiya ilə işləyir.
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
    if (m.contains('expired') ||
        m.contains('otp_expired') ||
        m.contains('access_denied')) {
      return 'Linkin vaxtı bitib. Yeni link istəyin.';
    }
    if (m.contains('code verifier') ||
        m.contains('code exchange') ||
        m.contains('pkce')) {
      return 'Link bu cihazda açılmadı. Linki istədiyiniz cihazda yenidən istəyin.';
    }
    if (m.contains('logged in') ||
        m.contains('session') ||
        m.contains('jwt')) {
      return 'Sessiya bitib. Yeni link istəyin.';
    }
    if (m.contains('token') || m.contains('invalid')) {
      return 'Link etibarsızdır və ya artıq istifadə olunub.';
    }
    if (m.contains('password')) {
      return 'Parol ən azı 6 simvol olmalıdır.';
    }
    if (m.contains('email')) {
      return 'Düzgün e-poçt ünvanı yazın.';
    }
    return 'Əməliyyat alınmadı. Yenidən cəhd edin.';
  }
}
