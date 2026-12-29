import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/app_settings.dart';
import '../../data/receipt_requests_api.dart';
import '../../models/receipt_qr.dart';
import '../../models/sb_models.dart';
import '../../core/ui_kit.dart';

/// Çek sorğusu: QR oxu → çekin şəkli → məbləğ → Göndər.
/// Sorğu seçilmiş mağazanın sahibinə gedir.
class NewReceiptRequestScreen extends StatefulWidget {
  const NewReceiptRequestScreen({
    super.key,
    required this.businessId,
    required this.businessName,
  });

  final String businessId;
  final String businessName;

  @override
  State<NewReceiptRequestScreen> createState() =>
      _NewReceiptRequestScreenState();
}

class _NewReceiptRequestScreenState extends State<NewReceiptRequestScreen> {
  final MobileScannerController _camera = MobileScannerController(
    formats: const <BarcodeFormat>[
      BarcodeFormat.qrCode,
      BarcodeFormat.microQrCode,
      BarcodeFormat.dataMatrix,
    ],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _note = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  ReceiptQrData _data = ReceiptQrData.empty;
  Uint8List? _photo;
  String _photoExt = 'jpg';
  bool _scanning = true;
  bool _busy = false;

  @override
  void dispose() {
    _camera.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (!_scanning) return;
    if (capture.barcodes.isEmpty) return;
    final raw = capture.barcodes.first.rawValue?.trim() ?? '';
    if (raw.isEmpty) return;
    final data = ReceiptQrData.parse(raw);
    if (data.isEmpty) return; // Çek kodu deyil — kamera işləməyə davam edir.
    _camera.stop();
    setState(() {
      _data = data;
      _scanning = false;
      final amount = data.amount;
      if (amount != null && _amount.text.trim().isEmpty) {
        _amount.text = amount.toStringAsFixed(2);
      }
    });
  }

  Future<void> _rescan() async {
    setState(() {
      _data = ReceiptQrData.empty;
      _scanning = true;
    });
    try {
      await _camera.start();
    } catch (_) {
      // Kamera artıq işləyir.
    }
  }

  Future<void> _takePhoto() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final dot = file.name.lastIndexOf('.');
      setState(() {
        _photo = bytes;
        _photoExt = dot < 0 ? 'jpg' : file.name.substring(dot + 1);
      });
    } catch (e) {
      _snack(context.tr('req.cameraFailed', {'error': '$e'}));
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _send() async {
    final fiscal = _data.fiscalId.trim();
    if (fiscal.isEmpty) {
      _snack(context.tr('req.scanQrFirst'));
      return;
    }
    if (fiscal.length > 64) {
      _snack(context.tr('req.fiscalTooLong'));
      return;
    }
    if (_photo == null) {
      _snack(context.tr('req.takePhoto'));
      return;
    }
    final amount = double.tryParse(_amount.text.trim().replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      _snack(context.tr('req.invalidTotal'));
      return;
    }

    setState(() => _busy = true);
    try {
      final url = await ReceiptRequestsApi.uploadReceipt(
        _photo!,
        extension: _photoExt,
      );
      await ReceiptRequestsApi.create(
        businessId: widget.businessId,
        fiscalId: fiscal,
        amount: amount,
        imageUrl: url,
        note: _note.text,
      );
      if (!mounted) return;
      _snack(context.tr('req.sent', {'store': widget.businessName}));
      Navigator.of(context).pop(true);
    } catch (e) {
      _snack(ReceiptRequestsApi.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('req.title'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          LuxuryCard(padding: EdgeInsets.zero, 
            child: ListTile(
              leading: const Icon(Icons.storefront),
              title: Text(widget.businessName),
              subtitle: Text(context.tr('req.subtitle')),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            context.tr('req.step1'),
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 260,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MobileScanner(controller: _camera, onDetect: _onDetect),
                  if (!_scanning)
                    ColoredBox(
                      color: scheme.surfaceContainerHighest,
                      child: const Center(
                        child: Icon(Icons.qr_code_2, size: 64),
                      ),
                    ),
                  if (_scanning)
                    Container(
                      alignment: Alignment.bottomCenter,
                      color: Colors.black38,
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        context.tr('req.cameraHint'),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (_data.isEmpty)
            Text(
              context.tr('req.qrNotRead'),
              style: TextStyle(color: scheme.onSurfaceVariant),
            )
          else
            _ReceiptDataCard(
              businessName: widget.businessName,
              data: _data,
              onRescan: _rescan,
            ),
          const SizedBox(height: 20),
          Text(
            context.tr('req.step2'),
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (_photo != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.memory(
                _photo!,
                height: 200,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : _takePhoto,
            icon: const Icon(Icons.photo_camera_outlined),
            label: Text(context.tr(
                _photo == null ? 'req.takeShot' : 'req.retakeShot')),
          ),
          const SizedBox(height: 20),
          Text(
            context.tr('req.step3'),
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: context.tr('cashout.amount'),
              prefixIcon: const Icon(Icons.payments_outlined),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: context.tr('req.note'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: _busy ? null : _send,
            icon: _busy
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send),
            label: Text(context.tr('common.send')),
          ),
          const SizedBox(height: 10),
          Text(
            context.tr('req.paymentNote'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// QR-dən avtomatik oxunan çek məlumatları — çek görünüşündə.
class _ReceiptDataCard extends StatelessWidget {
  const _ReceiptDataCard({
    required this.businessName,
    required this.data,
    required this.onRescan,
  });

  final String businessName;
  final ReceiptQrData data;
  final VoidCallback onRescan;

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 96,
              child: Text(
                label,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.secondaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.receipt_long_outlined, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.tr('req.qrReceipt'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              TextButton(
                  onPressed: onRescan,
                  child: Text(context.tr('common.retry'))),
            ],
          ),
          _row(context.tr('receipt.store'), businessName),
          _row(context.tr('receipt.fiscalId'), data.fiscalId),
          _row(
            context.tr('receipt.amount'),
            data.amount == null
                ? context.tr('req.amountNoQr')
                : moneyText(data.amount),
          ),
          _row(
            context.tr('receipt.date'),
            data.issuedAt == null
                ? context.tr('req.notInQr')
                : dateText(data.issuedAt),
          ),
          const SizedBox(height: 6),
          Text(
            context.tr('req.qrNote'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
