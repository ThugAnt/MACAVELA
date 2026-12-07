import 'package:flutter/material.dart';

import 'core/api_client.dart';
import 'core/app_settings.dart';
import 'features/archive/archive_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/balance/balance_screen.dart';
import 'features/map/map_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/scanner/scanner_screen.dart';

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
          home: ValueListenableBuilder<bool>(
            valueListenable: ApiClient.instance.loggedIn,
            builder: (context, loggedIn, _) =>
                loggedIn ? const HomeShell() : const LoginScreen(),
          ),
        ),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  Widget _page() {
    switch (_index) {
      case 0:
        return const MapScreen();
      case 1:
        return const BalanceScreen();
      case 2:
        return const ScannerScreen();
      case 3:
        return const ArchiveScreen();
      default:
        return const ProfileScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _page(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.map_outlined),
            label: context.tr('nav.map'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.credit_card_outlined),
            label: context.tr('nav.wallet'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.qr_code_scanner),
            label: context.tr('nav.scanner'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.receipt_long_outlined),
            label: context.tr('nav.receipts'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            label: context.tr('nav.profile'),
          ),
        ],
      ),
    );
  }
}
