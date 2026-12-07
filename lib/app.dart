import 'package:flutter/material.dart';

import 'core/app_settings.dart';
import 'features/home/home_gate.dart';

class MacavelaApp extends StatelessWidget {
  const MacavelaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    const seed = Color(0xFF0B1F3A);

    return AppLocaleScope(
      notifier: settings.language,
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: settings.themeMode,
        builder: (context, mode, _) => MaterialApp(
          title: 'MACAVELA',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: seed,
              primary: seed,
              secondary: const Color(0xFFF2A900),
            ),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: seed,
              brightness: Brightness.dark,
              secondary: const Color(0xFFF2A900),
            ),
          ),
          themeMode: mode,
          home: const HomeGate(),
        ),
      ),
    );
  }
}
