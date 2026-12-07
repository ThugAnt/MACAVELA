import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/prefs.dart';
import '../models/guide_transaction.dart';

/// Bildirişin növü. Mətnlər dil dəyişəndə də düzgün görünsün deyə
/// ekranda tərcümə açarları ilə göstərilir.
enum AppEventKind { newReceipt, cashOut }

class AppEvent {
  const AppEvent({
    required this.id,
    required this.kind,
    required this.params,
    required this.at,
    this.read = false,
  });

  final String id;
  final AppEventKind kind;
  final Map<String, String> params;
  final DateTime at;
  final bool read;

  String get titleKey => switch (kind) {
        AppEventKind.newReceipt => 'notifications.newReceiptTitle',
        AppEventKind.cashOut => 'notifications.cashOutTitle',
      };

  String get bodyKey => switch (kind) {
        AppEventKind.newReceipt => 'notifications.newReceiptBody',
        AppEventKind.cashOut => 'notifications.cashOutBody',
      };

  AppEvent asRead() => AppEvent(
        id: id,
        kind: kind,
        params: params,
        at: at,
        read: true,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'kind': kind.name,
        'params': params,
        'at': at.toIso8601String(),
        'read': read,
      };

  factory AppEvent.fromJson(Map<String, dynamic> j) => AppEvent(
        id: j['id']?.toString() ?? '',
        kind: j['kind'] == AppEventKind.cashOut.name
            ? AppEventKind.cashOut
            : AppEventKind.newReceipt,
        params: ((j['params'] as Map<dynamic, dynamic>?) ?? const {})
            .map((k, v) => MapEntry('$k', '$v')),
        at: DateTime.tryParse(j['at']?.toString() ?? '')?.toLocal() ??
            DateTime.now(),
        read: j['read'] == true,
      );
}

/// Tətbiqdaxili bildirişlər.
///
/// Real push (telefon bağlı olmayanda gələn bildiriş) üçün server və
/// Firebase lazımdır; server hələ olmadığı üçün bildirişlər tətbiq
/// daxilində yaranır və telefonda saxlanılır.
class AppEvents {
  AppEvents._();

  static const String _key = 'app_events_v1';
  static const String _seenKey = 'receipt_seen_ids_v1';
  static const String _seededKey = 'receipt_seen_seeded_v1';
  static const int maxEntries = 50;

  static final ValueNotifier<List<AppEvent>> items =
      ValueNotifier<List<AppEvent>>(const <AppEvent>[]);
  static final ValueNotifier<int> unread = ValueNotifier<int>(0);

  static Future<void> load() async {
    final raw = Prefs.getString(_key);
    if (raw != null && raw.isNotEmpty) {
      try {
        final data = jsonDecode(raw) as List<dynamic>;
        items.value = List<AppEvent>.unmodifiable(
          data.whereType<Map<String, dynamic>>().map(AppEvent.fromJson).toList(),
        );
      } catch (_) {
        items.value = const <AppEvent>[];
      }
    }
    _refreshUnread();
  }

  static Future<void> add(AppEventKind kind, Map<String, String> params) async {
    final entry = AppEvent(
      id: 'ev-${DateTime.now().microsecondsSinceEpoch}',
      kind: kind,
      params: params,
      at: DateTime.now(),
    );
    final list = <AppEvent>[entry, ...items.value];
    if (list.length > maxEntries) list.removeRange(maxEntries, list.length);
    items.value = List<AppEvent>.unmodifiable(list);
    _refreshUnread();
    await _save();
  }

  static Future<void> markAllRead() async {
    items.value = List<AppEvent>.unmodifiable(
      items.value.map((e) => e.read ? e : e.asRead()),
    );
    _refreshUnread();
    await _save();
  }

  static Future<void> clear() async {
    items.value = const <AppEvent>[];
    _refreshUnread();
    await Prefs.remove(_key);
  }

  /// Yeni çek/komissiya varsa bildiriş yaradır.
  ///
  /// İlk açılışda mövcud çeklər "görülmüş" kimi qeyd olunur ki,
  /// istifadəçi köhnə çeklər üçün bildiriş almasın.
  static Future<void> checkNewReceipts(List<GuideTransaction> receipts) async {
    if (receipts.isEmpty) return;

    final seen = (Prefs.getString(_seenKey) ?? '')
        .split(',')
        .where((e) => e.isNotEmpty)
        .toSet();
    final seeded = Prefs.getBool(_seededKey);

    if (!seeded) {
      for (final r in receipts) {
        seen.add(r.id);
      }
      await Prefs.setString(_seenKey, seen.take(300).join(','));
      await Prefs.setBool(_seededKey, true);
      return;
    }

    final sorted = <GuideTransaction>[...receipts]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    var added = 0;
    for (final r in sorted.take(10)) {
      if (seen.contains(r.id)) continue;
      seen.add(r.id);
      added++;
      await add(AppEventKind.newReceipt, <String, String>{
        'store': r.businessName,
        'amount': r.grossAmount.toString(),
        'commission': r.commission?.toString() ?? '—',
      });
      if (added >= 5) break;
    }
    if (added > 0) {
      await Prefs.setString(_seenKey, seen.take(300).join(','));
    }
  }

  static void _refreshUnread() {
    unread.value = items.value.where((e) => !e.read).length;
  }

  static Future<void> _save() async {
    final data = items.value.map((e) => e.toJson()).toList();
    await Prefs.setString(_key, jsonEncode(data));
  }
}
