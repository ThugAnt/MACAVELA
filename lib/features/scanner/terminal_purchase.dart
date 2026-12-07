import '../../core/money.dart';
import '../../models/business.dart';

/// Mağazanın terminalında kart oxunanda gələn alış məlumatı.
///
/// Real POS/bonus terminalı hələ qoşulmadığı üçün qiymətlər nümunədir
/// (ekranda bunun demo olduğu yazılır).
class TerminalPurchase {
  const TerminalPurchase({
    required this.storeName,
    required this.gross,
    required this.commissionPercent,
    required this.commission,
    required this.bonus,
    required this.at,
    required this.cardLast4,
  });

  final String storeName;
  final Money gross;
  final double commissionPercent;
  final Money commission;
  final Money bonus;
  final DateTime at;
  final String cardLast4;

  /// Bələdçiyə görünən komissiya faizi.
  String get commissionText {
    final text = commissionPercent == commissionPercent.roundToDouble()
        ? commissionPercent.toStringAsFixed(0)
        : commissionPercent.toStringAsFixed(1);
    return '$text%';
  }

  /// "•••• •••• •••• 1174" formasında kart nömrəsi.
  String get maskedCard => '•••• •••• •••• $cardLast4';

  factory TerminalPurchase.demo({
    required Business business,
    required String cardNumber,
    int index = 0,
  }) {
    final digits = cardNumber.replaceAll(RegExp(r'\D'), '');
    final last4 = digits.length >= 4
        ? digits.substring(digits.length - 4)
        : digits.padLeft(4, '0');

    final percent = business.commissionPercent ?? 10;
    final gross = Money(24000 + (index % 5) * 2350);

    return TerminalPurchase(
      storeName: business.name,
      gross: gross,
      commissionPercent: percent,
      commission: Money((gross.qepik * percent / 100).round()),
      bonus: Money((gross.qepik * 0.02).round()),
      at: DateTime.now(),
      cardLast4: last4,
    );
  }
}
