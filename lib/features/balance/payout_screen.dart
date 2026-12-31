import 'package:flutter/material.dart';

import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';

/// Bələdçi üçün server əsaslı çıxarış sorğusu və status izləmə.
/// Balans və məbləğ serverdə yoxlanılır; tətbiq yalnız sorğu göndərir.
class PayoutScreen extends StatefulWidget {
  const PayoutScreen({super.key});

  @override
  State<PayoutScreen> createState() => _PayoutScreenState();
}

class _PayoutScreenState extends State<PayoutScreen> {
  late Future<List<Map<String, dynamic>>> _payouts = Api.payouts();
  final _amount = TextEditingController();
  double _available = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Api.balance().then((b) {
      if (mounted) setState(() => _available = b.available);
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String _statusLabel(Object? s) {
    switch ('$s') {
      case 'processing':
        return 'Emal olunur';
      case 'paid':
        return 'Ödənilib';
      case 'rejected':
        return 'Rədd edilib';
      default:
        return 'Gözləyir';
    }
  }

  Future<void> _request() async {
    final amount = double.tryParse(_amount.text.trim().replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      _snack('Məbləğ düzgün deyil.');
      return;
    }
    setState(() => _busy = true);
    try {
      await Api.requestPayout(amount);
      _amount.clear();
      _snack('Çıxarış sorğusu göndərildi.');
      setState(() => _payouts = Api.payouts());
    } catch (e) {
      _snack(Api.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Çıxarış sorğusu')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Mövcud balans: ${_available.toStringAsFixed(2)} AZN',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _amount,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Məbləğ (AZN)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _busy ? null : _request,
                    icon: const Icon(Icons.payments_outlined),
                    label: const Text('Sorğu göndər'),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Məbləğ serverdə balansdan yoxlanılır. Ödəniş real bank köçürməsi ilə admin tərəfindən edilir; '
                    'bu ekran yalnız sorğu və statusu göstərir.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text('Sorğuların tarixçəsi',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _payouts,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final list = snap.data ?? const [];
              if (list.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('Çıxarış sorğusu yoxdur.'),
                );
              }
              return Column(
                children: [
                  for (final p in list)
                    Card(
                      child: ListTile(
                        title: Text(
                            '${asDouble(p['amount']).toStringAsFixed(2)} ${p['currency'] ?? 'AZN'}'),
                        subtitle: Text(
                          '${_statusLabel(p['status'])} · ${dateText(DateTime.tryParse('${p['created_at'] ?? ''}'))}'
                          '${(p['provider_ref'] ?? '').toString().isEmpty ? '' : ' · ${p['provider_ref']}'}',
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
