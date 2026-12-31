import 'package:flutter/material.dart';

import '../../core/confirm_dialog.dart';
import '../../data/admin_api.dart';
import '../../data/admin_ops_api.dart';
import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';
import '../map/image_picker_field.dart';

/// Admin istifadəçi idarəetməsi: axtarış, filtr, detallar, rol/status.
///
/// [lockedRole] və [lockedStatus] verildikdə filtr çipləri gizlənir və
/// siyahı yalnız həmin rol/statuslu istifadəçiləri göstərir.
class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({
    super.key,
    this.title = 'İstifadəçilər',
    this.lockedRole,
    this.lockedStatus,
  });

  final String title;
  final String? lockedRole;
  final String? lockedStatus;

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  late Future<List<ManagedUser>> _future = AdminApi.users();
  final _search = TextEditingController();
  late String _role = widget.lockedRole ?? '';
  late String _status = widget.lockedStatus ?? '';
  bool _superAdmin = false;

  bool get _locked =>
      widget.lockedRole != null || widget.lockedStatus != null;

  @override
  void initState() {
    super.initState();
    AdminOpsApi.isSuperAdmin().then((v) {
      if (mounted) setState(() => _superAdmin = v);
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() => setState(() => _future = AdminApi.users());

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _toggleStatus(ManagedUser u) async {
    final active = u.status == 'active';
    try {
      await AdminApi.setAccountStatus(u.userId,
          status: active ? 'disabled' : 'active');
      _snack(active ? 'Hesab deaktiv edildi.' : 'Hesab aktiv edildi.');
      _reload();
    } catch (e) {
      _snack(Api.errorText(e));
    }
  }

  Future<void> _delete(ManagedUser u) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Hesabı sil',
      message:
          '${u.displayName} hesabı və şəxsi məlumatları birdəfəlik silinsin? Bu əməliyyat geri qaytarıla bilməz.',
      cancelLabel: 'Ləğv et',
      confirmLabel: 'Sil',
      destructive: true,
    );
    if (!ok) return;
    try {
      await AdminApi.deleteAccount(u.userId);
      _snack('Hesab silindi.');
      _reload();
    } catch (e) {
      _snack(Api.errorText(e));
    }
  }

  Future<void> _openUser(ManagedUser u) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdminUserDetailScreen(
          user: u,
          isSuperAdmin: _superAdmin,
        ),
      ),
    );
    _reload();
  }

  Future<void> _openManage(ManagedUser u) async {
    final isSuperTarget = u.role == 'super_admin';
    final isAdminTarget = u.role == 'admin' || isSuperTarget;
    final active = u.status == 'active';
    final canManage = !isAdminTarget || _superAdmin;
    final canFreeze = canManage && !isSuperTarget;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'İdarə et · ${u.displayName}',
                style: Theme.of(ctx)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            if (canFreeze)
              ListTile(
                leading: Icon(active
                    ? Icons.lock_outline
                    : Icons.lock_open_outlined),
                title: Text(active ? 'Hesabı dondur' : 'Hesabı aktiv et'),
                subtitle: Text(active
                    ? 'Hesab deaktiv edilir və giriş bağlanır.'
                    : 'Hesab yenidən aktiv edilir.'),
                onTap: () {
                  Navigator.pop(ctx);
                  _toggleStatus(u);
                },
              ),
            if (!isAdminTarget)
              ListTile(
                leading: Icon(Icons.delete_forever_outlined,
                    color: Theme.of(ctx).colorScheme.error),
                title: Text('Hesabı sil',
                    style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
                subtitle: const Text('Bütün məlumatlar birdəfəlik silinir.'),
                onTap: () {
                  Navigator.pop(ctx);
                  _delete(u);
                },
              ),
            if (isSuperTarget)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: Text(
                    'Super Admin hesabı dondurula və silinə bilməz.'),
              )
            else if (!canManage && isAdminTarget)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: Text(
                    'Admin hesabını yalnız Super Admin idarə edə bilər.'),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(onPressed: _reload, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Ad, e-poçt, telefon və ya kod üzrə axtar',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          if (!_locked) ...[
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final e in const [
                    ['', 'Hamısı'],
                    ['guide', 'Guide'],
                    ['business', 'Business'],
                    ['admin', 'Admin'],
                    ['super_admin', 'Super Admin'],
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(e[1]),
                        selected: _role == e[0],
                        onSelected: (_) => setState(() => _role = e[0]),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final e in const [
                    ['', 'Bütün statuslar'],
                    ['active', 'Aktiv'],
                    ['disabled', 'Deaktiv'],
                    ['restricted', 'Məhdud'],
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(e[1]),
                        selected: _status == e[0],
                        onSelected: (_) => setState(() => _status = e[0]),
                      ),
                    ),
                ],
              ),
            ),
          ],
          Expanded(
            child: FutureBuilder<List<ManagedUser>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(child: Text(Api.errorText(snap.error!)));
                }
                final q = _search.text.trim().toLowerCase();
                final list = (snap.data ?? const <ManagedUser>[]).where((u) {
                  if (_role.isNotEmpty && u.role != _role) return false;
                  if (_status.isNotEmpty && u.status != _status) return false;
                  if (q.isEmpty) return true;
                  return u.displayName.toLowerCase().contains(q) ||
                      u.email.toLowerCase().contains(q) ||
                      u.phone.toLowerCase().contains(q) ||
                      u.guideCode.toLowerCase().contains(q);
                }).toList();
                if (list.isEmpty) {
                  return const Center(child: Text('İstifadəçi tapılmadı.'));
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final u = list[i];
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          child: Text(u.displayName.isEmpty
                              ? '?'
                              : u.displayName[0].toUpperCase()),
                        ),
                        title: Text(u.displayName),
                        subtitle: Text(
                          '${u.role} · ${u.statusLabel}'
                          '${u.email.isEmpty ? '' : ' · ${u.email}'}',
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'details') {
                              _openUser(u);
                            } else if (value == 'manage') {
                              _openManage(u);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'details',
                              child: Text('Məlumatlara bax'),
                            ),
                            PopupMenuItem(
                              value: 'manage',
                              child: Text('İdarə et'),
                            ),
                          ],
                        ),
                        onTap: () => _openUser(u),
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
}

class AdminUserDetailScreen extends StatefulWidget {
  const AdminUserDetailScreen({
    super.key,
    required this.user,
    required this.isSuperAdmin,
  });

  final ManagedUser user;
  final bool isSuperAdmin;

  @override
  State<AdminUserDetailScreen> createState() => _AdminUserDetailScreenState();
}

class _AdminUserDetailScreenState extends State<AdminUserDetailScreen> {
  late Future<AdminUserDetail> _detail =
      AdminOpsApi.userDetail(widget.user.userId);
  late String _avatarUrl = widget.user.avatarUrl;
  bool _busy = false;

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      _snack(done);
      setState(() => _detail = AdminOpsApi.userDetail(widget.user.userId));
    } catch (e) {
      _snack(Api.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeRole(String role) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rolu dəyiş'),
        content: Text('${widget.user.displayName} → $role?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Ləğv et')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Dəyiş')),
        ],
      ),
    );
    if (ok != true) return;
    await _run(
        () => AdminOpsApi.setRole(widget.user.userId, role), 'Rol dəyişdirildi.');
  }

  Future<void> _toggleStatus() async {
    final active = widget.user.status == 'active';
    await _run(
      () => AdminApi.setAccountStatus(widget.user.userId,
          status: active ? 'disabled' : 'active'),
      active ? 'Hesab deaktiv edildi.' : 'Hesab aktiv edildi.',
    );
  }

  Future<void> _setAvatar(String url) async {
    setState(() => _busy = true);
    try {
      await AdminApi.setUserAvatar(widget.user.userId, url);
      if (!mounted) return;
      setState(() => _avatarUrl = url);
      _snack(url.isEmpty
          ? 'Profil şəkli silindi.'
          : 'Profil şəkli yeniləndi.');
    } catch (e) {
      _snack(Api.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hesabı tam sil'),
        content: Text(
            '${widget.user.displayName} hesabı və şəxsi məlumatları birdəfəlik silinsin? Bu əməliyyat geri qaytarıla bilməz.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Ləğv et')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await AdminApi.deleteAccount(widget.user.userId);
      _snack('Hesab silindi.');
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      _snack(Api.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.user;
    final isAdminTarget = u.role == 'admin' || u.role == 'super_admin';
    return Scaffold(
      appBar: AppBar(title: Text(u.displayName)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
        children: [
          if (_busy) const LinearProgressIndicator(minHeight: 2),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor:
                        Theme.of(context).colorScheme.primaryContainer,
                    backgroundImage: _avatarUrl.isNotEmpty
                        ? NetworkImage(_avatarUrl)
                        : null,
                    child: _avatarUrl.isNotEmpty
                        ? null
                        : Text(
                            u.displayName.isEmpty
                                ? '?'
                                : u.displayName[0].toUpperCase(),
                            style: const TextStyle(
                                fontSize: 22, fontWeight: FontWeight.w700),
                          ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          u.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (u.email.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            u.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          '${u.role} · ${u.statusLabel}',
                          style: Theme.of(context)
                              .textTheme
                              .labelMedium
                              ?.copyWith(
                                  color:
                                      Theme.of(context).colorScheme.primary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _row('Ad', u.displayName),
                  _row('E-poçt', u.email.isEmpty ? '—' : u.email),
                  _row('Telefon', u.phone.isEmpty ? '—' : u.phone),
                  _row('Rol', u.role),
                  _row('Status', u.statusLabel),
                  _row('Bələdçi kodu', u.guideCode.isEmpty ? '—' : u.guideCode),
                  _row('Qeydiyyat tarixi',
                      u.createdAt == null ? '—' : dateText(u.createdAt)),
                  _row('Doğrulama', u.verificationLabel),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (!isAdminTarget || widget.isSuperAdmin) ...[
            Text('Profil şəkli',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            ImagePickerField(
              key: ValueKey('user-avatar-${u.userId}-$_avatarUrl'),
              label: 'Profil şəkli',
              initialUrl: _avatarUrl,
              onChanged: _setAvatar,
            ),
            if (_avatarUrl.isNotEmpty)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _busy ? null : () => _setAvatar(''),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Şəkli sil'),
                ),
              ),
          ],
          const SizedBox(height: 10),
          if (_busy) const SizedBox.shrink(),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!isAdminTarget ||
                  (widget.isSuperAdmin && u.role != 'super_admin'))
                FilledButton.tonal(
                  onPressed: _busy ? null : _toggleStatus,
                  child: Text(u.status == 'active'
                      ? 'Hesabı deaktiv et'
                      : 'Hesabı aktiv et'),
                ),
              if (widget.isSuperAdmin && u.role != 'super_admin')
                FilledButton.tonal(
                  onPressed: _busy ? null : () => _changeRole('super_admin'),
                  child: const Text('Super Admin et'),
                ),
              if (widget.isSuperAdmin && u.role == 'super_admin')
                FilledButton.tonal(
                  onPressed: _busy ? null : () => _changeRole('admin'),
                  child: const Text('Super Admin səlahiyyətini al'),
                ),
              if (widget.isSuperAdmin && u.role == 'guide')
                FilledButton.tonal(
                  onPressed: _busy ? null : () => _changeRole('admin'),
                  child: const Text('Admin et'),
                ),
              if (widget.isSuperAdmin && u.role == 'admin')
                FilledButton.tonal(
                  onPressed: _busy ? null : () => _changeRole('guide'),
                  child: const Text('Admin səlahiyyətini al'),
                ),
              if (!isAdminTarget)
                OutlinedButton.icon(
                  onPressed: _busy ? null : _delete,
                  icon: const Icon(Icons.delete_forever_outlined),
                  label: const Text('Hesabı sil'),
                ),
            ],
          ),
          const SizedBox(height: 14),
          FutureBuilder<AdminUserDetail>(
            future: _detail,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final d = snap.data ?? const AdminUserDetail();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Fəaliyyət statistikası',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        child: Column(
                          children: [
                            _row('Qazanılmış komissiya',
                                '${d.totalEarned.toStringAsFixed(2)} AZN'),
                            _row('Ödənilmiş çıxarış',
                                '${d.totalPaidOut.toStringAsFixed(2)} AZN'),
                            _row('Təsdiqlənmiş əməliyyat', '${d.approvedCount}'),
                            _row('Gözləyən əməliyyat', '${d.pendingCount}'),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (d.businesses.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text('Bağlı obyektlər',
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    for (final b in d.businesses)
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.storefront_outlined),
                        title: Text(b.name),
                        subtitle: Text(b.address),
                      ),
                  ],
                  const SizedBox(height: 12),
                  Text('Komissiya tarixçəsi',
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  if (d.commissions.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('Komissiya yazısı yoxdur.'),
                    )
                  else
                    for (final c in d.commissions.take(30))
                      ListTile(
                        dense: true,
                        title: Text('${c.amount.toStringAsFixed(2)} AZN'),
                        subtitle: Text(
                            '${c.status} · ${dateText(c.createdAt)}'),
                      ),
                  const SizedBox(height: 12),
                  Text('Çıxarış tarixçəsi',
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  if (d.payouts.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('Çıxarış sorğusu yoxdur.'),
                    )
                  else
                    for (final p in d.payouts.take(30))
                      ListTile(
                        dense: true,
                        title: Text('${p.amount.toStringAsFixed(2)} AZN'),
                        subtitle: Text(
                            '${p.statusLabel} · ${dateText(p.createdAt)}'),
                      ),
                  const SizedBox(height: 12),
                  Text('Əməliyyat tarixçəsi',
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  if (d.transactions.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('Əməliyyat yoxdur.'),
                    )
                  else
                    for (final t in d.transactions.take(30))
                      ListTile(
                        dense: true,
                        title: Text(
                            '${t.businessName} · ${t.gross.toStringAsFixed(2)} AZN'),
                        subtitle: Text(
                            '${t.statusLabel} · ${dateText(t.createdAt)}'),
                      ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: Text(label, style: Theme.of(context).textTheme.bodySmall),
            ),
            const SizedBox(width: 10),
            Flexible(
              flex: 2,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(value,
                    maxLines: 1,
                    textAlign: TextAlign.end,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      );
}
