import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/money.dart';
import '../../data/admin_api.dart';
import '../../data/supabase_api.dart';
import '../map/image_picker_field.dart';
import '../../core/app_theme.dart';
import '../../core/ui_kit.dart';

/// Admin: istifadəçilərin siyahısı, məlumatları, dondurma və silmə.
class ManageUsersScreen extends StatefulWidget {
  const ManageUsersScreen({super.key});

  @override
  State<ManageUsersScreen> createState() => _ManageUsersScreenState();
}

class _ManageUsersScreenState extends State<ManageUsersScreen> {
  late Future<List<ManagedUser>> _future = AdminApi.users();
  final TextEditingController _search = TextEditingController();
  String _query = '';
  String? _busyUser;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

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
      _snack(context.tr(
          status == 'frozen' ? 'users.frozen' : 'users.activated',
          {'name': user.displayName}));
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
        title: Text(context.tr('users.deleteAccount')),
        content: Text(
          context.tr('users.deleteAccountConfirm',
              {'name': user.displayName}),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.tr('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.tr('common.delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busyUser = user.userId);
    try {
      await AdminApi.deleteAccount(user.userId);
      if (!mounted) return;
      _snack(context.tr('users.deleted', {'name': user.displayName}));
      _reload();
    } catch (e) {
      if (!mounted) return;
      _snack(Api.errorText(e));
    } finally {
      if (mounted) setState(() => _busyUser = null);
    }
  }

  Future<void> _setAvatar(ManagedUser user, String url) async {
    try {
      await AdminApi.setUserAvatar(user.userId, url);
      if (!mounted) return;
      _snack(context.tr(
          url.isEmpty ? 'users.avatarDeleted' : 'users.avatarUpdated'));
      _reload();
    } catch (e) {
      if (!mounted) return;
      _snack(Api.errorText(e));
    }
  }

  void _showDetails(ManagedUser user) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.86,
        maxChildSize: 0.95,
        builder: (ctx, scrollController) => Container(
          decoration: BoxDecoration(
            color: Theme.of(ctx).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(ctx).colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _UserIdentityCard(user: user),
              const SizedBox(height: 18),
              Text(
                context.tr('users.avatar'),
                style: Theme.of(ctx)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ImagePickerField(
                key: ValueKey('avatar-${user.userId}-${user.avatarUrl}'),
                label: context.tr('users.avatar'),
                initialUrl: user.avatarUrl,
                onChanged: (url) => _setAvatar(user, url),
              ),
              const SizedBox(height: 8),
              if (user.avatarUrl.isNotEmpty)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => _setAvatar(user, ''),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: Text(context.tr('users.avatarDelete')),
                  ),
                ),
              const SizedBox(height: 18),
              _InfoRow(label: context.tr('users.role'), value: user.role),
              _InfoRow(
                label: context.tr('profile.guideCode'),
                value: user.guideCode,
              ),
              _InfoRow(
                label: context.tr('users.validity'),
                value: user.validUntil == null
                    ? '—'
                    : formatDate(user.validUntil!),
              ),
              _InfoRow(
                  label: context.tr('users.verification'),
                  value: user.verificationLabel),
              const SizedBox(height: 18),
              if (!user.deleted)
                FilledButton.tonalIcon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _changeStatus(user, user.frozen ? 'active' : 'frozen');
                  },
                  icon: Icon(
                    user.frozen ? Icons.lock_open : Icons.ac_unit,
                    size: 18,
                  ),
                  label: Text(context.tr(
                      user.frozen ? 'users.activate' : 'users.freeze')),
                ),
              if (!user.deleted) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _delete(user);
                  },
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: Text(context.tr('users.deleteAccount')),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('admin.manageUsers')),
        actions: [
          IconButton(
            tooltip: context.tr('common.refresh'),
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: context.tr('users.searchHint'),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.trim().isEmpty
                    ? null
                    : IconButton(
                        tooltip: context.tr('users.clear'),
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                      ),
                filled: true,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(26),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<ManagedUser>>(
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
                final all = snap.data ?? const <ManagedUser>[];
                final users = _filtered(all);
                if (all.isEmpty) {
                  return Center(child: Text(context.tr('users.empty')));
                }
                if (users.isEmpty) {
                  return Center(
                      child: Text(context.tr('users.notFound')));
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 32),
                  itemCount: users.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final user = users[i];
                    final busy = _busyUser == user.userId;
                    return LuxuryCard(padding: EdgeInsets.zero, 
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        leading: _UserAvatar(user: user, radius: 22),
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
                            _StatusChip(user: user),
                          ],
                        ),
                        isThreeLine: true,
                        trailing: busy
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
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
                                  PopupMenuItem(
                                    value: 'details',
                                    child: Text(context.tr('users.details')),
                                  ),
                                  if (!user.deleted)
                                    PopupMenuItem(
                                      value:
                                          user.frozen ? 'activate' : 'freeze',
                                      child: Text(context.tr(user.frozen
                                          ? 'users.activate'
                                          : 'users.freeze')),
                                    ),
                                  if (!user.deleted)
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text(
                                          context.tr('users.deleteAccount')),
                                    ),
                                ],
                              ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  List<ManagedUser> _filtered(List<ManagedUser> users) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return users;
    return users
        .where((u) =>
            u.fullName.toLowerCase().contains(query) ||
            u.email.toLowerCase().contains(query) ||
            u.phone.toLowerCase().contains(query) ||
            u.guideCode.toLowerCase().contains(query))
        .toList();
  }
}

class _UserAvatar extends StatelessWidget {
  const _UserAvatar({required this.user, this.radius = 24});

  final ManagedUser user;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (user.avatarUrl.isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: scheme.primaryContainer,
        backgroundImage: NetworkImage(user.avatarUrl),
      );
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.primaryContainer,
      child: Text(
        user.displayName.isEmpty
            ? '?'
            : user.displayName.trim().substring(0, 1).toUpperCase(),
        style: TextStyle(
          color: scheme.onPrimaryContainer,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.user});

  final ManagedUser user;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = user.deleted
        ? scheme.error
        : user.frozen
            ? LuxuryColors.warning
            : scheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        user.statusLabel,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

/// Şəxsiyyət vəsiqəsi formatında istifadəçi kartı (mavi).
class _UserIdentityCard extends StatelessWidget {
  const _UserIdentityCard({required this.user});

  final ManagedUser user;

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFE7C46A);
    final white = Colors.white.withValues(alpha: 0.92);
    final muted = Colors.white.withValues(alpha: 0.62);
    final active = !user.frozen && !user.deleted;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [Color(0xFF102A46), Color(0xFF061527)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified_user_outlined, color: gold, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('profile.idCountry'),
                      style: TextStyle(
                        color: gold,
                        fontSize: 10,
                        letterSpacing: 1.3,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.tr('profile.idTitle'),
                      style: TextStyle(
                        color: white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 78,
                height: 98,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: user.avatarUrl.isEmpty
                    ? Icon(
                        Icons.person,
                        size: 52,
                        color: Colors.white.withValues(alpha: 0.55),
                      )
                    : Image.network(
                        user.avatarUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Icon(
                          Icons.person,
                          size: 52,
                          color: Colors.white.withValues(alpha: 0.55),
                        ),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.displayName,
                      style: TextStyle(
                        color: white,
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _CardLine(
                      label: context.tr('receipt.status'),
                      value: user.statusLabel,
                      labelColor: muted,
                      valueColor: active
                          ? const Color(0xFF8CE99A)
                          : const Color(0xFFFF8787),
                    ),
                    _CardLine(
                      label: context.tr('profile.guideCode'),
                      value: user.guideCode.isEmpty ? '—' : user.guideCode,
                      labelColor: muted,
                      valueColor: white,
                    ),
                    _CardLine(
                      label: context.tr('profile.email'),
                      value: user.email.isEmpty ? '—' : user.email,
                      labelColor: muted,
                      valueColor: white,
                    ),
                  ],
                ),
              ),
            ],
          ),
          Divider(color: Colors.white.withValues(alpha: 0.16), height: 26),
          _CardLine(
            label: context.tr('auth.phone'),
            value: user.phone.isEmpty ? '—' : user.phone,
            labelColor: muted,
            valueColor: white,
          ),
          _CardLine(
            label: context.tr('users.validity'),
            value: user.validUntil == null
                ? '—'
                : formatDate(user.validUntil!),
            labelColor: muted,
            valueColor: white,
          ),
        ],
      ),
    );
  }
}

class _CardLine extends StatelessWidget {
  const _CardLine({
    required this.label,
    required this.value,
    required this.labelColor,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color labelColor;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: TextStyle(color: labelColor, fontSize: 11),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: valueColor,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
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
