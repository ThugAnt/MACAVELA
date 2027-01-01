import 'package:flutter/material.dart';

import 'core/app_settings.dart';
import 'core/app_theme.dart';
import 'data/password_reset_api.dart';
import 'data/recovery_link.dart';
import 'features/auth/password_reset_screen.dart';
import 'features/home/home_gate.dart';

class MacavelaApp extends StatefulWidget {
  const MacavelaApp({super.key});

  @override
  State<MacavelaApp> createState() => _MacavelaAppState();
}

class _MacavelaAppState extends State<MacavelaApp> {
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();
  bool _handlingLink = false;

  @override
  void initState() {
    super.initState();
    RecoveryLink.incoming.addListener(_onRecoveryLink);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onRecoveryLink());
  }

  @override
  void dispose() {
    RecoveryLink.incoming.removeListener(_onRecoveryLink);
    super.dispose();
  }

  /// Bərpa linkini sessiyaya çevirir və yeni parol ekranını açır.
  Future<void> _onRecoveryLink() async {
    final uri = RecoveryLink.incoming.value;
    if (uri == null || _handlingLink) return;
    final nav = _navKey.currentState;
    if (nav == null) return;
    _handlingLink = true;
    RecoveryLink.incoming.value = null;
    try {
      final res = await PasswordResetApi.completeLink(uri);
      if (!mounted) return;
      final navNow = _navKey.currentState;
      if (navNow == null) return;
      await navNow.push(
        MaterialPageRoute<void>(
          builder: (_) => res.ok
              ? const PasswordResetScreen(linkMode: true)
              : PasswordResetScreen(initialError: res.message),
        ),
      );
    } finally {
      _handlingLink = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;

    return AppLocaleScope(
      notifier: settings.language,
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: settings.themeMode,
        builder: (context, mode, _) => MaterialApp(
          title: 'MACAVELA',
          debugShowCheckedModeBanner: false,
          navigatorKey: _navKey,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: mode,
          builder: (context, child) => ColoredBox(
            color: AppPalette.of(context).background,
            child: SafeArea(
              top: false,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
          themeAnimationDuration: const Duration(milliseconds: 280),
          themeAnimationCurve: Curves.easeOutCubic,
          home: const HomeGate(),
        ),
      ),
    );
  }
}
