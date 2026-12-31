import 'package:flutter/material.dart';

import '../../data/admin_ops_api.dart';
import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';

/// Komissiya qaydaları: faiz/sabit məbləğ, tarixlər, versiyalar.
/// Obyektin qaydasına toxunanda birbaşa redaktə açılır.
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

  Future<void> _editRule(AdminCommissionRule rule) async {
    final result = await showDialog<_RuleDraft>(
      context: context,
      builder: (_) => _RuleDialog(rule: rule),
    );
    if (result == null) return;
    await _run(
      () => AdminOpsApi.addCommissionRule(
        businessId: rule.businessId,
        type: result.type,
        value: result.value,
        validFrom: result.validFrom,
        validTo: result.validTo,
        label: result.label,
      ),
      'Komissiya yeniləndi.',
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
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.edit_outlined, size: 18),
                            const SizedBox(width: 4),
                            Switch(
                              value: r.isActive,
                              onChanged: (_) => _toggle(r),
                            ),
                          ],
                        ),
                        onTap: _busy ? null : () => _editRule(r),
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

class _RuleDraft {
  const _RuleDraft({
    required this.type,
    required this.value,
    this.validFrom,
    this.validTo,
    this.label = '',
  });

  final String type;
  final double value;
  final DateTime? validFrom;
  final DateTime? validTo;
  final String label;
}

class _RuleDialog extends StatefulWidget {
  const _RuleDialog({required this.rule});

  final AdminCommissionRule rule;

  @override
  State<_RuleDialog> createState() => _RuleDialogState();
}

class _RuleDialogState extends State<_RuleDialog> {
  late String _type = widget.rule.type;
  late final _value = TextEditingController(
    text: widget.rule.value == widget.rule.value.roundToDouble()
        ? widget.rule.value.toStringAsFixed(0)
        : widget.rule.value.toString(),
  );
  late final _label = TextEditingController(text: widget.rule.label);
  late DateTime? _from = widget.rule.validFrom;
  late DateTime? _to = widget.rule.validTo;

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

  String _dateLabel(DateTime? d) => d == null
      ? '—'
      : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Komissiya: ${widget.rule.businessName}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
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
                    child: Text('Başlama: ${_dateLabel(_from)}'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _pickDate(false),
                    child: Text('Bitmə: ${_dateLabel(_to)}'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              'Qeyd: yeni ayar köhnə qaydanı deaktiv edir, keçmiş əməliyyatların komissiyası dəyişmir.',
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
            if (v == null || v <= 0) return;
            Navigator.pop(
              context,
              _RuleDraft(
                type: _type,
                value: v,
                validFrom: _from,
                validTo: _to,
                label: _label.text.trim(),
              ),
            );
          },
          child: const Text('Saxla'),
        ),
      ],
    );
  }
}
