import 'package:flutter/material.dart';

import 'core/api_client.dart';
import 'features/archive/archive_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/balance/balance_screen.dart';
import 'features/map/map_screen.dart';
import 'features/profile/profile_screen.dart';

class MacavelaApp extends StatelessWidget {
  const MacavelaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MACAVELA',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0B1F3A),
          primary: const Color(0xFF0B1F3A),
          secondary: const Color(0xFFF2A900),
        ),
      ),
      home: ValueListenableBuilder<bool>(
        valueListenable: ApiClient.instance.loggedIn,
        builder: (context, loggedIn, _) =>
            loggedIn ? const HomeShell() : const LoginScreen(),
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
        destinations: const [
          NavigationDestination(icon: Icon(Icons.map_outlined), label: 'Xəritə'),
          NavigationDestination(
              icon: Icon(Icons.account_balance_wallet_outlined),
              label: 'Kartım'),
          NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined), label: 'Arxiv'),
          NavigationDestination(
              icon: Icon(Icons.person_outline), label: 'Profil'),
        ],
      ),
    );
  }
}
