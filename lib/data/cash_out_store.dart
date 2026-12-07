import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/money.dart';
import '../core/prefs.dart';

/// Kart sahibinə göndərilən 4 rəqəmli bildiriş kodu ilə nağdlaşdırma sorğusu.
class CashOutRequest {
  CashOutRequest({
    required this.id,
    required this.cardNumber,
    required this.expiry,
    required this.amount,
    required this.code,
    required this.createdAt,
    this.completed = false,
  });

  final String id;

  /// 16 rəqəmli kart nömrəsi.
  final String cardNumber;

  /// Bitmə müddəti "AA/İİ".
  final String expiry;
  final Money amount;

  /// Kart sahibinə göndərilən 4 rəqəmli təsdiq kodu.
  final String code;
  final DateTime createdAt;
  bool completed;

  /// "•••• •••• •••• 3456".
  String get maskedCard {
    if (cardNumber.length < 4) return cardNumber;
    return '•••• •••• •••• ${cardNumber.substring(cardNumber.length - 4)}';
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'card': cardNumber,
        'expiry': expiry,
        'qepik': amount.qepik,
        'code': code,
        'at': createdAt.toIso8601String(),
        'completed': completed,
      };

  factory CashOutRequest.fromJson(Map<String, dynamic> j) => CashOutRequest(
        id: j['id']?.toString() ?? '',
        cardNumber: j['card']?.toString() ?? '',
        expiry: j['expiry']?.toString() ?? '',
        amount: Money((j['qepik'] as num?)?.toInt() ?? 0),
        code: j['code']?.toString() ?? '',
        createdAt: DateTime.tryParse(j['at']?.toString() ?? '')?.toLocal() ??
            DateTime.now(),
        completed: j['completed'] == true,
      );
}

/// Nağdlaşdırma sorğularını və çıxarılan məbləği saxlayır.
///
/// Sorğular telefonda saxlanılır: tətbiq bağlananda tarixçə itmir.
class CashOutStore {
  CashOutStore._();

  static const String _key = 'cash_out_requests_v1';

  static final ValueNotifier<List<CashOutRequest>> requests =
      ValueNotifier<List<CashOutRequest>>(const <CashOutRequest>[]);

  static Future<void> load() async {
    final raw = Prefs.getString(_key);
    if (raw == null || raw.isEmpty) return;
    try {
      final data = jsonDecode(raw) as List<dynamic>;
      requests.value = List<CashOutRequest>.unmodifiable(
        data
            .whereType<Map<String, dynamic>>()
            .map(CashOutRequest.fromJson)
            .toList(),
      );
    } catch (_) {
      requests.value = const <CashOutRequest>[];
    }
  }

  /// Tamamlanmış nağdlaşdırmaların cəmi (qəpik).
  static int get withdrawnQepik => requests.value
      .where((r) => r.completed)
      .fold<int>(0, (sum, r) => sum + r.amount.qepik);

  /// Mövcud balansdan nağdlaşdırılan məbləği çıxır.
  static Money availableFrom(Money base) =>
      Money(base.qepik - withdrawnQepik, currency: base.currency);

  static String newCode() => '${Random().nextInt(9000) + 1000}';

  static Future<void> complete(CashOutRequest request) async {
    request.completed = true;
    requests.value = <CashOutRequest>[...requests.value, request];
    await _save();
  }

  static Future<void> _save() async {
    final data = requests.value.map((r) => r.toJson()).toList();
    await Prefs.setString(_key, jsonEncode(data));
  }
}
