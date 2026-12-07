import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'prefs.dart';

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

  /// Administrator ucun lokal giris. Bu iki deyer backend-e sorqu
  /// gondermeden birbasa tetbiqe giris verir.
  static const String adminIdentifier = 'admin123';
  static const String adminPassword = 'admin456';

  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _tokenKey = 'access_token';
  static const String _adminKey = 'admin_session_v1';

  final ValueNotifier<bool> loggedIn = ValueNotifier<bool>(false);
  String? _token;
  bool _admin = false;

  bool get isConfigured => baseUrl.isNotEmpty;

  /// Administrator girisi ile daxil olunubsa true.
  bool get isAdmin => _admin;

  Future<void> loadToken() async {
    try {
      _token = await _storage.read(key: _tokenKey);
    } catch (_) {
      _token = null;
    }
    _admin = Prefs.getBool(_adminKey);
    loggedIn.value = _token != null || _admin;
  }

  /// Administrator girisi: servere sorqu gonderilmir. Secim telefonda
  /// saxlanilir ki, tetbiq baglanib acilanda admin sessiyasi qalsin.
  Future<void> loginAdmin() async {
    _admin = true;
    _token = null;
    await Prefs.setBool(_adminKey, true);
    loggedIn.value = true;
  }

  Future<void> login(String identifier, String password) async {
    if (identifier == adminIdentifier && password == adminPassword) {
      await loginAdmin();
      return;
    }

    final dynamic data;
    try {
      data = await _send('POST', '/auth/login',
          body: {'identifier': identifier, 'password': password});
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        throw ApiException('Istifadeci adi ve ya parol yanlisdir.');
      }
      rethrow;
    }
    final token = (data as Map<String, dynamic>)['access_token'] as String;
    _admin = false;
    _token = token;
    try {
      await _storage.write(key: _tokenKey, value: token);
    } catch (_) {
      // Token yaddasa yazila bilmedi; sessiya yalniz bu acilis ucun qüvvededir.
    }
    loggedIn.value = true;
  }

  Future<void> logout() async {
    _admin = false;
    _token = null;
    try {
      await _storage.delete(key: _tokenKey);
    } catch (_) {}
    await Prefs.setBool(_adminKey, false);
    loggedIn.value = false;
  }

  Future<dynamic> get(String path) => _send('GET', path);

  Future<dynamic> _send(String method, String path,
      {Map<String, dynamic>? body}) async {
    if (!isConfigured) {
      throw ApiException('Server unvani teyin olunmayib.');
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
      throw ApiException('Sebeke xetasi. Internet baglantini yoxlayin.');
    }

    if (res.statusCode == 401) {
      if (path != '/auth/login') {
        await logout();
        throw ApiException('Sessiya bitib. Yeniden daxil olun.',
            statusCode: 401);
      }
      throw ApiException('Giris redd edildi.', statusCode: 401);
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException('Server xetasi (${res.statusCode}).',
          statusCode: res.statusCode);
    }
    if (res.body.isEmpty) return null;
    try {
      return jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      throw ApiException('Serverden gozlenilmez cavab geldi.');
    }
  }
}
