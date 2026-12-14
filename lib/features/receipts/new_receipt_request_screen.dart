import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../data/receipt_requests_api.dart';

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

  String _fiscalId = '';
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
    _camera.stop();
    setState(() {
      _fiscalId = raw;
      _scanning = false;
    });
  }

  Future<void> _rescan() async {
    setState(() {
      _fiscalId = '';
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
      _snack('Kamera açılmadı: $e');
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _send() async {
    final fiscal = _fiscalId.trim();
    if (fiscal.isEmpty) {
      _snack('Əvvəlcə çekin QR kodunu oxudun.');
      return;
    }
    if (fiscal.length > 64) {
      _snack('Fiskal ID çox uzundur. QR kodu yenidən oxudun.');
      return;
    }
    if (_photo == null) {
      _snack('Çekin şəklini çəkin.');
      return;
    }
    final amount = double.tryParse(_amount.text.trim().replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      _snack('Yekun məbləği düzgün yazın.');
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
      _snack('Sorğu ${widget.businessName} mağazasına göndərildi.');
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
      appBar: AppBar(title: const Text('Çek sorğusu')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.storefront),
              title: Text(widget.businessName),
              subtitle: const Text('Sorğu bu mağazanın sahibinə göndərilir.'),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '1. Çekin QR kodunu oxudun',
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
                      child: const Text(
                        'Kameranı çekin QR koduna tutun',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (_fiscalId.isEmpty)
            Text(
              'QR kod oxunmayıb.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            )
          else
            Card(
              color: scheme.secondaryContainer,
              child: ListTile(
                leading: const Icon(Icons.qr_code_2),
                title: const Text('Fiskal ID'),
                subtitle: Text(
                  _fiscalId,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: TextButton(
                  onPressed: _rescan,
                  child: const Text('Yenidən'),
                ),
              ),
            ),
          const SizedBox(height: 20),
          Text(
            '2. Çekin şəklini çəkin',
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
            label: Text(_photo == null ? 'Şəkil çək' : 'Şəkli yenidən çək'),
          ),
          const SizedBox(height: 20),
          Text(
            '3. Yekun məbləğ',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Məbləğ (AZN)',
              prefixIcon: Icon(Icons.payments_outlined),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Qeyd (istəyə bağlı)',
              border: OutlineInputBorder(),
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
            label: const Text('Göndər'),
          ),
          const SizedBox(height: 10),
          Text(
            'Ödəniş tətbiqdən kənarda aparılır. Sahib təsdiqlədikdən sonra '
            'məbləği alıb "Aldım" düyməsini basın.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
