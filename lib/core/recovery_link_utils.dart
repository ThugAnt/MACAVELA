/// Parol bərpa linkinin ünvanı (Supabase Redirect URL ilə eyni olmalıdır).
const String passwordResetRedirect = 'macavela://reset-password';

/// Linkin bütün parametrləri: sorğu (`?a=1`) və fraqment (`#a=1`).
Map<String, String> recoveryLinkParams(Uri uri) {
  final out = <String, String>{};
  out.addAll(uri.queryParameters);
  if (uri.fragment.isNotEmpty) {
    out.addAll(Uri.splitQueryString(uri.fragment));
  }
  return out;
}

/// `macavela://reset-password...` linkini tanıyır.
bool isPasswordResetLink(Uri uri) {
  return uri.scheme.toLowerCase() == 'macavela' &&
      uri.host.toLowerCase() == 'reset-password';
}

/// Link xəta ilə gəlibsə, Azərbaycanca mesaj qaytarır; xəta yoxdursa `null`.
String? recoveryLinkError(Uri uri) {
  final p = recoveryLinkParams(uri);
  final error = p['error'];
  final code = p['error_code'];
  final desc = p['error_description'];
  if (error == null && code == null && desc == null) return null;
  final text = '${code ?? ''} ${desc ?? ''} ${error ?? ''}'.toLowerCase();
  if (text.contains('expired') || text.contains('otp_expired')) {
    return 'Linkin vaxtı bitib. Yeni link istəyin.';
  }
  if (text.contains('access_denied') ||
      text.contains('invalid') ||
      text.contains('used')) {
    return 'Link etibarsızdır və ya artıq istifadə olunub.';
  }
  return 'Link açılmadı. Yeni link istəyin.';
}
