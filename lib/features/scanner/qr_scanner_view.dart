import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_settings.dart';
import '../../data/repository.dart';
import '../../data/scan_history.dart';
import '../../models/business.dart';
import '../../models/guide_transaction.dart';
import '../archive/receipt_detail_screen.dart';
import 'qr_content.dart';
import '../../core/ui_kit.dart';

/// Kamera ilə QR/barkod oxuyucu: çərçivə, işıq düyməsi,
/// kodun mənası və nəticə kartı.
class QrScannerView extends StatefulWidget {
  const QrScannerView({super.key, this.active = true});

  /// Kamera yalnız bu ekran görünəndə işləyir.
  final bool active;

  @override
  State<QrScannerView> createState() => _QrScannerViewState();
}

class _QrScannerViewState extends State<QrScannerView> {
  /// Həm 2D (QR, Data Matrix, Aztec, PDF-417), həm də mağaza
  /// barkodları (EAN, UPC, Code-128) oxunur.
  static const List<BarcodeFormat> _formats = <BarcodeFormat>[
    BarcodeFormat.qrCode,
    BarcodeFormat.microQrCode,
    BarcodeFormat.aztec,
    BarcodeFormat.dataMatrix,
    BarcodeFormat.pdf417,
    BarcodeFormat.code128,
    BarcodeFormat.code39,
    BarcodeFormat.code93,
    BarcodeFormat.codabar,
    BarcodeFormat.ean13,
    BarcodeFormat.ean8,
    BarcodeFormat.itf14,
    BarcodeFormat.upcA,
    BarcodeFormat.upcE,
  ];

  MobileScannerController? _camera;
  bool _torch = false;
  bool _handling = false;
  String? _code;
  String _format = '';
  QrContent? _content;
  Business? _store;
  GuideTransaction? _receipt;

  @override
  void initState() {
    super.initState();
    _camera = MobileScannerController(
      autoStart: widget.active,
      formats: _formats,
      detectionSpeed: DetectionSpeed.noDuplicates,
    );
  }

  @override
  void didUpdateWidget(QrScannerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active == widget.active) return;
    if (widget.active) {
      if (_code == null) _camera?.start();
    } else {
      _camera?.stop();
    }
  }

  @override
  void dispose() {
    _camera?.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handling) return;
    final barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;
    final barcode = barcodes.first;
    final raw = barcode.rawValue;
    if (raw == null || raw.trim().isEmpty) return;

    _handling = true;
    await _camera?.stop();
    if (!mounted) return;

    final content = QrContent.parse(raw);
    final label = barcodeFormatLabel(barcode.format.name);
    setState(() {
      _code = raw.trim();
      _format = label;
      _content = content;
      _store = null;
      _receipt = null;
    });

    await _resolve(content, raw.trim(), label);
  }

  /// QR məzmununa uyğun mağaza və ya çek tapılır.
  Future<void> _resolve(QrContent content, String raw, String label) async {
    if (content.kind != QrContentKind.store &&
        content.kind != QrContentKind.receipt) {
      await _remember(content, context.tr(content.typeKey), label, raw);
      return;
    }
    try {
      if (content.kind == QrContentKind.store) {
        final list = await Repository.businesses();
        final id = content.storeId?.toLowerCase();
        final match = list.where(
          (b) => b.id.toLowerCase() == id,
        );
        if (!mounted) return;
        final store = match.isEmpty ? null : match.first;
        setState(() => _store = store);
        await _remember(
          content,
          store?.name ?? '${context.tr('scanner.qrTypeStore')} '
              '${content.storeId}',
          label,
          raw,
        );
      } else {
        final list = await Repository.transactions();
        final id = (content.receiptId ?? '').toLowerCase();
        final match = list.where(
          (t) => t.id.toLowerCase() == id,
        );
        if (!mounted) return;
        final receipt = match.isEmpty ? null : match.first;
        setState(() => _receipt = receipt);
        await _remember(
          content,
          receipt?.businessName ?? '${context.tr('scanner.qrTypeReceipt')} '
              '${content.receiptId}',
          label,
          raw,
        );
      }
    } catch (_) {
      await _remember(
        content,
        context.tr(content.typeKey),
        label,
        raw,
      );
    }
  }

  Future<void> _remember(
    QrContent content,
    String title,
    String label,
    String raw,
  ) async {
    if (!mounted) return;
    await ScanHistory.add(
      ScanEntry(
        id: 'scan-${DateTime.now().microsecondsSinceEpoch}',
        kind: ScanKind.qr,
        code: raw,
        title: title,
        typeLabel: label,
        at: DateTime.now(),
      ),
    );
  }

  Future<void> _rescan() async {
    if (!mounted) return;
    setState(() {
      _handling = false;
      _code = null;
      _content = null;
      _store = null;
      _receipt = null;
    });
    await _camera?.start();
  }

  Future<void> _toggleTorch() async {
    try {
      await _camera?.toggleTorch();
      if (!mounted) return;
      setState(() => _torch = !_torch);
    } catch (_) {
      // İşığı olmayan cihazlarda düymə sadəcə heç nə etmir.
    }
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.tr('scanner.copied'))),
    );
  }

  Future<void> _openLink(String link) async {
    final uri = Uri.tryParse(link);
    if (uri == null) return;
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('scanner.openLinkFailed'))),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('scanner.openLinkFailed'))),
      );
    }
  }

  void _openReceipt(GuideTransaction receipt) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReceiptDetailScreen(transaction: receipt),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            MobileScanner(
              controller: _camera,
              fit: BoxFit.cover,
              onDetect: _onDetect,
              errorBuilder: (context, error) => ColoredBox(
                color: scheme.surfaceContainerHighest,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.no_photography_outlined,
                          size: 40,
                          color: scheme.error,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          context.tr('scanner.cameraDenied'),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _ScanFramePainter()),
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: IconButton.filledTonal(
                tooltip: context.tr(
                  _torch ? 'scanner.torchOff' : 'scanner.torchOn',
                ),
                onPressed: _toggleTorch,
                icon: Icon(
                  _torch ? Icons.flashlight_on : Icons.flashlight_off,
                ),
              ),
            ),
            if (_code == null)
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: Text(
                  context.tr('scanner.cameraHint'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    shadows: <Shadow>[
                      Shadow(color: Colors.black54, blurRadius: 6),
                    ],
                  ),
                ),
              )
            else
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: _resultCard(context, scheme),
              ),
          ],
        ),
      ),
    );
  }

  Widget _resultCard(BuildContext context, ColorScheme scheme) {
    final content = _content;
    final store = _store;
    final receipt = _receipt;

    return LuxuryCard(padding: EdgeInsets.zero, 
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.qr_code_2, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.tr('scanner.qrDetected'),
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                if (_format.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _format,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: scheme.onSecondaryContainer,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
              ],
            ),
            if (content != null) ...<Widget>[
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  Icon(
                    _iconFor(content.kind),
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      context.tr(content.typeKey),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                ],
              ),
            ],
            if (store != null) ...<Widget>[
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      store.name,
                      style: TextStyle(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${store.category} • ${store.address} • '
                      '${context.tr('sheet.commission')}: '
                      '${store.commissionText}',
                      style: TextStyle(
                        color: scheme.onPrimaryContainer,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (receipt != null) ...<Widget>[
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      receipt.businessName,
                      style: TextStyle(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${receipt.grossAmount} • ${receipt.commission ?? '—'}',
                      style: TextStyle(
                        color: scheme.onPrimaryContainer,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 76),
              child: SingleChildScrollView(
                child: SelectableText(
                  _code!,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 4,
              children: <Widget>[
                if (content?.link != null)
                  TextButton.icon(
                    onPressed: () => _openLink(content!.link!),
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: Text(context.tr('scanner.openLink')),
                  ),
                if (receipt != null)
                  TextButton.icon(
                    onPressed: () => _openReceipt(receipt),
                    icon: const Icon(Icons.receipt_long, size: 18),
                    label: Text(context.tr('scanner.openReceipt')),
                  ),
                TextButton.icon(
                  onPressed: () => _copy(_code!),
                  icon: const Icon(Icons.copy_all_outlined, size: 18),
                  label: Text(context.tr('scanner.copy')),
                ),
                TextButton.icon(
                  onPressed: _rescan,
                  icon: const Icon(Icons.refresh),
                  label: Text(context.tr('scanner.scanAgain')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconFor(QrContentKind kind) => switch (kind) {
        QrContentKind.link => Icons.link,
        QrContentKind.store => Icons.storefront_outlined,
        QrContentKind.receipt => Icons.receipt_long,
        QrContentKind.wifi => Icons.wifi,
        QrContentKind.contact => Icons.contact_page_outlined,
        QrContentKind.phone => Icons.call_outlined,
        QrContentKind.email => Icons.mail_outline,
        QrContentKind.text => Icons.text_snippet_outlined,
      };
}

/// Kamera görüntüsünün üstünə skaner proqramlarındakı kimi
/// 90 dərəcəlik künclərdən ibarət çərçivə çəkir.
class _ScanFramePainter extends CustomPainter {
  const _ScanFramePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final side = (size.width < size.height ? size.width : size.height) * 0.72;
    final rect = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: side,
      height: side,
    );

    final outside = Path()
      ..addRect(Offset.zero & size)
      ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(18)))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(
      outside,
      Paint()..color = Colors.black.withValues(alpha: 0.45),
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(18)),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    final arm = side * 0.22;
    final corners = Path()
      ..moveTo(rect.left, rect.top + arm)
      ..lineTo(rect.left, rect.top)
      ..lineTo(rect.left + arm, rect.top)
      ..moveTo(rect.right - arm, rect.top)
      ..lineTo(rect.right, rect.top)
      ..lineTo(rect.right, rect.top + arm)
      ..moveTo(rect.right, rect.bottom - arm)
      ..lineTo(rect.right, rect.bottom)
      ..lineTo(rect.right - arm, rect.bottom)
      ..moveTo(rect.left + arm, rect.bottom)
      ..lineTo(rect.left, rect.bottom)
      ..lineTo(rect.left, rect.bottom - arm);

    canvas.drawPath(
      corners,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_ScanFramePainter oldDelegate) => false;
}
