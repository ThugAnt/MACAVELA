import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show ByteData, rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/app_settings.dart';
import '../../core/money.dart';
import '../../models/guide_transaction.dart';

/// Çekləri PDF faylı kimi hazırlayır və yükləmək üçün paylaşma pəncərəsini açır.
class ReceiptPdf {
  ReceiptPdf._();

  static pw.Font? _font;

  /// Azərbaycan və rus hərflərini dəstəkləyən yığcam şrift.
  /// Şrift baytları bazada əlifba-rəqəm mətn kimi saxlanılır.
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

  static Future<Uint8List> build({
    required List<GuideTransaction> receipts,
    required AppLanguage language,
  }) async {
    final theme = await _theme();
    String t(String key, [Map<String, String>? values]) =>
        AppStrings.lookup(language, key, values);

    final doc = pw.Document(theme: theme);
    final logoData = await rootBundle
        .load('assets/images/macavela_full_logo_transparent.png');
    final logo = pw.MemoryImage(logoData.buffer.asUint8List());
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            '${context.pageNumber} / ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
          ),
        ),
        build: (context) => [
          pw.Image(logo, height: 48, alignment: pw.Alignment.centerLeft),
          pw.SizedBox(height: 6),
          pw.Text(
            t('pdf.subtitle'),
            style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 18),
          for (final receipt in receipts) ...[
            _receiptBlock(receipt, t),
            pw.SizedBox(height: 14),
          ],
        ],
      ),
    );
    return doc.save();
  }

  static pw.Widget _receiptBlock(
    GuideTransaction receipt,
    String Function(String key, [Map<String, String>? values]) t,
  ) {
    final details = <List<String>>[
      [t('receipt.store'), receipt.businessName],
      [t('receipt.number'), receipt.id.toUpperCase()],
      [t('receipt.date'), formatDateTime(receipt.createdAt)],
      if (receipt.touristName.isNotEmpty)
        [t('receipt.tourist'), receipt.touristName],
      if (receipt.cardLast8.isNotEmpty)
        [t('receipt.card'), receipt.maskedCard],
      [t('receipt.status'), t(receipt.statusKey)],
    ];

    return pw.Container(
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey400),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Text(
                  receipt.businessName,
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Text(
                receipt.grossAmount.toString(),
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          for (final row in details)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 3),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.SizedBox(
                    width: 130,
                    child: pw.Text(
                      row[0],
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Text(
                      row[1],
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                  ),
                ],
              ),
            ),
          if (receipt.items.isNotEmpty) ...[
            pw.SizedBox(height: 6),
            pw.Container(height: 0.6, color: PdfColors.grey400),
            pw.SizedBox(height: 6),
            pw.Text(
              t('receipt.items'),
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            for (final item in receipt.items)
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 3),
                child: pw.Row(
                  children: [
                    pw.Expanded(
                      child: pw.Text(
                        item.name,
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ),
                    pw.Text(
                      t('receipt.qty', {'qty': '${item.quantity}'}),
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey700,
                      ),
                    ),
                    pw.SizedBox(width: 10),
                    pw.SizedBox(
                      width: 80,
                      child: pw.Text(
                        item.total.toString(),
                        textAlign: pw.TextAlign.right,
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ),
                  ],
                ),
              ),
            pw.SizedBox(height: 2),
            pw.Container(height: 0.6, color: PdfColors.grey400),
            pw.SizedBox(height: 6),
            _totalLine(t('receipt.subtotal'), receipt.itemsTotal.toString()),
          ],
          _totalLine(t('receipt.total'), receipt.grossAmount.toString()),
          _totalLine(
            t('receipt.earning'),
            receipt.commission?.toString() ?? '—',
            bold: true,
          ),
        ],
      ),
    );
  }

  static pw.Widget _totalLine(String label, String value, {bool bold = false}) {
    final style = pw.TextStyle(
      fontSize: 10,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
    );
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 3),
      child: pw.Row(
        children: [
          pw.Expanded(child: pw.Text(label, style: style)),
          pw.Text(value, style: style),
        ],
      ),
    );
  }

  /// PDF-i hazırlayır və yükləmə/paylaşma pəncərəsini açır.
  static Future<void> share({
    required List<GuideTransaction> receipts,
    required AppLanguage language,
    required String filename,
  }) async {
    final bytes = await build(receipts: receipts, language: language);
    await Printing.sharePdf(bytes: bytes, filename: filename);
  }
}
