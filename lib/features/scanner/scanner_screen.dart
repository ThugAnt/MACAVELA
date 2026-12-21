import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/app_theme.dart';
import '../../core/ui_kit.dart';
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
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Row(
              children: <Widget>[
                const IconBadge(icon: Icons.qr_code_scanner, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        context.tr('scanner.title'),
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        context.tr('scanner.subtitle'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Material(
                  color: const Color(0x0DFFFFFF),
                  shape: const CircleBorder(
                    side: BorderSide(color: LuxuryColors.cardBorder),
                  ),
                  child: IconButton(
                    tooltip: context.tr('scanner.history'),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ScanHistoryScreen(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.history, size: 20),
                  ),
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
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
      children: <Widget>[
        _NfcCard(
          cardNumber: profile.cardNumber,
          holder: profile.fullName,
        ),
        const SizedBox(height: 16),
        LuxuryCard(
          padding: EdgeInsets.zero,
          child: LuxuryRow(
            icon: Icons.nfc,
            title: _nfcStatusText(context),
            subtitle: context.tr('scanner.noPayment'),
          ),
        ),
        const SizedBox(height: 14),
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

    return NavyCardSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Text(
                'MACAVELA',
                style: TextStyle(
                  color: LuxuryColors.goldSoft,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.6,
                  fontSize: 13,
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
              const CardChip(width: 44, height: 33),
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