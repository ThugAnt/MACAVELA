import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../core/app_settings.dart';

/// Yükləmə ekranının arxa fon şəkli.
///
/// Şəkil internetdən yüklənmir: tətbiqin içində hissələr kimi saxlanılır.
/// Hissələr ardıcıl birləşdiriləndə bir WebP şəkil alınır, ona görə şəkil
/// ekran açılan kimi görünür.
const List<String> kLoadingBackgroundParts = <String>[
  'assets/images/loading_bg_1.b64',
  'assets/images/loading_bg_2.b64',
  'assets/images/loading_bg_3.b64',
  'assets/images/loading_bg_4.b64',
  'assets/images/loading_bg_5.b64',
];

/// Fon şəklini yaddaşa oxuyur.
Future<Uint8List> loadLoadingBackground() async {
  final builder = BytesBuilder(copy: false);
  for (final path in kLoadingBackgroundParts) {
    final data = await rootBundle.load(path);
    builder.add(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  }
  return builder.takeBytes();
}

/// Tətbiq açılarkən göstərilən yükləmə ekranı.
///
/// Arxa fonda şəhər şəkli, mərkəzdə logo, altında faiz göstərilir.
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({
    super.key,
    required this.progress,
    this.background,
    this.error,
    this.onRetry,
  });

  /// 0.0 – 1.0 arası yükləmə gedişatı.
  final ValueNotifier<double> progress;

  /// Arxa fon şəkli. Boş olsa, rəngli fon göstərilir.
  final Uint8List? background;
  final Object? error;
  final VoidCallback? onRetry;

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  double _shown = 0;

  @override
  Widget build(BuildContext context) {
    final background = widget.background;
    return Scaffold(
      backgroundColor: const Color(0xFF04121F),
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (background == null)
            const _BackgroundFallback()
          else
            Image.memory(
              background,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => const _BackgroundFallback(),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.55),
                  Colors.black.withValues(alpha: 0.18),
                  Colors.black.withValues(alpha: 0.78),
                ],
                stops: const [0, 0.45, 1],
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Logo(),
                    const SizedBox(height: 10),
                    const Text(
                      'MACAVELA',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 7,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      context.tr('loading.tagline'),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontSize: 12,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 44),
                    if (widget.error != null)
                      _ErrorBox(
                        error: widget.error!,
                        onRetry: widget.onRetry,
                      )
                    else
                      ValueListenableBuilder<double>(
                        valueListenable: widget.progress,
                        builder: (context, value, _) {
                          return TweenAnimationBuilder<double>(
                            tween: Tween<double>(begin: _shown, end: value),
                            duration: const Duration(milliseconds: 373),
                            curve: Curves.easeOut,
                            onEnd: () => _shown = value,
                            builder: (context, shown, __) {
                              final percent = (shown * 100).round();
                              return Column(
                                children: [
                                  Text(
                                    '$percent%',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 42,
                                      fontWeight: FontWeight.w700,
                                      height: 1,
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: LinearProgressIndicator(
                                      value: shown,
                                      minHeight: 8,
                                      backgroundColor:
                                          Colors.white.withValues(alpha: 0.18),
                                      valueColor:
                                          const AlwaysStoppedAnimation<Color>(
                                        Color(0xFF35C4E8),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    context.tr('loading.loading'),
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.82),
                                      fontSize: 13,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ],
                              );
                            },
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BackgroundFallback extends StatelessWidget {
  const _BackgroundFallback();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF071B2E), Color(0xFF0B3550), Color(0xFF04121F)],
        ),
      ),
    );
  }
}

/// Yalnız ikon. Çərçivə yoxdur; ikon sonradan dəyişdirilə bilər.
class _Logo extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const Icon(
      Icons.travel_explore,
      color: Color(0xFFE7C46A),
      size: 88,
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.error, this.onRetry});

  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          context.tr('loading.failed'),
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.red.shade200, fontSize: 14),
        ),
        const SizedBox(height: 14),
        if (onRetry != null)
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: Text(context.tr('common.retry')),
          ),
      ],
    );
  }
}
