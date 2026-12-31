import 'package:flutter/material.dart';

import '../../data/admin_api.dart';
import '../../data/admin_ops_api.dart';
import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';

/// Komissiya qaydaları: faiz/sabit məbləğ, tarixlər, versiyalar.
/// Yeni qayda yalnız gələcək əməliyyatlara tətbiq olunur.
class AdminCommissionsScreen extends StatefulWidget {
  const AdminCommissionsScreen({super.key});

  @override
  State<AdminCommissionsScreen> createState() => _AdminCommissionsScreenState();
}

class _AdminCommissionsScreenState extends State<AdminCommissionsScreen> {
  late Future<List<AdminCommissionRule>> _future = AdminOpsApi.commissionRules();
  String _search = '';
  bool _busy = false;

  void _reload() =>
      setState(() => _future = AdminOpsApi.commissionRules());

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) _snack(done);
      _reload();
    } catch (e) {
      _snack(Api.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addRule() async {
    final businesses = await AdminApi.businesses();
    if (!mounted) return;
    if (businesses.isEmpty) {
      _snack('Əvvəlcə obyekt yaradın.');
      return;
    }
    final result = await showDialog<_RuleDraft>(
      context: context,
      builder: (_) => _RuleDialog(businesses: businesses),
    );
    if (result == null) return;
    await _run(
      () => AdminOpsApi.addCommissionRule(
        businessId: result.businessId,
        type: result.type,
        value: result.value,
        validFrom: result.validFrom,
        validTo: result.validTo,
        label: result.label,
      ),
      'Komissiya qaydası yaradıldı.',
    );
  }

  Future<void> _toggle(AdminCommissionRule r) async {
    await _run(
      () => AdminOpsApi.toggleCommissionRule(r.id, !r.isActive),
      r.isActive ? 'Qayda deaktiv edildi.' : 'Qayda aktiv edildi.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Komissiya qaydaları'),
        actions: [
          IconButton(
            tooltip: 'Yenilə',
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Yeni qayda',
            onPressed: _addRule,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_busy) const LinearProgressIndicator(minHeight: 2),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Obyekt üzrə axtar',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<AdminCommissionRule>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final all = snap.data ?? const <AdminCommissionRule>[];
                final rules = _search.isEmpty
                    ? all
                    : all
                        .where((r) =>
                            r.businessName.toLowerCase().contains(_search))
                        .toList();
                if (rules.isEmpty) {
                  return const Center(
                      child: Text('Komissiya qaydası tapılmadı.'));
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
                  itemCount: rules.length,
                  itemBuilder: (context, i) {
                    final r = rules[i];
                    return Card(
                      child: ListTile(
                        title: Text('${r.businessName} · ${r.valueLabel}'),
                        subtitle: Text(
                          'v${r.version} · ${r.type == 'fixed' ? 'Sabit' : 'Faiz'} · '
                          '${r.isActive ? 'Aktiv' : 'Deaktiv'}'
                          '${r.label.isEmpty ? '' : ' · ${r.label}'}\n'
                          '${r.validFrom == null ? '' : 'Başlama: ${dateText(r.validFrom)} '}'
                          '${r.validTo == null ? '' : 'Bitmə: ${dateText(r.validTo)}'}',
                        ),
                        isThreeLine: true,
                        trailing: Switch(
                          value: r.isActive,
                          onChanged: (_) => _toggle(r),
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addRule,
        icon: const Icon(Icons.add),
        label: const Text('Yeni qayda'),
      ),
    );
  }
}

class _RuleDraft {
  const _RuleDraft({
    required this.businessId,
    required this.type,
    required this.value,
    this.validFrom,
    this.validTo,
    this.label = '',
  });

  final String businessId;
  final String type;
  final double value;
  final DateTime? validFrom;
  final DateTime? validTo;
  final String label;
}

class _RuleDialog extends StatefulWidget {
  const _RuleDialog({required this.businesses});

  final List<AdminBusiness> businesses;

  @override
  State<_RuleDialog> createState() => _RuleDialogState();
}

class _RuleDialogState extends State<_RuleDialog> {
  String? _businessId;
  String _type = 'percent';
  final _value = TextEditingController(text: '10');
  final _label = TextEditingController();
  DateTime? _from = DateTime.now();
  DateTime? _to;

  @override
  void dispose() {
    _value.dispose();
    _label.dispose();
    super.dispose();
  }

  Future<void> _pickDate(bool from) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: from ? (_from ?? now) : (_to ?? now),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null) return;
    setState(() {
      if (from) {
        _from = picked;
      } else {
        _to = picked;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Yeni komissiya qaydası'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              value: _businessId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Obyekt',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final b in widget.businesses)
                  DropdownMenuItem(value: b.id, child: Text(b.name)),
              ],
              onChanged: (v) => setState(() => _businessId = v),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _type,
              decoration: const InputDecoration(
                labelText: 'Növ',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'percent', child: Text('Faiz (%)')),
                DropdownMenuItem(value: 'fixed', child: Text('Sabit məbləğ (AZN)')),
              ],
              onChanged: (v) => setState(() => _type = v ?? 'percent'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _value,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: _type == 'fixed' ? 'Məbləğ (AZN)' : 'Faiz (%)',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _label,
              decoration: const InputDecoration(
                labelText: 'Qeyd (istəyə bağlı)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _pickDate(true),
                    child: Text('Başlama: ${_from == null ? '—' : '${_from!.year}-${_from!.month.toString().padLeft(2, '0')}-${_from!.day.toString().padLeft(2, '0')}'}'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _pickDate(false),
                    child: Text('Bitmə: ${_to == null ? '—' : '${_to!.year}-${_to!.month.toString().padLeft(2, '0')}-${_to!.day.toString().padLeft(2, '0')}'}'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              'Qeyd: köhnə qayda deaktiv olur, keçmiş əməliyyatların komissiyası dəyişmir.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Ləğv et'),
        ),
        FilledButton(
          onPressed: () {
            final v = double.tryParse(_value.text.trim().replaceAll(',', '.'));
            if (_businessId == null || v == null || v <= 0) return;
            Navigator.pop(
              context,
              _RuleDraft(
                businessId: _businessId!,
                type: _type,
                value: v,
                validFrom: _from,
                validTo: _to,
                label: _label.text.trim(),
              ),
            );
          },
          child: const Text('Yarat'),
        ),
      ],
    );
  }
}
