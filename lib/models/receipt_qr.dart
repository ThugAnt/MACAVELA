// Çek QR kodundan oxunan məlumatlar.
// Məqsəd: bələdçi QR-ı oxudan kimi fiskal ID və məbləğ özü dolsun.

import 'dart:convert';

class ReceiptQrData {
  const ReceiptQrData({
    this.raw = '',
    this.fiscalId = '',
    this.amount,
    this.issuedAt,
  });

  static const ReceiptQrData empty = ReceiptQrData();

  final String raw;
  final String fiscalId;
  final double? amount;
  final DateTime? issuedAt;

  bool get isEmpty => fiscalId.isEmpty;

  /// QR məzmununu oxuyur: düz mətn, JSON və ya link (query parametrləri).
  static ReceiptQrData parse(String value) {
    final raw = value.trim();
    if (raw.isEmpty) return empty;

    final fields = <String, String>{};
    final lower = raw.toLowerCase();

    if (lower.startsWith('{') || lower.startsWith('[')) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) _flatten(decoded, fields);
      } catch (_) {
        // JSON deyil — aşağıdakı üsullar sınanır.
      }
    }

    final uri = Uri.tryParse(raw);
    if (uri != null && uri.queryParameters.isNotEmpty) {
      fields.addAll(uri.queryParameters);
      for (final entry in uri.queryParametersAll.entries) {
        if (entry.value.isNotEmpty) fields[entry.key] = entry.value.first;
      }
    }

    // Daxili kod: MACAVELA:RECEIPT:<nömrə>
    if (lower.startsWith('macavela:receipt:')) {
      final id = raw.split(':').sublist(2).join(':').trim();
      if (id.isNotEmpty) return _with(raw, id, null, null);
    }

    var fiscal = _pick(fields, const <String>[
      'fiscalid',
      'fiscal_id',
      'fiscal',
      'fiskal',
      'fiskalid',
      'fiskal_id',
      'receiptid',
      'receipt_id',
      'cheque',
      'check',
      'fid',
      'kod',
    ]);

    final amountText = _pick(fields, const <String>[
      'amount',
      'total',
      'totalamount',
      'total_amount',
      'sum',
      'yekun',
      'mebleg',
      'məbləğ',
      'price',
      'value',
    ]);
    final dateText = _pick(fields, const <String>[
      'datetime',
      'date',
      'issued',
      'issuedat',
      'issued_at',
      'tarix',
      'time',
    ]);

    // Fiskal ID tapılmadısa, düz mətn kimi qəbul edilir.
    if (fiscal.isEmpty && !lower.startsWith('http')) {
      fiscal = raw;
    }
    fiscal = fiscal.trim();
    if (fiscal.length > 64) fiscal = '';

    return _with(
      raw,
      fiscal,
      _amount(amountText),
      _date(dateText),
    );
  }

  static ReceiptQrData _with(
    String raw,
    String fiscalId,
    double? amount,
    DateTime? issuedAt,
  ) =>
      ReceiptQrData(
        raw: raw,
        fiscalId: fiscalId,
        amount: amount,
        issuedAt: issuedAt,
      );

  /// JSON obyektini düz açar-dəyər cütlərinə çevirir.
  static void _flatten(Map<dynamic, dynamic> map, Map<String, String> out) {
    map.forEach((key, value) {
      if (key == null || value == null) return;
      if (value is Map) {
        _flatten(value, out);
        return;
      }
      if (value is List) {
        if (value.isNotEmpty && value.first is! Map) {
          out['$key'] = '${value.first}';
        }
        return;
      }
      out['$key'] = '$value';
    });
  }

  /// Açar adı böyük-kiçik hərf və `_` fərqinə baxmadan axtarılır.
  static String _pick(Map<String, String> fields, List<String> keys) {
    for (final want in keys) {
      for (final entry in fields.entries) {
        if (_normalize(entry.key) == want &&
            entry.value.trim().isNotEmpty &&
            entry.value.trim().toLowerCase() != 'null') {
          return entry.value.trim();
        }
      }
    }
    return '';
  }

  static String _normalize(String key) =>
      key.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  static double? _amount(String text) {
    if (text.isEmpty) return null;
    final cleaned = text
        .replaceAll(' ', '')
        .replaceAll(',', '.')
        .replaceAll(RegExp(r'[^0-9.]'), '');
    final value = double.tryParse(cleaned);
    if (value == null || value <= 0 || value > 1000000) return null;
    return value;
  }

  static DateTime? _date(String text) {
    if (text.isEmpty) return null;
    final direct = DateTime.tryParse(text);
    if (direct != null) return direct;
    // 14.12.2026 18:30 və 14.12.2026 formatları.
    final match = RegExp(
      r'(\d{2})\.(\d{2})\.(\d{4})(?:[ T](\d{2}):(\d{2}))?',
    ).firstMatch(text);
    if (match == null) return null;
    final day = int.tryParse(match.group(1) ?? '');
    final month = int.tryParse(match.group(2) ?? '');
    final year = int.tryParse(match.group(3) ?? '');
    if (day == null || month == null || year == null) return null;
    final hour = int.tryParse(match.group(4) ?? '') ?? 0;
    final minute = int.tryParse(match.group(5) ?? '') ?? 0;
    return DateTime(year, month, day, hour, minute);
  }
}
