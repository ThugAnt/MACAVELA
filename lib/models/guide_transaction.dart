import '../core/money.dart';

/// Çekdəki bir məhsul sətri.
class ReceiptItem {
  const ReceiptItem({
    required this.name,
    required this.quantity,
    required this.unitPrice,
  });

  final String name;
  final int quantity;
  final Money unitPrice;

  Money get total =>
      Money(unitPrice.qepik * quantity, currency: unitPrice.currency);

  factory ReceiptItem.fromJson(Map<String, dynamic> j) => ReceiptItem(
        name: j['name'] as String? ?? '',
        quantity: (j['quantity'] as num?)?.toInt() ?? 1,
        unitPrice: Money((j['unit_price_qepik'] as num?)?.toInt() ?? 0),
      );
}

class GuideTransaction {
  const GuideTransaction({
    required this.id,
    required this.businessName,
    required this.status,
    required this.grossAmount,
    required this.commission,
    required this.createdAt,
    this.touristName = '',
    this.cardLast8 = '',
    this.items = const <ReceiptItem>[],
  });

  final String id;
  final String businessName;
  final String status;
  final Money grossAmount;
  final Money? commission;
  final DateTime createdAt;

  /// Çekə aid əlavə məlumatlar.
  final String touristName;

  /// Turistin ödəniş kartının yalnız son 8 rəqəmi.
  final String cardLast8;
  final List<ReceiptItem> items;

  /// Ekranda göstərilən status açarı (tərcümə üçün).
  String get statusKey => 'status.$status';

  /// "•••• •••• 1234 5678".
  String get maskedCard {
    if (cardLast8.length < 8) return cardLast8;
    return '•••• •••• ${cardLast8.substring(0, 4)} '
        '${cardLast8.substring(4)}';
  }

  /// Məhsulların cəmi (çekdə məhsul varsa).
  Money get itemsTotal => Money(
        items.fold<int>(0, (sum, item) => sum + item.total.qepik),
        currency: grossAmount.currency,
      );

  factory GuideTransaction.fromJson(Map<String, dynamic> j) {
    final c = j['commission_amount'];
    return GuideTransaction(
      id: j['id'].toString(),
      businessName: j['business_name'] as String? ?? '',
      status: j['status'] as String,
      grossAmount: Money.parse(j['gross_amount'].toString()),
      commission: c == null ? null : Money.parse(c.toString()),
      createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
      touristName: j['tourist_name'] as String? ?? '',
      cardLast8: j['card_last8']?.toString() ?? '',
      items: ((j['items'] as List<dynamic>?) ?? const <dynamic>[])
          .map((e) => ReceiptItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
