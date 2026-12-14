import 'package:flutter/material.dart';

import '../../models/sb_models.dart';
import '../map/map_screen.dart';
import '../profile/settings_screen.dart';
import 'business_screen.dart';

/// Mağaza sahibinin alt menyusu: Xəritə, Çek və Ayarlar.
class BusinessShell extends StatefulWidget {
  const BusinessShell({super.key, required this.me});

  final GuideInfo me;

  @override
  State<BusinessShell> createState() => _BusinessShellState();
}

class _BusinessShellState extends State<BusinessShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      const MapScreen(),
      BusinessScreen(me: widget.me),
      SettingsScreen(
        isBusinessOwner: true,
        ownerName: widget.me.fullName,
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Xəritə',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Çek',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Ayarlar',
          ),
        ],
      ),
    );
  }
}
