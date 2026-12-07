import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/app_settings.dart';

/// Kamera ilə QR kod oxuyucu: çərçivə, işıq düyməsi və nəticə kartı.
class QrScannerView extends StatefulWidget {
  const QrScannerView({super.key});

  @override
  State<QrScannerView> createState() => _QrScannerViewState();
}

class _QrScannerViewState extends State<QrScannerView> {
  MobileScannerController? _camera;
  bool _torch = false;
  bool _handling = false;
  String? _code;

  @override
  void initState() {
    super.initState();
    _camera = MobileScannerController(autoStart: true);
  }

  @override
  void dispose() {
    _camera?.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handling) return;
    final barcodes = capture.barcodes;
    final raw = barcodes.isEmpty ? null : barcodes.first.rawValue;
    if (raw == null || raw.trim().isEmpty) return;

    _handling = true;
    await _camera?.stop();
    if (!mounted) return;
    setState(() => _code = raw.trim());
  }

  Future<void> _rescan() async {
    if (!mounted) return;
    setState(() {
      _handling = false;
      _code = null;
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
                child: Card(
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
                            Text(
                              context.tr('scanner.qrDetected'),
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SelectableText(
                          _code!,
                          maxLines: 4,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: _rescan,
                            icon: const Icon(Icons.refresh),
                            label: Text(context.tr('scanner.scanAgain')),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Kamera görüntüsünün üstünə skaner proqramlarındakı kimi
/// 90 dərəcəlik künclərdən ibarət çərçivə çəkir.
class _ScanFramePainter extends CustomPainter {
  const _ScanFramePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height) * 0.72;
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