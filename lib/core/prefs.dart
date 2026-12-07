import 'package:shared_preferences/shared_preferences.dart';

/// Tətbiqin telefonda qalıcı yaddaşı (shared_preferences).
///
/// `init()` çağırılmazsa və ya yaddaş əlçatmazsa bütün əməliyyatlar
/// sadəcə heç nə etmir — tətbiq yenə də işləyir, sadəcə məlumat
/// bağlanandan sonra qalmır.
class Prefs {
  Prefs._();

  static SharedPreferences? _prefs;

  static bool get ready => _prefs != null;

  static Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {
      _prefs = null;
    }
  }

  static String? getString(String key) {
    try {
      return _prefs?.getString(key);
    } catch (_) {
      return null;
    }
  }

  static Future<void> setString(String key, String value) async {
    try {
      await _prefs?.setString(key, value);
    } catch (_) {
      // Yaddaşa yazıla bilmədi — məlumat yalnız bu sessiyada qalır.
    }
  }

  static bool getBool(String key, {bool fallback = false}) {
    try {
      return _prefs?.getBool(key) ?? fallback;
    } catch (_) {
      return fallback;
    }
  }

  static Future<void> setBool(String key, bool value) async {
    try {
      await _prefs?.setBool(key, value);
    } catch (_) {}
  }

  static Future<void> remove(String key) async {
    try {
      await _prefs?.remove(key);
    } catch (_) {}
  }
}
