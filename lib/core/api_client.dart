import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient._();

  static final ApiClient instance = ApiClient._();

  /// flutter run --dart-define=API_BASE_URL=https://...
  static const String baseUrl = String.fromEnvironment('API_BASE_URL');

  /// Administrator üçün lokal giriş. Bu iki dəyər backend-ə sorğu
  /// göndərmədən birbaşa tətbiqə giriş verir.
  static const String adminIdentifier = 'admin123';
  static const String adminPassword = 'admin456';

  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _tokenKey = 'access_token';

  final ValueNotifier<bool> loggedIn = ValueNotifier<bool>(false);
  String? _token;
  bool _admin = false;

  bool get isConfigured => baseUrl.isNotEmpty;

  /// Administrator girişi ilə daxil olunubsa true.
  bool get isAdmin => _admin;

  Future<void> loadToken() async {
    try {
      _token = await _storage.read(key: _tokenKey);
    } catch (_) {
      _token = null;
    }
    loggedIn.value = _token != null;
  }

  Future<void> login(String identifier, String password) async {
    if (identifier == adminIdentifier && password == adminPassword) {
      _admin = true;
      _token = null;
      loggedIn.value = true;
      return;
    }

    final dynamic data;
    try {
      data = await _send('POST', '/auth/login',
          body: {'identifier': identifier, 'password': password});
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        throw ApiException('İstifadəçi adı və ya parol yanlışdır.');
      }
      rethrow;
    }
    final token = (data as Map<String, dynamic>)['access_token'] as String;
    _admin = false;
    _token = token;
    try {
      await _storage.write(key: _tokenKey, value: token);
    } catch (_) {
      // Token yaddaşa yazıla bilmədi; sessiya yalnız bu açılış üçün qüvvədədir.
    }
    loggedIn.value = true;
  }

  Future<void> logout() async {
    _admin = false;
    _token = null;
    try {
      await _storage.delete(key: _tokenKey);
    } catch (_) {}
    loggedIn.value = false;
  }

  Future<dynamic> get(String path) => _send('GET', path);

  Future<dynamic> _send(String method, String path,
      {Map<String, dynamic>? body}) async {
    if (!isConfigured) {
      throw ApiException('Server ünvanı təyin olunmayıb.');
    }
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (_token != null) 'Authorization': 'Bearer $_token',
    };

    final http.Response res;
    try {
      if (method == 'GET') {
        res = await http
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 15));
      } else {
        res = await http
            .post(uri, headers: headers, body: jsonEncode(body))
            .timeout(const Duration(seconds: 15));
      }
    } catch (_) {
      throw ApiException('Şəbəkə xətası. İnternet bağlantısını yoxlayın.');
    }

    if (res.statusCode == 401) {
      if (path != '/auth/login') {
        await logout();
        throw ApiException('Sessiya bitib. Yenidən daxil olun.',
            statusCode: 401);
      }
      throw ApiException('Giriş rədd edildi.', statusCode: 401);
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException('Server xətası (${res.statusCode}).',
          statusCode: res.statusCode);
    }
    if (res.body.isEmpty) return null;
    try {
      return jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      throw ApiException('Serverdən gözlənilməz cavab gəldi.');
    }
  }
}
