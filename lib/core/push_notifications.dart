import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Tətbiq bağlı və ya arxa planda olanda FCM bildirişini sistem göstərir.
/// Bu handler yalnız məlumat (data) mesajları üçün lazımdır.
@pragma('vm:entry-point')
Future<void> macavelaBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // Firebase konfiqurasiyası yoxdursa, heç nə etmirik.
  }
}

/// Telefonun yuxarı bildirişi üçün cihaz tokenini serverə yazır.
class PushNotifications {
  PushNotifications._();

  static bool _started = false;

  static SupabaseClient get _db => Supabase.instance.client;

  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Tətbiq açılanda bir dəfə çağırılır. Xəta olsa tətbiq push-suz işləyir.
  static Future<void> init() async {
    if (_started || !_supported) return;
    _started = true;
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(macavelaBackgroundHandler);
      final settings = await FirebaseMessaging.instance.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      // ignore: deprecated_member_use
      FirebaseMessaging.instance.onTokenRefresh.listen((_) {
        register();
      });
      _db.auth.onAuthStateChange.listen((state) {
        if (state.event == AuthChangeEvent.signedIn) register();
      });
      await register();
    } catch (_) {
      // Firebase/google-services.json yoxdursa və ya Play xidmətləri yoxdursa
      // tətbiq push bildirişsiz işləyir.
    }
  }

  /// Cari cihazın tokenini və istifadəçini serverə yazır.
  static Future<void> register() async {
    if (!_supported) return;
    try {
      if (_db.auth.currentUser == null) return;
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;
      await _db.rpc('register_device_token', params: {
        'p_token': token,
        'p_platform': 'android',
      });
    } catch (_) {
      // Token yadda saxlanmadı — növbəti açılışda yenidən cəhd olunur.
    }
  }

  /// Çıxışdan əvvəl cihaz tokenini bu istifadəçidən ayırır.
  static Future<void> unregister() async {
    if (!_supported) return;
    try {
      final uid = _db.auth.currentUser?.id;
      if (uid == null) return;
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;
      await _db
          .from('device_tokens')
          .delete()
          .eq('token', token)
          .eq('user_id', uid);
    } catch (_) {
      // Sessiya bitibsə və ya cədvəl yoxdursa, növbəti girişdə token yenilənir.
    }
  }
}
