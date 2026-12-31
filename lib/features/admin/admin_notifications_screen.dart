import 'package:flutter/material.dart';

import '../../data/admin_api.dart';
import '../../data/admin_ops_api.dart';
import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';

/// Admin bildirişləri: rol/istifadəçi üzrə göndəriş və tarixçə.
class AdminNotificationsScreen extends StatefulWidget {
  const AdminNotificationsScreen({super.key});

  @override
  State<AdminNotificationsScreen> createState() =>
      _AdminNotificationsScreenState();
}

class _AdminNotificationsScreenState extends State<AdminNotificationsScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  String _audience = 'all';
  List<ManagedUser> _users = const <ManagedUser>[];
  String? _userId;
  bool _busy = false;
  late Future<List<AdminNotificationRow>> _history =
      AdminOpsApi.notificationHistory();

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    try {
      final u = await AdminApi.users();
      if (mounted) setState(() => _users = u);
    } catch (_) {
      // İstifadəçi siyahısı yüklənmədi — fərdi göndəriş seçilmir.
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _send() async {
    if (_title.text.trim().isEmpty || _body.text.trim().isEmpty) {
      _snack('Başlıq və mətni doldurun.');
      return;
    }
    if (_audience == 'user' && _userId == null) {
      _snack('İstifadəçi seçin.');
      return;
    }
    setState(() => _busy = true);
    try {
      final count = await AdminOpsApi.sendNotification(
        title: _title.text,
        body: _body.text,
        audience: _audience,
        userId: _audience == 'user' ? _userId : null,
      );
      _snack('Bildiriş $count istifadəçiyə göndərildi.');
      _title.clear();
      _body.clear();
      setState(() => _history = AdminOpsApi.notificationHistory());
    } catch (e) {
      _snack(Api.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Bildirişlər'),
          actions: [
            IconButton(
              onPressed: () =>
                  setState(() => _history = AdminOpsApi.notificationHistory()),
              icon: const Icon(Icons.refresh),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Göndər'),
              Tab(text: 'Tarixçə'),
            ],
          ),
        ),
        body: Column(
          children: [
            if (_busy) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: TabBarView(
                children: [
                  ListView(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
                    children: [
                      DropdownButtonFormField<String>(
                        value: _audience,
                        decoration: const InputDecoration(
                          labelText: 'Auditoriya',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'all', child: Text('Bütün istifadəçilər')),
                          DropdownMenuItem(value: 'guide', child: Text('Yalnız Guide')),
                          DropdownMenuItem(value: 'business', child: Text('Yalnız Business')),
                          DropdownMenuItem(value: 'user', child: Text('Ayrı istifadəçi')),
                        ],
                        onChanged: (v) => setState(() => _audience = v ?? 'all'),
                      ),
                      if (_audience == 'user') ...[
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          value: _userId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'İstifadəçi',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            for (final u in _users)
                              DropdownMenuItem(
                                value: u.userId,
                                child: Text(
                                  '${u.displayName} · ${u.role}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (v) => setState(() => _userId = v),
                        ),
                      ],
                      const SizedBox(height: 10),
                      TextField(
                        controller: _title,
                        decoration: const InputDecoration(
                          labelText: 'Başlıq',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _body,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          labelText: 'Mətn',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _busy ? null : _send,
                        icon: const Icon(Icons.send),
                        label: const Text('Göndər'),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Bildiriş serverdə icazə yoxlaması ilə göndərilir; yalnız admin və ya super admin göndərə bilər.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                  FutureBuilder<List<AdminNotificationRow>>(
                    future: _history,
                    builder: (context, snap) {
                      if (snap.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final list = snap.data ?? const <AdminNotificationRow>[];
                      if (list.isEmpty) {
                        return const Center(child: Text('Bildiriş yoxdur.'));
                      }
                      return ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                        itemCount: list.length,
                        itemBuilder: (context, i) {
                          final n = list[i];
                          return Card(
                            child: ListTile(
                              dense: true,
                              title: Text(n.title,
                                  style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text(
                                '${n.body}\n${dateText(n.createdAt)} · '
                                '${n.read ? 'Oxunub' : 'Oxunmayıb'} · '
                                '${n.pushedAt == null ? 'Push gözləyir' : 'Push göndərilib'}',
                              ),
                              isThreeLine: true,
                            ),
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
