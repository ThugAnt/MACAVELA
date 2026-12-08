import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/api_client.dart';
import '../../core/app_settings.dart';
import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';
import '../archive/archive_screen.dart';
import '../archive/guide_archive_screen.dart';
import '../auth/auth_screen.dart';
import '../balance/balance_screen.dart';
import '../business/business_screen.dart';
import '../map/map_home_screen.dart';
import '../map/map_screen.dart';
import '../profile/guide_profile_screen.dart';
import '../profile/profile_screen.dart';
import '../scanner/scan_screen.dart';
import '../scanner/scanner_screen.dart';
import '../wallet/wallet_screen.dart';

/// Giriş vəziyyətinə və istifadəçi roluna görə ekran seçir.
class HomeGate extends StatelessWidget {
  const HomeGate({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ApiClient.instance.loggedIn,
      builder: (context, loggedIn, _) {
        // Admin girişi (admin123 / admin456) bütün bölmələri test
        // məlumatları ilə açır; Supabase sessiyası tələb olunmur.
        if (ApiClient.instance.isAdmin) return const AdminShell();

        return StreamBuilder<AuthState>(
          stream: Supabase.instance.client.auth.onAuthStateChange,
          builder: (context, snapshot) {
            final session = snapshot.data?.session ??
                Supabase.instance.client.auth.currentSession;
            if (session == null) return const AuthScreen();
            return _RoleLoader(key: ValueKey(session.user.id));
          },
        );
      },
    );
  }
}

/// Admin rejimində bütün bölmələr: Xəritə, Kartım, Skaner, Çeklər, Profil.
class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      const MapScreen(),
      const BalanceScreen(),
      ScannerScreen(active: _index == 2),
      const ArchiveScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
              icon: const Icon(Icons.map_outlined),
              label: context.tr('nav.map')),
          NavigationDestination(
              icon: const Icon(Icons.credit_card_outlined),
              label: context.tr('nav.wallet')),
          NavigationDestination(
              icon: const Icon(Icons.qr_code_scanner),
              label: context.tr('nav.scanner')),
          NavigationDestination(
              icon: const Icon(Icons.receipt_long_outlined),
              label: context.tr('nav.receipts')),
          NavigationDestination(
              icon: const Icon(Icons.person_outline),
              label: context.tr('nav.profile')),
        ],
      ),
    );
  }
}

class _RoleLoader extends StatefulWidget {
  const _RoleLoader({super.key});

  @override
  State<_RoleLoader> createState() => _RoleLoaderState();
}

class _RoleLoaderState extends State<_RoleLoader> {
  late Future<GuideInfo> _future = Api.me();

  Future<void> _reload() async {
    setState(() => _future = Api.me());
    await _future;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<GuideInfo>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snap.hasError) {
          return _ErrorScreen(
            message: Api.errorText(snap.error!),
            onRetry: _reload,
          );
        }
        final me = snap.data ?? const GuideInfo();

        if (me.role == 'business') {
          return BusinessScreen(me: me);
        }
        if (me.role == 'admin' || me.role == 'super_admin') {
          return const _AdminNoticeScreen();
        }
        return GuideShell(me: me, onRefreshMe: _reload);
      },
    );
  }
}

/// Bələdçi ekranları: Xəritə, Kartım, Skaner, Arxiv, Profil.
class GuideShell extends StatefulWidget {
  const GuideShell({super.key, required this.me, required this.onRefreshMe});

  final GuideInfo me;
  final Future<void> Function() onRefreshMe;

  @override
  State<GuideShell> createState() => _GuideShellState();
}

class _GuideShellState extends State<GuideShell> {
  int _index = 0;

  bool get _verified => widget.me.verified;

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      MapHomeScreen(readOnly: !_verified, me: widget.me),
      WalletScreen(me: widget.me, onRefreshMe: widget.onRefreshMe),
      ScanScreen(readOnly: !_verified),
      GuideArchiveScreen(),
      GuideProfileScreen(me: widget.me, onRefreshMe: widget.onRefreshMe),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.map_outlined), label: 'Xəritə'),
          NavigationDestination(
              icon: Icon(Icons.credit_card_outlined), label: 'Kartım'),
          NavigationDestination(
              icon: Icon(Icons.qr_code_scanner), label: 'Skaner'),
          NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined), label: 'Arxiv'),
          NavigationDestination(
              icon: Icon(Icons.person_outline), label: 'Profil'),
        ],
      ),
    );
  }
}

class _AdminNoticeScreen extends StatelessWidget {
  const _AdminNoticeScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.desktop_windows_outlined, size: 64),
              const SizedBox(height: 20),
              Text('Admin paneli',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 12),
              const Text(
                'Admin paneli veb versiyada hazırlanır. Bu müddətdə admin '
                'əməliyyatları Supabase Table Editor vasitəsilə aparılır.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: () => Api.signOut(),
                icon: const Icon(Icons.logout),
                label: const Text('Çıxış'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorScreen extends StatelessWidget {
  const _ErrorScreen({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 56),
              const SizedBox(height: 16),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 20),
              FilledButton(onPressed: onRetry, child: const Text('Yenidən')),
              TextButton(
                onPressed: () => Api.signOut(),
                child: const Text('Çıxış'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
