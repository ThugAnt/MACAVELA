import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/prefs.dart';

enum ScanKind { qr, nfc }

/// Bir skan hadisəsi: QR/barkod kodu və ya NFC kart oxunuşu.
class ScanEntry {
  const ScanEntry({
    required this.id,
    required this.kind,
    required this.code,
    required this.title,
    required this.at,
    this.typeLabel = '',
    this.receiptId = '',
  });

  final String id;
  final ScanKind kind;

  /// Oxunan kod və ya kartın son rəqəmləri.
  final String code;

  /// Skanerin göstərdiyi qısa ad (məkan növü, mağaza adı və s.).
  final String title;

  /// Barkod/QR növü və ya boş.
  final String typeLabel;

  /// Oxunan kod çekə aiddirsə, həmin çekin id-si.
  final String receiptId;

  final DateTime at;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'kind': kind.name,
        'code': code,
        'title': title,
        'type': typeLabel,
        'receipt': receiptId,
        'at': at.toIso8601String(),
      };

  factory ScanEntry.fromJson(Map<String, dynamic> j) => ScanEntry(
        id: j['id']?.toString() ?? '',
        kind: j['kind'] == ScanKind.nfc.name ? ScanKind.nfc : ScanKind.qr,
        code: j['code']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        typeLabel: j['type']?.toString() ?? '',
        receiptId: j['receipt']?.toString() ?? '',
        at: DateTime.tryParse(j['at']?.toString() ?? '')?.toLocal() ??
            DateTime.now(),
      );
}

/// Skan tarixçəsi: telefonun yaddaşında saxlanılır, tətbiq bağlananda silinmir.
class ScanHistory {
  ScanHistory._();

  static const String _key = 'scan_history_v1';
  static const int maxEntries = 100;

  static final ValueNotifier<List<ScanEntry>> entries =
      ValueNotifier<List<ScanEntry>>(const <ScanEntry>[]);

  static Future<void> load() async {
    final raw = Prefs.getString(_key);
    if (raw == null || raw.isEmpty) return;
    try {
      final data = jsonDecode(raw) as List<dynamic>;
      entries.value = List<ScanEntry>.unmodifiable(
        data
            .whereType<Map<String, dynamic>>()
            .map(ScanEntry.fromJson)
            .where((e) => e.code.isNotEmpty)
            .toList(),
      );
    } catch (_) {
      entries.value = const <ScanEntry>[];
    }
  }

  static Future<void> add(ScanEntry entry) async {
    final list = <ScanEntry>[entry, ...entries.value];
    if (list.length > maxEntries) list.removeRange(maxEntries, list.length);
    entries.value = List<ScanEntry>.unmodifiable(list);
    await _save();
  }

  static Future<void> clear() async {
    entries.value = const <ScanEntry>[];
    await Prefs.remove(_key);
  }

  static Future<void> _save() async {
    final data = entries.value.map((e) => e.toJson()).toList();
    await Prefs.setString(_key, jsonEncode(data));
  }
}
