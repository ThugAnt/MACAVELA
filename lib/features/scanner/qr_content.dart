/// Oxunan QR/barkod məzmununun növü.
enum QrContentKind { link, store, receipt, wifi, contact, phone, email, text }

/// Oxunan kodun "mənası": link, mağaza kodu, çek kodu, Wi-Fi, kontakt və s.
class QrContent {
  const QrContent({
    required this.raw,
    required this.kind,
    this.link,
    this.storeId,
    this.receiptId,
  });

  final String raw;
  final QrContentKind kind;

  /// Yalnız [QrContentKind.link] üçün.
  final String? link;

  /// `MACAVELA:STORE:<id>` formatından çıxarılan mağaza kodu.
  final String? storeId;

  /// `MACAVELA:RECEIPT:<id>` formatından çıxarılan çek nömrəsi.
  final String? receiptId;

  String get typeKey => switch (kind) {
        QrContentKind.link => 'scanner.qrTypeLink',
        QrContentKind.store => 'scanner.qrTypeStore',
        QrContentKind.receipt => 'scanner.qrTypeReceipt',
        QrContentKind.wifi => 'scanner.qrTypeWifi',
        QrContentKind.contact => 'scanner.qrTypeContact',
        QrContentKind.phone => 'scanner.qrTypePhone',
        QrContentKind.email => 'scanner.qrTypeEmail',
        QrContentKind.text => 'scanner.qrTypeText',
      };

  static QrContent parse(String raw) {
    final value = raw.trim();
    final lower = value.toLowerCase();

    // Daxili kodlar: MACAVELA:STORE:demo-1 / MACAVELA:RECEIPT:trx-123
    final internal = _internal(value);
    if (internal != null) return internal;

    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      return QrContent(
        raw: value,
        kind: QrContentKind.link,
        link: value,
      );
    }
    if (lower.startsWith('wifi:')) {
      return QrContent(raw: value, kind: QrContentKind.wifi);
    }
    if (lower.contains('begin:vcard')) {
      return QrContent(raw: value, kind: QrContentKind.contact);
    }
    if (lower.startsWith('tel:')) {
      return QrContent(raw: value.substring(4), kind: QrContentKind.phone);
    }
    if (lower.startsWith('mailto:')) {
      return QrContent(raw: value.substring(7), kind: QrContentKind.email);
    }
    if (lower.startsWith('smsto:') || lower.startsWith('sms:')) {
      return QrContent(raw: value, kind: QrContentKind.text);
    }
    return QrContent(raw: value, kind: QrContentKind.text);
  }

  static QrContent? _internal(String value) {
    final upper = value.toUpperCase();
    if (!upper.startsWith('MACAVELA:')) return null;
    final parts = value.split(':');
    if (parts.length < 3) return null;
    final kind = parts[1].toUpperCase();
    final id = parts.sublist(2).join(':').trim();
    if (id.isEmpty) return null;
    if (kind == 'STORE') {
      return QrContent(
        raw: value,
        kind: QrContentKind.store,
        storeId: id,
      );
    }
    if (kind == 'RECEIPT' || kind == 'CEK' || kind == 'ÇEK') {
      return QrContent(
        raw: value,
        kind: QrContentKind.receipt,
        receiptId: id,
      );
    }
    return null;
  }

  /// Bannerdə göstərilən qısa ünvan (link üçün host).
  String get shortLabel {
    final url = link;
    if (url != null) {
      final uri = Uri.tryParse(url);
      if (uri != null && uri.host.isNotEmpty) return uri.host;
    }
    return raw;
  }
}

/// Barkodun növünün oxunaqlı adı: QR, EAN-13, Code-128…
String barcodeFormatLabel(String name) {
  return switch (name) {
    'qrCode' => 'QR',
    'microQrCode' => 'Micro QR',
    'aztec' => 'Aztec',
    'dataMatrix' => 'Data Matrix',
    'pdf417' => 'PDF-417',
    'code128' => 'Code-128',
    'code39' => 'Code-39',
    'code93' => 'Code-93',
    'codabar' => 'Codabar',
    'ean13' => 'EAN-13',
    'ean8' => 'EAN-8',
    'itf14' || 'itf2of5' || 'itf' => 'ITF',
    'upcA' => 'UPC-A',
    'upcE' => 'UPC-E',
    'dataBar' => 'GS1 DataBar',
    'dataBarExpanded' => 'GS1 Expanded',
    'dataBarLimited' => 'GS1 Limited',
    'maxiCode' => 'MaxiCode',
    _ => 'Barkod',
  };
}
