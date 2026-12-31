import 'package:flutter/material.dart';

import '../../data/admin_ops_api.dart';
import '../../data/supabase_api.dart';
import 'admin_audit_screen.dart';
import 'admin_commissions_screen.dart';
import 'admin_finance_screen.dart';
import 'admin_notifications_screen.dart';
import 'admin_operations_screen.dart';
import 'admin_users_screen.dart';

/// Admin panelinin əsas ekranı. Bütün rəqəmlər real Supabase məlumatıdır.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({
    super.key,
    this.loader,
    this.onOpenUsers,
    this.onOpenBusinesses,
  });

  /// Məlumat yükləyicisi; verilməzsə `AdminOpsApi.dashboard` istifadə olunur.
  final Future<AdminDashboard> Function()? loader;

  /// «İstifadəçi» kartına basanda İstifadəçilər bölməsini açır.
  final VoidCallback? onOpenUsers;

  /// «Aktiv obyekt» kartına basanda Obyektlər bölməsini açır.
  final VoidCallback? onOpenBusinesses;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  Future<AdminDashboard> Function() get _load =>
      widget.loader ?? AdminOpsApi.dashboard;

  late Future<AdminDashboard> _future = _load();

  /// Yeni sorğu başladır və onun bitməsini gözləyir (RefreshIndicator üçün).
  /// Xəta FutureBuilder tərəfindən göstərilir.
  Future<void> _reload() async {
    final future = _load();
    setState(() {
      _future = future;
    });
    try {
      await future;
    } catch (_) {
      // Xəta ekranı FutureBuilder-də göstərilir.
    }
  }

  void _open(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('İdarə paneli'),
        actions: [
          IconButton(
            tooltip: 'Yenilə',
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<AdminDashboard>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting &&
              !snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 40),
                    const SizedBox(height: 8),
                    const Text(
                      'Dashboard məlumatları yüklənmədi.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(Api.errorText(snap.error!),
                        textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _reload,
                      child: const Text('Yenidən cəhd et'),
                    ),
                  ],
                ),
              ),
            );
          }
          final d = snap.data ?? const AdminDashboard();
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
              children: [
                Text(
                  'Ümumi göstəricilər',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.9,
                  children: [
                    _StatCard('İstifadəçi', '${d.totalUsers}',
                        Icons.people_outline,
                        onTap: widget.onOpenUsers),
                    _StatCard(
                      'Aktiv bələdçi',
                      '${d.activeGuides}',
                      Icons.badge_outlined,
                      onTap: () => _open(const AdminUsersScreen(
                        title: 'Aktiv bələdçilər',
                        lockedRole: 'guide',
                        lockedStatus: 'active',
                      )),
                    ),
                    _StatCard(
                      'Business hesabı',
                      '${d.businessAccounts}',
                      Icons.storefront_outlined,
                      onTap: () => _open(const AdminUsersScreen(
                        title: 'Biznes hesabları',
                        lockedRole: 'business',
                        lockedStatus: 'active',
                      )),
                    ),
                    _StatCard('Aktiv obyekt',
                        '${d.activeBusinesses} / ${d.totalBusinesses}',
                        Icons.place_outlined,
                        onTap: widget.onOpenBusinesses),
                    _StatCard('Ümumi əməliyyat', '${d.totalTransactions}',
                        Icons.receipt_long_outlined),
                    _StatCard('Gözləyən sorğu', '${d.pendingRequests}',
                        Icons.inbox_outlined),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Komissiya və maliyyə',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      _Line('Ümumi əməliyyat məbləği',
                          '${d.grossTurnover.toStringAsFixed(2)} AZN'),
                      _Line('Hesablanmış komissiya',
                          '${d.commissionTotal.toStringAsFixed(2)} AZN'),
                      _Line('Ödənilmiş çıxarış',
                          '${d.paidOut.toStringAsFixed(2)} AZN'),
                      _Line('Gözləyən çıxarış',
                          '${d.pendingPayoutCount} sorğu · ${d.pendingPayoutAmount.toStringAsFixed(2)} AZN'),
                      _Line('Təsdiqlənmiş / gözləyən əməliyyat',
                          '${d.approvedTransactions} / ${d.pendingTransactions}'),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'İdarəetmə bölmələri',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                _MenuTile(
                  icon: Icons.percent,
                  title: 'Komissiya qaydaları',
                  subtitle: 'Faiz/sabit məbləğ, versiyalar, aktiv/deaktiv',
                  onTap: () => _open(const AdminCommissionsScreen()),
                ),
                _MenuTile(
                  icon: Icons.receipt_long_outlined,
                  title: 'Əməliyyatlar',
                  subtitle: 'Axtarış, filtr, təsdiq və rədd',
                  onTap: () => _open(const AdminOperationsScreen()),
                ),
                _MenuTile(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Maliyyə və çıxarışlar',
                  subtitle: 'Balanslar, sorğular, ödənişlər',
                  onTap: () => _open(const AdminFinanceScreen()),
                ),
                _MenuTile(
                  icon: Icons.notifications_active_outlined,
                  title: 'Bildirişlər',
                  subtitle: 'Rol və istifadəçi üzrə göndəriş, tarixçə',
                  onTap: () => _open(const AdminNotificationsScreen()),
                ),
                _MenuTile(
                  icon: Icons.history,
                  title: 'Audit jurnalı',
                  subtitle: 'Rol, obyekt, komissiya və maliyyə hadisələri',
                  onTap: () => _open(const AdminAuditScreen()),
                ),
                const SizedBox(height: 14),
                Text(
                  'Son əməliyyatlar',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Card(
                  child: d.recentTransactions.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: Text('Hələ əməliyyat yoxdur.'),
                        )
                      : Column(
                          children: [
                            for (final t in d.recentTransactions)
                              ListTile(
                                dense: true,
                                title: Text(
                                  '${t.businessName} · ${t.gross.toStringAsFixed(2)} AZN',
                                ),
                                subtitle: Text(
                                  '${t.guideName.isEmpty ? 'Bələdçi' : t.guideName} · ${t.statusLabel}',
                                ),
                              ),
                          ],
                        ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Sistem fəaliyyəti',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Card(
                  child: d.recentAudit.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: Text('Audit qeydi yoxdur.'),
                        )
                      : Column(
                          children: [
                            for (final a in d.recentAudit)
                              ListTile(
                                dense: true,
                                leading: const Icon(Icons.shield_outlined, size: 20),
                                title: Text(
                                    '${a.tableName.isEmpty ? 'sistem' : a.tableName} · ${a.action}'),
                                subtitle: Text(
                                    '${a.actorRole.isEmpty ? 'sistem' : a.actorRole}'),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard(this.label, this.value, this.icon, {this.onTap});

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(icon, color: scheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(value,
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800)),
                    Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              if (onTap != null)
                Icon(Icons.chevron_right, size: 18, color: scheme.outline),
            ],
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: Theme.of(context).textTheme.bodySmall),
          ),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        leading: Icon(icon, color: scheme.primary),
        title: Text(title,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
