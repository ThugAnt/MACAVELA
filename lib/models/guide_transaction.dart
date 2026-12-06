import '../core/money.dart';

class GuideTransaction {
  const GuideTransaction({
    required this.id,
    required this.businessName,
    required this.status,
    required this.grossAmount,
    required this.commission,
    required this.createdAt,
  });

  final String id;
  final String businessName;
  final String status;
  final Money grossAmount;
  final Money? commission;
  final DateTime createdAt;

  String get statusLabel => statusLabels[status] ?? status;

  factory GuideTransaction.fromJson(Map<String, dynamic> j) {
    final c = j['commission_amount'];
    return GuideTransaction(
      id: j['id'].toString(),
      businessName: j['business_name'] as String? ?? '',
      status: j['status'] as String,
      grossAmount: Money.parse(j['gross_amount'].toString()),
      commission: c == null ? null : Money.parse(c.toString()),
      createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
    );
  }
}

const Map<String, String> statusLabels = {
  'draft': 'Qaralama',
  'pending': 'Gözləyir',
  'approved': 'Təsdiqlənib',
  'rejected': 'Rədd edilib',
  'paid': 'Ödənilib',
  'reversed': 'Geri çevrilib',
  'disputed': 'Mübahisəli',
};
