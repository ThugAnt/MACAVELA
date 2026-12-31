import 'package:flutter/material.dart';

import '../../data/admin_ops_api.dart';
import '../../models/sb_models.dart';

/// Admin audit jurnalı (`security_audit_log`). Yalnız oxuma.
class AdminAuditScreen extends StatefulWidget {
  const AdminAuditScreen({super.key});

  @override
  State<AdminAuditScreen> createState() => _AdminAuditScreenState();
}

class _AdminAuditScreenState extends State<AdminAuditScreen> {
  late Future<List<AdminAuditEntry>> _future = AdminOpsApi.auditLog();
  String _filter = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Audit jurnalı'),
        actions: [
          IconButton(
            onPressed: () => setState(() => _future = AdminOpsApi.auditLog()),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<AdminAuditEntry>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final rows = snap.data ?? const <AdminAuditEntry>[];
          final list = _filter.isEmpty
              ? rows
              : rows.where((r) {
                  final q = _filter.toLowerCase();
                  return r.tableName.toLowerCase().contains(q) ||
                      r.action.toLowerCase().contains(q) ||
                      r.actorRole.toLowerCase().contains(q);
                }).toList();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                child: TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Cədvəl, hadisə və ya rol üzrə axtar',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _filter = v.trim()),
                ),
              ),
              Expanded(
                child: list.isEmpty
                    ? const Center(child: Text('Audit qeydi tapılmadı.'))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
                        itemCount: list.length,
                        itemBuilder: (context, i) {
                          final a = list[i];
                          return Card(
                            child: ListTile(
                              dense: true,
                              leading: const Icon(Icons.shield_outlined),
                              title: Text(
                                  '${a.tableName.isEmpty ? 'sistem' : a.tableName} · ${a.action}'),
                              subtitle: Text(
                                '${a.actorRole} · ${dateText(a.occurredAt)}'
                                '${a.details.isEmpty ? '' : '\n${a.details}'}',
                              ),
                              isThreeLine: a.details.isNotEmpty,
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
