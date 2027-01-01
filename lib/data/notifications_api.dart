import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_settings.dart';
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

  /// Bildirişlər yalnız mövcud Supabase sessiyası ilə işləyir.
  static Future<bool> _ready() async {
    return _db.auth.currentSession != null;
  }

  static Future<List<AppNotification>> list() async {
    if (!await _ready()) return const <AppNotification>[];
    final uid = _db.auth.currentUser?.id;
    try {
      var query = _db.from('notifications').select();
      if (uid != null && uid.isNotEmpty) query = query.eq('user_id', uid);
      final rows =
          await query.order('created_at', ascending: false).limit(100);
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
    final uid = _db.auth.currentUser?.id;
    try {
      var query =
          _db.from('notifications').select('id').filter('read_at', 'is', null);
      if (uid != null && uid.isNotEmpty) query = query.eq('user_id', uid);
      final rows = await query;
      unread.value = rows.length;
    } catch (_) {
      unread.value = 0;
    }
  }

  static Future<void> markAllRead() async {
    if (!await _ready()) {
      unread.value = 0;
      return;
    }
    final uid = _db.auth.currentUser?.id;
    try {
      var query = _db.from('notifications').update({
        'read_at': DateTime.now().toUtc().toIso8601String(),
      });
      if (uid != null && uid.isNotEmpty) query = query.eq('user_id', uid);
      await query.filter('read_at', 'is', null);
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
    this.adminReply = '',
    this.createdAt,
  });

  final String id;
  final String userId;
  final String fullName;
  final String message;
  final String status;
  final String adminReply;
  final DateTime? createdAt;

  String get displayName => fullName.trim().isEmpty
      ? AppStrings.lookup(AppSettings.instance.language.value, 'common.user')
      : fullName.trim();

  factory AdminAppeal.fromJson(Map<String, dynamic> j) => AdminAppeal(
        id: (j['id'] ?? '').toString(),
        userId: (j['user_id'] ?? '').toString(),
        fullName: (j['full_name'] ?? '').toString(),
        message: (j['message'] ?? '').toString(),
        status: (j['status'] ?? 'pending').toString(),
        adminReply: (j['admin_reply'] ?? '').toString(),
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
    if (uid == null) {
      throw Exception(
          AppStrings.lookup(AppSettings.instance.language.value, 'api.sessionEnded'));
    }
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

  /// Admin müraciətə cavab yazır. Müraciət bağlanır, istifadəçiyə bildiriş gedir.
  static Future<void> reply(String id, String message) async {
    await _db.from('admin_appeals').update({
      'admin_reply': message.trim(),
      'status': 'answered',
      'decided_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', id);
  }
}
