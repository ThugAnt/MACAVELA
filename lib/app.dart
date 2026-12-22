import 'package:flutter/material.dart';

import 'core/app_settings.dart';
import 'core/app_theme.dart';
import 'features/home/home_gate.dart';

class MacavelaApp extends StatelessWidget {
  const MacavelaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    final lightTheme = luxuryTheme(Brightness.light);
    final darkTheme = luxuryTheme(Brightness.dark);

    return AppLocaleScope(
      notifier: settings.language,
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: settings.themeMode,
        builder: (context, mode, _) => MaterialApp(
          title: 'MACAVELA',
          debugShowCheckedModeBanner: false,
          theme: lightTheme,
          darkTheme: darkTheme,
          themeMode: mode,
          builder: (context, child) {
            // Aktiv palitranı qurulan temaya uyğunlaşdırırıq ki, bütün
            // ekranlar həm açıq, həm də tünd rejimdə düzgün rəng alsın.
            LuxuryPalette.activate(Theme.of(context).brightness);
            return LuxuryBackground(child: child!);
          },
          home: const HomeGate(),
        ),
      ),
    );
  }
}
