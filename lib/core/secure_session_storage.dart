import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase sessiyasını (access/refresh token) Android Keystore ilə
/// şifrələnmiş yaddaşda saxlayır. `shared_preferences` açıq mətn saxlayır.
class SecureLocalStorage extends LocalStorage {
  SecureLocalStorage();

  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async =>
      (await _storage.read(key: supabasePersistSessionKey)) != null;

  @override
  Future<String?> accessToken() =>
      _storage.read(key: supabasePersistSessionKey);

  @override
  Future<void> persistSession(String persistSessionString) => _storage.write(
        key: supabasePersistSessionKey,
        value: persistSessionString,
      );

  @override
  Future<void> removePersistedSession() =>
      _storage.delete(key: supabasePersistSessionKey);
}
