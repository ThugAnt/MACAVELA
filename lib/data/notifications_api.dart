import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/api_client.dart';
import 'supabase_api.dart';

/// Serverdə saxlanılan bildiriş (cədvəl: public.notifications).
class AppNotification {
  const AppNotification({
    required this.id,
    this.title = '',
    this.body = '',
    this.kind = '',
    this.createdAt,
    this.read = false,
  });

  final String id;
  final String title;
  final String body;
  final String kind;
  final DateTime? createdAt;
  final bool read;

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: (j['id'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
        body: (j['body'] ?? '').toString(),
        kind: (j['kind'] ?? '').toString(),
        createdAt: DateTime.tryParse('${j['created_at'] ?? ''}')?.toLocal(),
        read: j['read_at'] != null,
      );
}

/// Bildirişlər: oxuma, oxunmamış sayı, hamısını oxunmuş etmə.
class NotificationsApi {
  NotificationsApi._();

  static SupabaseClient get _db => Supabase.instance.client;

  /// Oxunmamış bildirişlərin sayı (profil nişanı üçün).
  static final ValueNotifier<int> unread = ValueNotifier<int>(0);

  static bool _adminLoginTried = false;

  /// Admin lokal girişi (admin123) ilə açılıbsa server sessiyası olmaya bilər.
  static Future<bool> _ready() async {
    if (_db.auth.currentSession != null) return true;
    if (!ApiClient.instance.isAdmin || _adminLoginTried) return false;
    _adminLoginTried = true;
    try {
      await _db.auth.signInWithPassword(
        email: ApiClient.adminEmail,
        password: ApiClient.adminPassword,
      );
      return _db.auth.currentSession != null;
    } catch (_) {
      return false;
    }
  }

  static Future<List<AppNotification>> list() async {
    if (!await _ready()) return const <AppNotification>[];
    try {
      final rows = await _db
          .from('notifications')
          .select()
          .order('created_at', ascending: false)
          .limit(100);
      return rows
          .map<AppNotification>(AppNotification.fromJson)
          .toList(growable: false);
    } catch (_) {
      return const <AppNotification>[];
    }
  }

  static Future<void> refreshUnread() async {
    if (!await _ready()) {
      unread.value = 0;
      return;
    }
    try {
      final rows = await _db
          .from('notifications')
          .select('id')
          .filter('read_at', 'is', null);
      unread.value = rows.length;
    } catch (_) {
      unread.value = 0;
    }
  }

  static Future<void> markAllRead() async {
    if (!await _ready()) return;
    try {
      await _db.from('notifications').update({
        'read_at': DateTime.now().toUtc().toIso8601String(),
      }).filter('read_at', 'is', null);
    } catch (_) {
      // Cədvəl hələ yaradılmayıb — bildirişlər sadəcə oxunmamış qalır.
    }
    unread.value = 0;
  }
}

/// Adminə müraciət (cədvəl: public.admin_appeals).
class AdminAppeal {
  const AdminAppeal({
    required this.id,
    this.userId = '',
    this.fullName = '',
    this.message = '',
    this.status = 'pending',
    this.createdAt,
  });

  final String id;
  final String userId;
  final String fullName;
  final String message;
  final String status;
  final DateTime? createdAt;

  String get displayName =>
      fullName.trim().isEmpty ? 'İstifadəçi' : fullName.trim();

  factory AdminAppeal.fromJson(Map<String, dynamic> j) => AdminAppeal(
        id: (j['id'] ?? '').toString(),
        userId: (j['user_id'] ?? '').toString(),
        fullName: (j['full_name'] ?? '').toString(),
        message: (j['message'] ?? '').toString(),
        status: (j['status'] ?? 'pending').toString(),
        createdAt: DateTime.tryParse('${j['created_at'] ?? ''}')?.toLocal(),
      );
}

class AdminAppealsApi {
  AdminAppealsApi._();

  static SupabaseClient get _db => Supabase.instance.client;

  /// İstifadəçi adminə müraciət göndərir.
  static Future<void> send({
    required String fullName,
    required String message,
  }) async {
    final uid = Api.userId;
    if (uid == null) throw Exception('Sessiya bitib');
    await _db.from('admin_appeals').insert({
      'user_id': uid,
      'full_name': fullName.trim(),
      'message': message.trim(),
      'status': 'pending',
    });
  }

  /// Admin üçün gözləyən müraciətlər.
  static Future<List<AdminAppeal>> pending() async {
    try {
      final rows = await _db
          .from('admin_appeals')
          .select()
          .eq('status', 'pending')
          .order('created_at', ascending: true);
      return rows.map<AdminAppeal>(AdminAppeal.fromJson).toList();
    } catch (_) {
      return const <AdminAppeal>[];
    }
  }

  static Future<void> decide(String id, {required bool approved}) async {
    await _db.from('admin_appeals').update({
      'status': approved ? 'approved' : 'rejected',
      'decided_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', id);
  }
}
