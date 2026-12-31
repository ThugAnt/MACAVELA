import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/api_client.dart';
import '../../core/app_settings.dart';
import '../../core/app_theme.dart';
import '../../core/logout_confirm.dart';
import '../../core/ui_kit.dart';
import '../../data/guide_profile.dart';
import '../../data/notifications_api.dart';
import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';
import '../admin/admin_requests_screen.dart';
import '../admin/admin_shell.dart';
import '../archive/archive_screen.dart';
import '../auth/auth_screen.dart';
import '../balance/balance_screen.dart';
import '../business/business_shell.dart';
import '../map/map_screen.dart';
import '../profile/profile_screen.dart';
import '../scanner/scanner_screen.dart';

/// Giriş vəziyyətinə və serverdəki rola görə ekran seçir.
class HomeGate extends StatelessWidget {
  const HomeGate({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ApiClient.instance.loggedIn,
      builder: (context, loggedIn, _) {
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

class _RoleLoader extends StatefulWidget {
  const _RoleLoader({super.key});

  @override
  State<_RoleLoader> createState() => _RoleLoaderState();
}

class _RoleLoaderState extends State<_RoleLoader> with WidgetsBindingObserver {
  late Future<GuideInfo> _future = _load();
  GuideInfo? _current;
  Timer? _statusTimer;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Admin hesabı dondursa, istifadəçi tətbiqin içində olsa da bloklanır.
    _statusTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _checkStatus(),
    );
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkStatus();
  }

  /// Serverdəki rolu tətbiqə ötürür və profili yeniləyir.
  Future<GuideInfo> _load() async {
    final me = await Api.me();
    ApiClient.instance.applyServerRole(me.role);
    GuideProfile.sync(me);
    GuideValidity.syncFromServer(me.validUntil);
    NotificationsApi.refreshUnread();
    _current = me;
    return me;
  }

  Future<void> _reload() async {
    setState(() => _future = _load());
    await _future;
  }

  /// Hesab statusunu serverdən yenidən oxuyur (dondurma / açma).
  Future<void> _checkStatus() async {
    if (_checking || !mounted) return;
    _checking = true;
    try {
      final me = await Api.me();
      if (!mounted) return;
      final previous = _current;
      _current = me;
      if (previous == null || previous.status != me.status) {
        GuideProfile.sync(me);
        GuideValidity.syncFromServer(me.validUntil);
        setState(() => _future = Future<GuideInfo>.value(me));
      }
      NotificationsApi.refreshUnread();
    } catch (_) {
      // Şəbəkə xətası — növbəti yoxlamada yenidən cəhd edilir.
    } finally {
      _checking = false;
    }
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

        if (me.deleted) {
          return _BlockedAccountScreen(
            title: context.tr('home.accountDeleted'),
            message: context.tr('home.accountDeletedBody'),
            onRetry: _checkStatus,
          );
        }
        if (me.frozen) {
          return _BlockedAccountScreen(
            title: context.tr('home.accountFrozen'),
            message: context.tr('home.accountFrozenBody'),
            onRetry: _checkStatus,
          );
        }

        final isAdmin = me.role == 'admin' || me.role == 'super_admin';
        // Mağaza sahibi də admin təsdiqini gözləyir.
        if (!isAdmin && !me.verified) {
          return _PendingApprovalScreen(me: me, onRefresh: _reload);
        }

        if (me.role == 'business') {
          return BusinessShell(me: me);
        }

        if (isAdmin) {
          return AdminShell(me: me, onRefreshMe: _reload);
        }
        return AppShell(me: me, isAdmin: false, onRefreshMe: _reload);
      },
    );
  }
}

/// Bütün rollar üçün eyni menyu: Xəritə, Kartım, Skaner, Çeklər, Profil.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.me,
    required this.isAdmin,
    required this.onRefreshMe,
  });

  final GuideInfo me;
  final bool isAdmin;
  final Future<void> Function() onRefreshMe;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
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
    final pages = widget.isAdmin
        ? <Widget>[
            _mapPage(context),
            const BalanceScreen(),
            ScannerScreen(active: _index == 2),
            const AdminRequestsScreen(),
            ProfileScreen(
              me: widget.me,
              isAdmin: true,
              onRefreshMe: widget.onRefreshMe,
            ),
          ]
        : <Widget>[
            _mapPage(context),
            const BalanceScreen(),
            ScannerScreen(active: _index == 2),
            const ArchiveScreen(),
            ProfileScreen(
              me: widget.me,
              isAdmin: false,
              onRefreshMe: widget.onRefreshMe,
            ),
          ];

    final p = AppPalette.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: _index == 0,
      resizeToAvoidBottomInset: _index != 0,
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border:
              Border(top: BorderSide(color: p.border.withValues(alpha: 0.7))),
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
            height: 74,
            child: Row(
              children: [
                _NavItem(
                  icon: Icons.map_outlined,
                  label: context.tr('nav.map'),
                  selected: _index == 0,
                  onTap: () => setState(() => _index = 0),
                ),
                _NavItem(
                  icon: Icons.credit_card_outlined,
                  label: context.tr('nav.wallet'),
                  selected: _index == 1,
                  onTap: () => setState(() => _index = 1),
                ),
                _NavItem(
                  icon: Icons.qr_code_scanner,
                  label: context.tr('nav.scanner'),
                  selected: _index == 2,
                  onTap: () => setState(() => _index = 2),
                ),
                _NavItem(
                  icon: widget.isAdmin
                      ? Icons.inbox_outlined
                      : Icons.receipt_long_outlined,
                  label: widget.isAdmin
                      ? context.tr('nav.requests')
                      : context.tr('nav.receipts'),
                  selected: _index == 3,
                  onTap: () => setState(() => _index = 3),
                ),
                _NavItem(
                  icon: Icons.person_outline,
                  label: context.tr('nav.profile'),
                  selected: _index == 4,
                  onTap: () => setState(() => _index = 4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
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
    final iconWidget = Icon(icon, size: 24, color: color);
    final labelWidget = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: color,
          ),
    );

    return Expanded(
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (selected)
              MacavelaGlassNavIndicator(child: iconWidget)
            else
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                child: iconWidget,
              ),
            const SizedBox(height: 2),
            labelWidget,
          ],
        ),
      ),
    );
  }
}

/// Admin tərəfindən dondurulmuş və ya silinmiş hesab üçün ekran.
class _BlockedAccountScreen extends StatelessWidget {
  const _BlockedAccountScreen({
    required this.title,
    required this.message,
    this.onRetry,
  });

  final String title;
  final String message;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.block, size: 64, color: scheme.error),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 22),
              if (onRetry != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: FilledButton.icon(
                    onPressed: () => onRetry!(),
                    icon: const Icon(Icons.refresh),
                    label: Text(context.tr('common.refresh')),
                  ),
                ),
              FilledButton.tonal(
                onPressed: () => logoutWithConfirm(context),
                child: Text(context.tr('profile.logout')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hesabı hələ admin tərəfindən təsdiqlənməmiş istifadəçi üçün ekran.
class _PendingApprovalScreen extends StatelessWidget {
  const _PendingApprovalScreen({required this.me, required this.onRefresh});

  final GuideInfo me;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rejected = me.verification == 'rejected';
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  rejected ? Icons.block : Icons.hourglass_top,
                  size: 64,
                  color: rejected ? scheme.error : scheme.primary,
                ),
                const SizedBox(height: 18),
                Text(
                  context.tr(rejected ? 'home.rejected' : 'home.pending'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Text(
                  context.tr(
                      rejected ? 'home.rejectedBody' : 'home.pendingBody'),
                  textAlign: TextAlign.center,
                ),
                if (me.fullName.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    '${me.fullName} • ${me.email}',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: onRefresh,
                  icon: const Icon(Icons.refresh),
                  label: Text(context.tr('common.refresh')),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => logoutWithConfirm(context),
                  child: Text(context.tr('profile.logout')),
                ),
              ],
            ),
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
              FilledButton(
                  onPressed: onRetry, child: Text(context.tr('common.retry'))),
              TextButton(
                onPressed: () => logoutWithConfirm(context),
                child: Text(context.tr('profile.logout')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
