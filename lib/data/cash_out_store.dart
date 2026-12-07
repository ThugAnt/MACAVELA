import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/money.dart';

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
}

/// Nağdlaşdırma sorğularını və çıxarılan məbləği yaddaşda saxlayır.
class CashOutStore {
  CashOutStore._();

  static final ValueNotifier<List<CashOutRequest>> requests =
      ValueNotifier<List<CashOutRequest>>(const <CashOutRequest>[]);

  /// Tamamlanmış nağdlaşdırmaların cəmi (qəpik).
  static int get withdrawnQepik => requests.value
      .where((r) => r.completed)
      .fold<int>(0, (sum, r) => sum + r.amount.qepik);

  /// Mövcud balansdan nağdlaşdırılan məbləği çıxır.
  static Money availableFrom(Money base) =>
      Money(base.qepik - withdrawnQepik, currency: base.currency);

  static String newCode() => '${Random().nextInt(9000) + 1000}';

  static void complete(CashOutRequest request) {
    request.completed = true;
    requests.value = <CashOutRequest>[...requests.value, request];
  }
}
