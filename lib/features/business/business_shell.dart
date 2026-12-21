import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/app_theme.dart';
import '../../models/sb_models.dart';
import '../map/map_screen.dart';
import '../profile/settings_screen.dart';
import 'business_screen.dart';
import 'my_store_screen.dart';

/// Mağaza sahibinin alt menyusu: Xəritə, Çek və Ayarlar.
class BusinessShell extends StatefulWidget {
  const BusinessShell({super.key, required this.me});

  final GuideInfo me;

  @override
  State<BusinessShell> createState() => _BusinessShellState();
}

class _BusinessShellState extends State<BusinessShell> {
  int _index = 0;

  /// Xəritə alt menyunun arxasına qədər uzanır; idarə düymələri
  /// menyunun üstündə qalması üçün alt boşluq artırılır.
  Widget _mapPage(BuildContext context) {
    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(
        padding: mq.padding.copyWith(bottom: mq.padding.bottom + 80),
        viewPadding:
            mq.viewPadding.copyWith(bottom: mq.viewPadding.bottom + 80),
      ),
      child: const MapScreen(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      _mapPage(context),
      const MyStoreScreen(),
      BusinessScreen(me: widget.me),
      SettingsScreen(
        isBusinessOwner: true,
        ownerName: widget.me.fullName,
      ),
    ];

    return Scaffold(
      backgroundColor: LuxuryColors.background,
      extendBody: _index == 0,
      body: Container(
        decoration: const BoxDecoration(gradient: LuxuryGradient.background),
        child: IndexedStack(index: _index, children: pages),
      ),
      bottomNavigationBar: GlassNavBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.map_outlined),
            selectedIcon: const Icon(Icons.map),
            label: context.tr('nav.map'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.storefront_outlined),
            selectedIcon: const Icon(Icons.storefront),
            label: context.tr('biz.myStore'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.receipt_long_outlined),
            selectedIcon: const Icon(Icons.receipt_long),
            label: context.tr('nav.receiptsShort'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings),
            label: context.tr('settings.title'),
          ),
        ],
      ),
    );
  }
}
