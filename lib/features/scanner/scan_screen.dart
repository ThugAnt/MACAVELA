import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/scan_history.dart';
import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';
import '../map/purchase_sheet.dart';
import 'nfc_reader.dart';
import 'qr_content.dart';
import 'scan_history_screen.dart';

/// Skaner: QR/barkod kamera ilə, NFC kart isə telefonu yaxınlaşdırmaqla.
/// Bütün nəticələr real Supabase məlumatı ilə işləyir.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, required this.readOnly});

  final bool readOnly;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

enum _ScanTab { camera, nfc }

class _ScanScreenState extends State<ScanScreen> {
  _ScanTab _tab = _ScanTab.camera;

  MobileScannerController? _camera;
  bool _handling = false;
  bool _torch = false;

  String? _code;
  String _format = '';
  QrContent? _content;
  Biz? _store;
  Txn? _receipt;
  bool _looking = false;

  NfcStatus? _nfcStatus;
  bool _reading = false;

  List<Biz> _businesses = const [];

  @override
  void initState() {
    super.initState();
    _camera = MobileScannerController(
      autoStart: true,
      formats: const [
        BarcodeFormat.qrCode,
        BarcodeFormat.microQrCode,
        BarcodeFormat.aztec,
        BarcodeFormat.dataMatrix,
        BarcodeFormat.pdf417,
        BarcodeFormat.code128,
        BarcodeFormat.code39,
        BarcodeFormat.ean13,
        BarcodeFormat.ean8,
        BarcodeFormat.itf14,
        BarcodeFormat.upcA,
        BarcodeFormat.upcE,
      ],
      detectionSpeed: DetectionSpeed.noDuplicates,
    );
    _checkNfc();
    _loadBusinesses();
  }

  @override
  void dispose() {
    _camera?.dispose();
    NfcReader.stop();
    super.dispose();
  }

  Future<void> _loadBusinesses() async {
    try {
      final list = await Api.businesses();
      if (!mounted) return;
      setState(() => _businesses = list);
    } catch (_) {
      // Siyahı sonra yenidən yüklənir.
    }
  }

  Future<void> _checkNfc() async {
    final status = await NfcReader.status();
    if (!mounted) return;
    setState(() => _nfcStatus = status);
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handling) return;
    final barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;
    final raw = barcodes.first.rawValue;
    if (raw == null || raw.trim().isEmpty) return;

    _handling = true;
    await _camera?.stop();
    if (!mounted) return;

    final content = QrContent.parse(raw);
    setState(() {
      _code = raw.trim();
      _format = barcodeFormatLabel(barcodes.first.format.name);
      _content = content;
      _store = null;
      _receipt = null;
      _looking = true;
    });

    try {
      if (content.kind == QrContentKind.store) {
        final id = content.storeId ?? '';
        final list = _businesses.isEmpty ? await Api.businesses() : _businesses;
        if (mounted) setState(() => _businesses = list);
        final match =
            list.where((b) => b.id.toLowerCase() == id.toLowerCase());
        if (mounted) {
          setState(() => _store = match.isEmpty ? null : match.first);
        }
      } else if (content.kind == QrContentKind.receipt) {
        final txn = await Api.transactionById(content.receiptId ?? '');
        if (mounted) setState(() => _receipt = txn);
      }
    } catch (_) {
      _snack('Kod oxundu, amma məlumat tapılmadı.');
    } finally {
      if (mounted) setState(() => _looking = false);
    }

    await _remember(
      _store?.name ?? _receipt?.businessName ?? content.typeLabelLocal,
    );
  }

  Future<void> _remember(String title) async {
    final raw = _code;
    if (raw == null) return;
    await ScanHistory.add(
      ScanEntry(
        id: 'qr-${DateTime.now().microsecondsSinceEpoch}',
        kind: ScanKind.qr,
        code: raw,
        title: title,
        typeLabel: _format,
        at: DateTime.now(),
      ),
    );
  }

  Future<void> _rescan() async {
    setState(() {
      _handling = false;
      _code = null;
      _content = null;
      _store = null;
      _receipt = null;
      _format = '';
    });
    try {
      await _camera?.start();
    } catch (_) {
      _snack('Kamera açılmadı. İcazəni yoxlayın.');
    }
  }

  Future<void> _toggleTorch() async {
    try {
      await _camera?.toggleTorch();
      if (!mounted) return;
      setState(() => _torch = !_torch);
    } catch (_) {
      // Kamera işığı olmayan cihaz.
    }
  }

  Future<void> _readCard() async {
    setState(() => _reading = true);
    try {
      await NfcReader.readOnce(
        onCard: () {
          if (!mounted) return;
          _onCardRead();
        },
        onError: (e) {
          if (!mounted) return;
          setState(() => _reading = false);
          _snack('Kart oxunmadı: $e');
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _reading = false);
      _snack('Kart oxunmadı: $e');
    }
  }

  Future<void> _stopCard() async {
    await NfcReader.stop();
    if (!mounted) return;
    setState(() => _reading = false);
  }

  Future<void> _onCardRead() async {
    await NfcReader.stop();
    if (!mounted) return;
    setState(() => _reading = false);

    var list = _businesses;
    if (list.isEmpty) {
      try {
        list = await Api.businesses();
        if (mounted) setState(() => _businesses = list);
      } catch (_) {
        // Aşağıda xəta göstərilir.
      }
    }
    if (!mounted) return;
    if (list.isEmpty) {
      _snack('Aktiv obyekt tapılmadı.');
      return;
    }

    final picked = await showModalBottomSheet<Biz>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(
              title: Text('Kart oxundu'),
              subtitle: Text('Alışı hansı obyektdə qeydə alırsınız?'),
            ),
            const Divider(height: 1),
            for (final b in list)
              ListTile(
                leading: const Icon(Icons.storefront_outlined),
                title: Text(b.name),
                subtitle: Text(b.address),
                onTap: () => Navigator.of(context).pop(b),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;

    await ScanHistory.add(
      ScanEntry(
        id: 'nfc-${DateTime.now().microsecondsSinceEpoch}',
        kind: ScanKind.nfc,
        code: 'NFC',
        title: picked.name,
        typeLabel: 'NFC',
        at: DateTime.now(),
      ),
    );
    final ok = await showPurchaseSheet(
      context,
      picked,
      readOnly: widget.readOnly,
    );
    if (ok == true && mounted) {
      _snack('Alış sorğusu göndərildi. Təsdiq gözləyir.');
    }
  }

  Future<void> _openStoreSheet(Biz biz) async {
    final ok = await showPurchaseSheet(
      context,
      biz,
      readOnly: widget.readOnly,
    );
    if (ok == true && mounted) {
      _rescan();
      _snack('Alış sorğusu göndərildi. Təsdiq gözləyir.');
    }
  }

  Future<void> _openLink(String link) async {
    final uri = Uri.tryParse(link);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) _snack('Linki açmaq alınmadı.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Skaner'),
        actions: [
          IconButton(
            tooltip: 'Skan tarixçəsi',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ScanHistoryScreen()),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SegmentedButton<_ScanTab>(
              segments: const [
                ButtonSegment(
                  value: _ScanTab.camera,
                  icon: Icon(Icons.qr_code_scanner),
                  label: Text('Kamera'),
                ),
                ButtonSegment(
                  value: _ScanTab.nfc,
                  icon: Icon(Icons.contactless_outlined),
                  label: Text('NFC'),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: (value) async {
                if (_tab == _ScanTab.nfc) {
                  await NfcReader.stop();
                  if (mounted) setState(() => _reading = false);
                }
                setState(() => _tab = value.first);
                if (_tab == _ScanTab.camera && _content == null) {
                  _camera?.start();
                } else {
                  _camera?.stop();
                }
              },
            ),
          ),
          Expanded(
            child: _tab == _ScanTab.camera
                ? _cameraTab(context)
                : _nfcTab(context),
          ),
        ],
      ),
    );
  }

  Widget _cameraTab(BuildContext context) {
    if (_content != null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [_resultCard(context)],
      );
    }
    return Stack(
      children: [
        MobileScanner(controller: _camera, onDetect: _onDetect),
        Positioned(
          left: 16,
          right: 16,
          bottom: 16,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(Icons.qr_code_scanner),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Obyektin QR kodunu və ya mağaza barkodunu kamera qarşısına tutun.',
                    ),
                  ),
                  IconButton(
                    tooltip: 'İşıq',
                    onPressed: _toggleTorch,
                    icon: Icon(_torch ? Icons.flash_on : Icons.flash_off),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _resultCard(BuildContext context) {
    final content = _content!;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: scheme.primaryContainer,
                  child:
                      Icon(Icons.qr_code_2, color: scheme.onPrimaryContainer),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    content.typeLabelLocal,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Yenidən skan et',
                  onPressed: _rescan,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SelectableText(
              _code ?? '',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (_looking) ...[
              const SizedBox(height: 14),
              const Center(child: CircularProgressIndicator()),
            ],
            if (_store != null) ...[
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 14),
              Text(_store!.name,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('${_store!.categoryLabel} · ${_store!.address}'),
              _kv('Komissiya', _store!.commissionLabel),
              if (_store!.workingHours.isNotEmpty)
                _kv('İş saatı', _store!.workingHours),
              if (_store!.phone.isNotEmpty) _kv('Telefon', _store!.phone),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: widget.readOnly
                      ? null
                      : () => _openStoreSheet(_store!),
                  icon: const Icon(Icons.add_shopping_cart),
                  label: Text(widget.readOnly
                      ? 'Hesab təsdiqlənməyib'
                      : 'Alış qeydə al'),
                ),
              ),
            ],
            if (_receipt != null) ...[
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 14),
              Text(_receipt!.businessName,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700)),
              _kv('Məbləğ', moneyText(_receipt!.gross)),
              _kv('Status', _receipt!.statusLabel),
              if (_receipt!.receiptRef.isNotEmpty)
                _kv('Qəbz', _receipt!.receiptRef),
              if (_receipt!.touristName.isNotEmpty)
                _kv('Turist', _receipt!.touristName),
              if (_receipt!.cardLast8.isNotEmpty)
                _kv('Kart', _receipt!.maskedCard),
              _kv('Tarix', dateText(_receipt!.createdAt)),
              _kv(
                'Komissiya',
                _receipt!.commission == null
                    ? 'Hələ hesablanmayıb'
                    : moneyText(_receipt!.commission),
              ),
            ],
            if (content.kind == QrContentKind.store && _store == null) ...[
              const SizedBox(height: 12),
              const Text('Bu koda uyğun aktiv obyekt tapılmadı.'),
            ],
            if (content.kind == QrContentKind.receipt && _receipt == null) ...[
              const SizedBox(height: 12),
              const Text('Bu koda uyğun çek tapılmadı.'),
            ],
            if (content.kind != QrContentKind.store &&
                content.kind != QrContentKind.receipt &&
                !_looking) ...[
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (content.link != null)
                    FilledButton.tonalIcon(
                      onPressed: () => _openLink(content.link!),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Linki aç'),
                    ),
                  if (content.kind == QrContentKind.phone)
                    FilledButton.tonalIcon(
                      onPressed: () => _openLink('tel:${content.raw}'),
                      icon: const Icon(Icons.call),
                      label: const Text('Zəng et'),
                    ),
                  if (content.kind == QrContentKind.email)
                    FilledButton.tonalIcon(
                      onPressed: () => _openLink('mailto:${content.raw}'),
                      icon: const Icon(Icons.mail_outline),
                      label: const Text('E-poçt yaz'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _nfcTab(BuildContext context) {
    final status = _nfcStatus;
    final text = switch (status) {
      NfcStatus.enabled => 'NFC hazırdır.',
      NfcStatus.disabled => 'NFC söndürülüb. Telefon ayarlarından açın.',
      NfcStatus.unsupported => 'Bu cihazda NFC yoxdur.',
      null => 'NFC yoxlanılır...',
    };
    final enabled = status == NfcStatus.enabled;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Icon(
                  status == NfcStatus.enabled
                      ? Icons.contactless
                      : Icons.contactless_outlined,
                  size: 64,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 14),
                Text(text, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: !enabled || _reading ? null : _readCard,
                    icon: Icon(_reading ? Icons.hourglass_top : Icons.nfc),
                    label: Text(_reading ? 'Kart gözlənilir...' : 'Kartı oxu'),
                  ),
                ),
                if (_reading) ...[
                  const SizedBox(height: 12),
                  const LinearProgressIndicator(),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _stopCard,
                    child: const Text('Dayandır'),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  'Kartı telefonun arxasına yaxınlaşdırın. Oxunduqdan sonra '
                  'obyekti seçib alışı qeydə ala bilərsiniz.',
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const ScanHistoryScreen(),
            ),
          ),
          icon: const Icon(Icons.history),
          label: const Text('Skan tarixçəsi'),
        ),
      ],
    );
  }

  Widget _kv(String key, String value) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(key,
                  style: TextStyle(color: Theme.of(context).hintColor)),
            ),
            Flexible(
              child: Text(value,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  textAlign: TextAlign.right),
            ),
          ],
        ),
      );
}

extension on QrContent {
  String get typeLabelLocal {
    return switch (kind) {
      QrContentKind.link => 'Keçid (link)',
      QrContentKind.store => 'Obyekt kodu',
      QrContentKind.receipt => 'Çek kodu',
      QrContentKind.wifi => 'Wi-Fi',
      QrContentKind.contact => 'Kontakt',
      QrContentKind.phone => 'Telefon nömrəsi',
      QrContentKind.email => 'E-poçt',
      QrContentKind.text => 'Mətn',
    };
  }
}
