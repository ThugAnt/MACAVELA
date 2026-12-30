import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show ByteData, rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/app_settings.dart';
import '../../models/sb_models.dart';

String _t(String key, [Map<String, String>? values]) =>
    AppStrings.lookup(AppSettings.instance.language.value, key, values);

/// Çeki PDF kimi hazırlayır və paylaşma pəncərəsini açır.
class TxnPdf {
  TxnPdf._();

  static pw.Font? _font;

  static Future<pw.Font> _pdfFont() async {
    final cached = _font;
    if (cached != null) return cached;
    final buffer = StringBuffer();
    for (var i = 1; i <= 3; i++) {
      buffer.write(await rootBundle.loadString('assets/pdf/font_part_$i.txt'));
    }
    final bytes = base64Decode(buffer.toString().replaceAll(RegExp(r'\s'), ''));
    final font = pw.Font.ttf(ByteData.view(bytes.buffer));
    _font = font;
    return font;
  }

  static Future<pw.ThemeData> _theme() async {
    final font = await _pdfFont();
    return pw.ThemeData.withFont(
      base: font,
      bold: font,
      italic: font,
      boldItalic: font,
    );
  }

  static Future<Uint8List> build(Txn t) async {
    final theme = await _theme();
    final doc = pw.Document(theme: theme);
    final logoData = await rootBundle
        .load('assets/images/macavela_full_logo_transparent.png');
    final logo = pw.MemoryImage(logoData.buffer.asUint8List());

    pw.Widget row(String label, String value) => pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 6),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(label),
              pw.Text(value,
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            ],
          ),
        );

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Image(logo, height: 44, alignment: pw.Alignment.centerLeft),
            pw.SizedBox(height: 6),
            pw.Text('Çek məlumatı', style: const pw.TextStyle(fontSize: 11)),
            pw.SizedBox(height: 14),
            pw.Divider(),
            row(_t('pdf.business'), t.businessName),
            row(_t('receipt.amount'), moneyText(t.gross)),
            if (t.eligible != null)
              row(_t('receipt.eligible'), moneyText(t.eligible)),
            row(
              _t('sheet.commission'),
              t.commission == null
                  ? _t('common.notCalculated')
                  : moneyText(t.commission),
            ),
            row(_t('receipt.status'), t.statusLabel),
            if (t.receiptRef.isNotEmpty) row(_t('receipt.receiptRef'), t.receiptRef),
            if (t.touristName.isNotEmpty) row(_t('receipt.tourist'), t.touristName),
            if (t.cardLast8.isNotEmpty) row(_t('scanner.card'), t.maskedCard),
            row(_t('receipt.date'), dateText(t.createdAt)),
            if (t.items.isNotEmpty) ...[
              pw.SizedBox(height: 10),
              pw.Text(_t('receipt.items'),
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 6),
              for (final item in t.items)
                row('${item.name} × ${item.quantity}', moneyText(item.total)),
            ],
            pw.SizedBox(height: 12),
            pw.Divider(),
            pw.Text(
              _t('pdf.note'),
              style: const pw.TextStyle(fontSize: 9),
            ),
          ],
        ),
      ),
    );
    return doc.save();
  }

  /// PDF-i hazırlayıb paylaşma/çap pəncərəsini açır.
  static Future<void> share(Txn t) async {
    final bytes = await build(t);
    await Printing.sharePdf(bytes: bytes, filename: 'cek-${t.id}.pdf');
  }
}
