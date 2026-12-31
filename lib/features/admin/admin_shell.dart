import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_theme.dart';
import '../../models/sb_models.dart';
import '../map/map_screen.dart';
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
      AdminDashboardScreen(
        onOpenUsers: () => setState(() => _index = 2),
        onOpenBusinesses: () => setState(() => _index = 3),
      ),
      const AdminRequestsScreen(),
      const AdminUsersScreen(),
      const AdminBusinessesScreen(),
      const MapScreen(),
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
      (Icons.map_outlined, 'Xəritə'),
      (Icons.person_outline, 'Profil'),
    ];
    final p = AppPalette.of(context);
    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: p.navBar,
          border: Border(
            top: BorderSide(color: p.border.withValues(alpha: 0.7)),
          ),
          boxShadow: [
            BoxShadow(
              color: p.shadow,
              blurRadius: 24,
              offset: const Offset(0, -8),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 70,
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  _AdminNavItem(
                    icon: items[i].$1,
                    label: items[i].$2,
                    selected: _index == i,
                    onTap: () => setState(() => _index = i),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminNavItem extends StatelessWidget {
  const _AdminNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.primary : p.textMuted;
    return Expanded(
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(height: 3),
              SizedBox(
                width: double.infinity,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: color,
                        ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
