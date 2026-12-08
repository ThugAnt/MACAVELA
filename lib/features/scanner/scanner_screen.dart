import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../data/guide_profile.dart';
import '../../data/repository.dart';
import '../../data/scan_history.dart';
import '../../models/business.dart';
import 'nfc_reader.dart';
import 'qr_scanner_view.dart';
import 'scan_history_screen.dart';
import 'terminal_purchase.dart';
import 'terminal_receipt_sheet.dart';

/// "Kartım" və "Çeklər" arasındakı skaner bölməsi: NFC və kamera.
class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key, this.active = true});

  /// Skaner bölməsi ekranda görünəndə true olur. Kamera yalnız bu halda
  /// işləyir — digər bölmələrə keçəndə öz-özünə işə düşmür.
  final bool active;

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

enum _ScannerTab { nfc, camera }

class _ScannerScreenState extends State<ScannerScreen> {
  _ScannerTab _tab = _ScannerTab.nfc;

  NfcStatus? _nfcStatus;
  bool _reading = false;

  List<Business> _businesses = const <Business>[];
  int _purchaseIndex = 0;

  @override
  void initState() {
    super.initState();
    _checkNfc();
    _loadBusinesses();
  }

  Future<void> _checkNfc() async {
    final status = await NfcReader.status();
    if (!mounted) return;
    setState(() => _nfcStatus = status);
  }

  Future<void> _loadBusinesses() async {
    try {
      final list = await Repository.businesses();
      if (!mounted) return;
      setState(() => _businesses = list);
    } catch (_) {
      // Siyahı boş qalsa, kart oxunanda yenidən cəhd edilir.
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _readCard() async {
    if (_nfcStatus != NfcStatus.enabled) {
      final status = await NfcReader.status();
      if (!mounted) return;
      setState(() => _nfcStatus = status);
      if (status != NfcStatus.enabled) {
        _snack(_nfcStatusText(context));
        return;
      }
    }
    setState(() => _reading = true);
    try {
      await NfcReader.readOnce(
        onCard: () {
          if (!mounted) return;
          _onCardRead();
        },
        onError: (error) {
          if (!mounted) return;
          setState(() => _reading = false);
          _snack(context.tr('scanner.nfcFailed', {'error': '$error'}));
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _reading = false);
      _snack(context.tr('scanner.nfcFailed', {'error': '$e'}));
    }
  }

  Future<void> _stopReading() async {
    await NfcReader.stop();
    if (!mounted) return;
    setState(() => _reading = false);
  }

  Future<void> _onCardRead() async {
    await NfcReader.stop();
    if (!mounted) return;
    setState(() => _reading = false);
    await _showPurchase();
  }

  Future<void> _showPurchase() async {
    var list = _businesses;
    if (list.isEmpty) {
      try {
        list = await Repository.businesses();
        if (mounted) setState(() => _businesses = list);
      } catch (_) {
        // Aşağıdakı yoxlama istifadəçiyə mesaj göstərir.
      }
    }
    if (!mounted) return;
    if (list.isEmpty) {
      _snack(context.tr('scanner.noStore'));
      return;
    }

    final business = list[_purchaseIndex % list.length];
    _purchaseIndex++;
    final purchase = TerminalPurchase.demo(
      business: business,
      cardNumber: GuideProfile.current.cardNumber,
    );
    await ScanHistory.add(
      ScanEntry(
        id: 'nfc-${DateTime.now().microsecondsSinceEpoch}',
        kind: ScanKind.nfc,
        code: purchase.maskedCard,
        title: purchase.storeName,
        typeLabel: 'NFC',
        at: purchase.at,
      ),
    );
    if (!mounted) return;
    await showTerminalReceiptSheet(context, purchase);
  }

  String _nfcStatusText(BuildContext context) {
    final status = _nfcStatus;
    if (status == null) return context.tr('scanner.nfcChecking');
    return switch (status) {
      NfcStatus.enabled => context.tr('scanner.nfcReady'),
      NfcStatus.disabled => context.tr('scanner.nfcDisabled'),
      NfcStatus.unsupported => context.tr('scanner.nfcUnsupported'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
            child: Row(
              children: <Widget>[
                Icon(Icons.qr_code_scanner, color: scheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        context.tr('scanner.title'),
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        context.tr('scanner.subtitle'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: context.tr('scanner.history'),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ScanHistoryScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.history),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SegmentedButton<_ScannerTab>(
              segments: <ButtonSegment<_ScannerTab>>[
                ButtonSegment<_ScannerTab>(
                  value: _ScannerTab.nfc,
                  icon: const Icon(Icons.contactless_outlined),
                  label: Text(context.tr('scanner.tabNfc')),
                ),
                ButtonSegment<_ScannerTab>(
                  value: _ScannerTab.camera,
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: Text(context.tr('scanner.tabCamera')),
                ),
              ],
              selected: <_ScannerTab>{_tab},
              onSelectionChanged: (selection) {
                setState(() => _tab = selection.first);
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _tab == _ScannerTab.camera
                ? QrScannerView(active: widget.active)
                : _nfcTab(scheme),
          ),
        ],
      ),
    );
  }

  Widget _nfcTab(ColorScheme scheme) {
    final profile = GuideProfile.current;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: <Widget>[
        _NfcCard(
          cardNumber: profile.cardNumber,
          holder: profile.fullName,
        ),
        const SizedBox(height: 16),
        Card(
          child: ListTile(
            leading: Icon(Icons.nfc),
            title: Text(_nfcStatusText(context)),
            subtitle: Text(context.tr('scanner.noPayment')),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _reading ? _stopReading : _readCard,
          icon: _reading
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.contactless_outlined),
          label: Text(
            context.tr(_reading ? 'scanner.reading' : 'scanner.readCard'),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          context.tr('scanner.demoNote'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

/// NFC ödənişlərindəki kimi real kart görünüşü.
class _NfcCard extends StatelessWidget {
  const _NfcCard({required this.cardNumber, required this.holder});

  final String cardNumber;
  final String holder;

  String get _masked {
    final digits = cardNumber.replaceAll(RegExp(r'\D'), '');
    final last4 =
        digits.length >= 4 ? digits.substring(digits.length - 4) : digits;
    return '••••  ••••  ••••  $last4';
  }

  @override
  Widget build(BuildContext context) {
    final expiry = GuideValidity.validUntil.value;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFF0B1F3A), Color(0xFF24507A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Text(
                'MACAVELA',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2.5,
                ),
              ),
              const Spacer(),
              Icon(
                Icons.nfc,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 33,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  gradient: const LinearGradient(
                    colors: <Color>[Color(0xFFF2D27A), Color(0xFFC99A2E)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Icon(
                Icons.contactless_outlined,
                color: Colors.white.withValues(alpha: 0.85),
                size: 26,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            context.tr('scanner.cardNumber'),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 9,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _masked,
              maxLines: 1,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.6,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      context.tr('scanner.cardHolder'),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.6),
                        fontSize: 9,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      holder.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    context.tr('scanner.validThru'),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 9,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    cardExpiry(expiry),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}