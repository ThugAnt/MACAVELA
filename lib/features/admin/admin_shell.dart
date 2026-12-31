import 'package:flutter/material.dart';

import '../../models/sb_models.dart';
import '../profile/profile_screen.dart';
import 'admin_businesses_screen.dart';
import 'admin_dashboard_screen.dart';
import 'admin_requests_screen.dart';
import 'admin_users_screen.dart';

/// Admin və Super Admin üçün rol əsaslı əsas ekran.
class AdminShell extends StatefulWidget {
  const AdminShell({
    super.key,
    required this.me,
    required this.onRefreshMe,
  });

  final GuideInfo me;
  final Future<void> Function() onRefreshMe;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      const AdminDashboardScreen(),
      const AdminRequestsScreen(),
      const AdminUsersScreen(),
      const AdminBusinessesScreen(),
      ProfileScreen(
        me: widget.me,
        isAdmin: true,
        onRefreshMe: widget.onRefreshMe,
      ),
    ];
    const items = <(IconData, String)>[
      (Icons.dashboard_outlined, 'Panel'),
      (Icons.inbox_outlined, 'Sorğular'),
      (Icons.people_alt_outlined, 'İstifadəçilər'),
      (Icons.storefront_outlined, 'Obyektlər'),
      (Icons.person_outline, 'Profil'),
    ];
    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          for (final item in items)
            NavigationDestination(
              icon: Icon(item.$1),
              label: item.$2,
            ),
        ],
      ),
    );
  }
}
