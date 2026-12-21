import 'package:flutter/material.dart';

import 'core/app_settings.dart';
import 'core/app_theme.dart';
import 'features/home/home_gate.dart';

class MacavelaApp extends StatelessWidget {
  const MacavelaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    final theme = luxuryDarkTheme();

    return AppLocaleScope(
      notifier: settings.language,
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: settings.themeMode,
        builder: (context, mode, _) => MaterialApp(
          title: 'MACAVELA',
          debugShowCheckedModeBanner: false,
          theme: theme,
          darkTheme: theme,
          themeMode: ThemeMode.dark,
          builder: (context, child) => Container(
            decoration: const BoxDecoration(gradient: LuxuryGradient.background),
            child: child,
          ),
          home: const HomeGate(),
        ),
      ),
    );
  }
}
