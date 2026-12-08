import 'package:flutter/material.dart';

import '../../core/money.dart';
import '../../data/admin_api.dart';
import '../../data/supabase_api.dart';

/// Admin: istifadəçilərin siyahısı, məlumatları, dondurma və silmə.
class ManageUsersScreen extends StatefulWidget {
  const ManageUsersScreen({super.key});

  @override
  State<ManageUsersScreen> createState() => _ManageUsersScreenState();
}

class _ManageUsersScreenState extends State<ManageUsersScreen> {
  late Future<List<ManagedUser>> _future = AdminApi.users();
  String? _busyUser;

  void _reload() {
    setState(() => _future = AdminApi.users());
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _changeStatus(ManagedUser user, String status) async {
    setState(() => _busyUser = user.userId);
    try {
      await AdminApi.setAccountStatus(user.userId, status: status);
      if (!mounted) return;
      _snack(status == 'frozen'
          ? '${user.displayName} donduruldu.'
          : '${user.displayName} yenidən aktivdir.');
      _reload();
    } catch (e) {
      if (!mounted) return;
      _snack(Api.errorText(e));
    } finally {
      if (mounted) setState(() => _busyUser = null);
    }
  }

  Future<void> _delete(ManagedUser user) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hesabı sil'),
        content: Text(
          '${user.displayName} hesabı silinsin? İstifadəçi tətbiqə daxil '
          'ola bilməyəcək və məlumatları görünməyəcək.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ləğv et'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busyUser = user.userId);
    try {
      await AdminApi.deleteAccount(user.userId);
      if (!mounted) return;
      _snack('${user.displayName} hesabı silindi.');
      _reload();
    } catch (e) {
      if (!mounted) return;
      _snack(Api.errorText(e));
    } finally {
      if (mounted) setState(() => _busyUser = null);
    }
  }

  void _showDetails(ManagedUser user) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(user.displayName),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DetailLine(label: 'Ad, soyad', value: user.fullName),
            _DetailLine(label: 'E-poçt', value: user.email),
            _DetailLine(label: 'Telefon', value: user.phone),
            _DetailLine(label: 'Bələdçi kodu', value: user.guideCode),
            _DetailLine(label: 'Rol', value: user.role),
            _DetailLine(label: 'Status', value: user.statusLabel),
            _DetailLine(label: 'Təsdiq', value: user.verificationLabel),
            _DetailLine(
              label: 'Etibarlılıq',
              value: user.validUntil == null
                  ? '—'
                  : formatDate(user.validUntil!),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Bağla'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('İstifadəçiləri idarə et'),
        actions: [
          IconButton(
            tooltip: 'Yenilə',
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<ManagedUser>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  Api.errorText(snap.error!),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.error),
                ),
              ),
            );
          }
          final users = snap.data ?? const <ManagedUser>[];
          if (users.isEmpty) {
            return const Center(child: Text('İstifadəçi yoxdur.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
            itemCount: users.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final user = users[i];
              final busy = _busyUser == user.userId;
              return Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: scheme.primaryContainer,
                    child: Text(
                      user.displayName.isEmpty
                          ? '?'
                          : user.displayName
                              .trim()
                              .substring(0, 1)
                              .toUpperCase(),
                      style: TextStyle(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  title: Text(
                    user.displayName,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        [
                          if (user.email.isNotEmpty) user.email,
                          if (user.phone.isNotEmpty) user.phone,
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: (user.deleted
                                  ? scheme.error
                                  : user.frozen
                                      ? const Color(0xFFE8590C)
                                      : scheme.primary)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          user.statusLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: user.deleted
                                ? scheme.error
                                : user.frozen
                                    ? const Color(0xFFE8590C)
                                    : scheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  isThreeLine: true,
                  trailing: busy
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : PopupMenuButton<String>(
                          onSelected: (value) {
                            switch (value) {
                              case 'details':
                                _showDetails(user);
                              case 'freeze':
                                _changeStatus(user, 'frozen');
                              case 'activate':
                                _changeStatus(user, 'active');
                              case 'delete':
                                _delete(user);
                            }
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: 'details',
                              child: Text('Məlumatlara bax'),
                            ),
                            if (!user.deleted)
                              PopupMenuItem(
                                value: user.frozen ? 'activate' : 'freeze',
                                child: Text(
                                  user.frozen
                                      ? 'Hesabı aktiv et'
                                      : 'Hesabı dondur',
                                ),
                              ),
                            if (!user.deleted)
                              const PopupMenuItem(
                                value: 'delete',
                                child: Text('Hesabı sil'),
                              ),
                          ],
                        ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}
