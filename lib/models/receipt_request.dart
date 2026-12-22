// Çek sorğusu: bələdçinin mağazaya göndərdiyi çek.
// Cədvəl: public.receipt_requests / receipt_requests_view.

import '../core/app_settings.dart';

double _num(Object? v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? 0;
}

class ReceiptRequest {
  const ReceiptRequest({
    required this.id,
    required this.guideId,
    required this.businessId,
    required this.businessName,
    required this.guideName,
    this.guidePhone = '',
    required this.fiscalId,
    required this.amount,
    this.imageUrl = '',
    this.note = '',
    this.status = 'pending',
    this.rejectReason = '',
    this.dueAt,
    this.paidAt,
    this.createdAt,
  });

  final String id;
  final String guideId;
  final String businessId;
  final String businessName;
  final String guideName;

  /// Çeki göndərən bələdçinin nömrəsi (profildən serverdə yazılır).
  final String guidePhone;
  /// Çekin fiskal ID-si (QR-dən oxunur).
  final String fiscalId;
  final double amount;
  final String imageUrl;
  final String note;

  /// pending | approved | rejected | paid | completed | overdue
  final String status;
  final String rejectReason;
  final DateTime? dueAt;
  final DateTime? paidAt;
  final DateTime? createdAt;

  bool get isPending => status == 'pending';
  bool get isApproved => status == 'approved';
  bool get isPaid => status == 'paid';
  bool get isCompleted => status == 'completed';
  bool get isRejected => status == 'rejected';
  bool get isOverdue => status == 'overdue';

  String get statusLabel {
    final key = switch (status) {
      'pending' => 'reqStatus.pending',
      'approved' => 'reqStatus.approved',
      'rejected' => 'reqStatus.rejected',
      'paid' => 'reqStatus.paid',
      'completed' => 'reqStatus.completed',
      'overdue' => 'reqStatus.overdue',
      _ => null,
    };
    if (key == null) return status;
    return AppStrings.lookup(AppSettings.instance.language.value, key);
  }

  factory ReceiptRequest.fromJson(Map<String, dynamic> j) => ReceiptRequest(
        id: (j['id'] ?? '').toString(),
        guideId: (j['guide_id'] ?? '').toString(),
        businessId: (j['business_id'] ?? '').toString(),
        businessName: (j['business_name'] ?? '').toString(),
        guideName: (j['guide_name'] ?? '').toString(),
        guidePhone: (j['guide_phone'] ?? '').toString(),
        fiscalId: (j['fiscal_id'] ?? '').toString(),
        amount: _num(j['amount']),
        imageUrl: (j['receipt_image_url'] ?? '').toString(),
        note: (j['note'] ?? '').toString(),
        status: (j['effective_status'] ?? j['status'] ?? 'pending').toString(),
        rejectReason: (j['reject_reason'] ?? '').toString(),
        dueAt: DateTime.tryParse('${j['due_at'] ?? ''}'),
        paidAt: DateTime.tryParse('${j['paid_at'] ?? ''}'),
        createdAt: DateTime.tryParse('${j['created_at'] ?? ''}'),
      );
}
