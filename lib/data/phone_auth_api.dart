import 'package:supabase_flutter/supabase_flutter.dart';

/// Telefon OTP əməliyyatının nəticəsi.
class PhoneOtpResponse {
  const PhoneOtpResponse({
    required this.ok,
    this.code,
    this.resendAfter = 60,
    this.expiresIn = 300,
  });

  final bool ok;
  final String? code;

  /// Növbəti SMS-i göndərmək üçün gözləmə müddəti (saniyə).
  final int resendAfter;

  /// OTP-nin qüvvədə olma müddəti (saniyə).
  final int expiresIn;

  String get message => phoneAuthMessage(code);
}

/// Uğurlu bərpa nəticəsi: sessiya tokenləri və yalnız öz hesab məlumatı.
class PhoneRecoveryResult {
  const PhoneRecoveryResult({
    required this.ok,
    this.code,
    this.accessToken,
    this.refreshToken,
    this.fullName = '',
    this.role = 'guide',
    this.guideCode = '',
  });

  final bool ok;
  final String? code;
  final String? accessToken;
  final String? refreshToken;
  final String fullName;
  final String role;
  final String guideCode;

  bool get hasSession =>
      ok && (accessToken ?? '').isNotEmpty && (refreshToken ?? '').isNotEmpty;

  String get roleLabel {
    switch (role) {
      case 'business':
        return 'Mağaza sahibi';
      case 'admin':
      case 'super_admin':
        return 'Admin';
      default:
        return 'Bələdçi';
    }
  }

  String get message => phoneAuthMessage(code);
}

/// Telefon OTP mesajlarını Azərbaycan dilində göstərir.
String phoneAuthMessage(String? code) {
  switch (code) {
    case 'rate_limited':
      return 'Çox tez-tez sorğu. Bir az sonra yenidən cəhd edin.';
    case 'invalid_otp':
      return 'Kod yanlışdır. Yenidən yoxlayın.';
    case 'expired':
      return 'Kodun vaxtı bitib. Yeni kod sifariş edin.';
    case 'too_many_attempts':
      return 'Çox sayda səhv cəhd. Yeni kod sifariş edin.';
    case 'already_verified':
      return 'Bu nömrə artıq təsdiqlənib.';
    case 'cannot_send':
      return 'Bu nömrə üçün kod göndərilə bilmədi.';
    case 'sms_failed':
      return 'SMS göndərilə bilmədi. Bir az sonra yenidən cəhd edin.';
    case 'not_verified':
      return 'Telefon nömrəsi təsdiqlənməyib.';
    case 'blocked':
      return 'Hesab bloklanıb. Administratorla əlaqə saxlayın.';
    case 'invalid_phone':
      return 'Düzgün telefon nömrəsi yazın.';
    case 'unauthorized':
      return 'Sessiya bitib. Yenidən daxil olun.';
    case 'server':
      return 'Server xətası. Yenidən cəhd edin.';
    default:
      return 'Telefon xidməti əlçatan deyil. Az sonra yenidən cəhd edin.';
  }
}

/// Real SMS OTP: telefon təsdiqi və hesab kodu bərpası.
///
/// Bütün OTP yoxlamaları və limitlər serverdə (`phone-auth` Edge Function)
/// aparılır. Bu sinif yalnız nəticəni oxuyur; heç bir OTP/kod loglanmır.
class PhoneAuthApi {
  PhoneAuthApi._();

  static SupabaseClient get _db => Supabase.instance.client;

  static Future<Map<String, dynamic>> _call(
    String action,
    String purpose, {
    required String phone,
    String? code,
  }) async {
    try {
      final res = await _db.functions.invoke(
        'phone-auth',
        body: {
          'action': action,
          'purpose': purpose,
          'phone': phone,
          if (code != null) 'code': code,
        },
      );
      final data = res.data;
      if (data is Map) return Map<String, dynamic>.from(data);
      return const {'ok': false, 'code': 'server'};
    } catch (_) {
      return const {'ok': false, 'code': 'unavailable'};
    }
  }

  static PhoneOtpResponse _otpResponse(Map<String, dynamic> data) {
    return PhoneOtpResponse(
      ok: data['ok'] == true,
      code: data['code']?.toString(),
      resendAfter: _asInt(data['resend_after'], 60),
      expiresIn: _asInt(data['expires_in'], 300),
    );
  }

  static int _asInt(Object? value, int fallback) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('${value ?? ''}') ?? fallback;
  }

  /// Daxil olmuş istifadəçi üçün yeni telefon nömrəsinə OTP göndərir.
  static Future<PhoneOtpResponse> startVerification(String phone) async {
    return _otpResponse(
      await _call('start', 'verify', phone: phone),
    );
  }

  /// Daxil olmuş istifadəçinin telefonunu OTP ilə təsdiqləyir.
  static Future<PhoneOtpResponse> verifyVerification(
    String phone,
    String code,
  ) async {
    return _otpResponse(
      await _call('verify', 'verify', phone: phone, code: code),
    );
  }

  /// Bərpa üçün OTP sifariş edir. Cavab həmişə ümumidir.
  static Future<PhoneOtpResponse> startRecovery(String phone) async {
    return _otpResponse(
      await _call('start', 'recover', phone: phone),
    );
  }

  /// Bərpa OTP-sini yoxlayır. Uğurlu olarsa yalnız öz hesab məlumatı qayıdır.
  static Future<PhoneRecoveryResult> verifyRecovery(
    String phone,
    String code,
  ) async {
    final data = await _call('verify', 'recover', phone: phone, code: code);
    if (data['ok'] != true) {
      return PhoneRecoveryResult(
        ok: false,
        code: data['code']?.toString(),
      );
    }
    final account = data['account'];
    final map = account is Map ? account : const <String, dynamic>{};
    return PhoneRecoveryResult(
      ok: true,
      accessToken: data['access_token']?.toString(),
      refreshToken: data['refresh_token']?.toString(),
      fullName: (map['full_name'] ?? '').toString(),
      role: (map['role'] ?? 'guide').toString(),
      guideCode: (map['guide_code'] ?? '').toString(),
    );
  }

  /// Bərpa sessiyasını tətbiqə tətbiq edir (email/parol girişi dəyişmir).
  static Future<void> activateSession(PhoneRecoveryResult result) async {
    await _db.auth.setSession(
      result.refreshToken!,
      accessToken: result.accessToken!,
    );
  }
}
