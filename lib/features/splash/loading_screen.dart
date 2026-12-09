import 'package:flutter/material.dart';

/// Yükləmə ekranının arxa fon şəkli (serverdə saxlanılır).
const String kLoadingBackground =
    'https://bxbitbjvwzozhqkspcxi.supabase.co/storage/v1/object/public/'
    'business-images/app/loading_bg.jpg';

/// Tətbiq açılarkən göstərilən yükləmə ekranı.
///
/// Arxa fonda şəhər şəkli, mərkəzdə logo, altında faiz göstərilir.
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({
    super.key,
    required this.progress,
    this.error,
    this.onRetry,
  });

  /// 0.0 – 1.0 arası yükləmə gedişatı.
  final ValueNotifier<double> progress;
  final Object? error;
  final VoidCallback? onRetry;

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  double _shown = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF04121F),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.network(
            kLoadingBackground,
            fit: BoxFit.cover,
            loadingBuilder: (context, child, progress) => progress == null
                ? child
                : const _BackgroundFallback(),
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
                    const SizedBox(height: 18),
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
                      'Bələdçi platforması',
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
                            duration: const Duration(milliseconds: 280),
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
                                    'Yüklənir...',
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

class _Logo extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 104,
      height: 104,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF123A5F), Color(0xFF0A6C86)],
        ),
        border: Border.all(
          color: const Color(0xFFE7C46A).withValues(alpha: 0.7),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: const Icon(
        Icons.travel_explore,
        color: Color(0xFFE7C46A),
        size: 54,
      ),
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
          'Tətbiq açılmadı. İnterneti yoxlayın.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.red.shade200, fontSize: 14),
        ),
        const SizedBox(height: 14),
        if (onRetry != null)
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Yenidən'),
          ),
      ],
    );
  }
}
