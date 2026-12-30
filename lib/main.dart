import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/api_client.dart';
import 'core/app_settings.dart';
import 'core/config.dart';
import 'core/app_theme.dart';
import 'core/prefs.dart';
import 'core/push_notifications.dart';
import 'core/secure_session_storage.dart';
import 'data/admin_store_store.dart';
import 'data/app_events.dart';
import 'data/cash_out_store.dart';
import 'data/guide_profile.dart';
import 'data/recovery_link.dart';
import 'data/scan_history.dart';
import 'features/splash/loading_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Yükləmə ekranının şəkli əvvəlcədən oxunur ki, ilk kadrda hazır olsun.
  Uint8List? background;
  try {
    background = await loadLoadingBackground();
  } catch (_) {
    background = null;
  }
  runApp(BootApp(background: background));
}

/// Yükləmə ekranını göstərir və tətbiqi arxa planda hazırlayır.
class BootApp extends StatefulWidget {
  const BootApp({super.key, this.background});

  /// Yükləmə ekranının arxa fon şəkli.
  final Uint8List? background;

  @override
  State<BootApp> createState() => _BootAppState();
}

class _BootAppState extends State<BootApp> {
  final ValueNotifier<double> _progress = ValueNotifier<double>(0);
  bool _ready = false;
  bool _supabaseReady = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  // Yükləmə sürəti 0.75x: 120 ms / 0.75 = 160 ms.
  static const Duration _stepDelay = Duration(milliseconds: 160);

  Future<void> _step(double value) async {
    _progress.value = value;
    await Future<void>.delayed(_stepDelay);
  }

  Future<void> _boot() async {
    try {
      await _step(0.05);
      if (!_supabaseReady) {
        await Supabase.initialize(
          url: supabaseUrl,
          publishableKey: supabaseAnonKey,
          authOptions: FlutterAuthClientOptions(
            localStorage: SecureLocalStorage(),
            // Bərpa linklərini tətbiq özü emal edir (bax: RecoveryLink).
            detectSessionInUri: false,
          ),
        );
        unawaited(RecoveryLink.start());
        _supabaseReady = true;
      }
      await _step(0.2);
      await Prefs.init();
      await _step(0.35);
      await ApiClient.instance.loadToken();
      await _step(0.5);
      await ScanHistory.load();
      await AppEvents.load();
      await _step(0.62);
      await AdminStores.load();
      await CashOutStore.load();
      await _step(0.74);
      await GuideValidity.load();
      await _step(0.86);
      await AppSettings.instance.load();
      unawaited(PushNotifications.init());
      await _step(1);
      if (!mounted) return;
      setState(() => _ready = true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
    }
  }

  void _retry() {
    setState(() {
      _error = null;
      _progress.value = 0;
    });
    _boot();
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) return const MacavelaApp();

    return MaterialApp(
      title: 'MACAVELA',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: LoadingScreen(
        progress: _progress,
        background: widget.background,
        error: _error,
        onRetry: _error == null ? null : _retry,
      ),
    );
  }
}
