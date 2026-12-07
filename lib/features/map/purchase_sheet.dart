import 'package:flutter/material.dart';

import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';

/// Alış sorğusu pəncərəsi: məbləğ, qəbz nömrəsi, turist və kartın son rəqəmləri.
/// Komissiya burada hesablanmır — yalnız serverdə hesablanır.
Future<bool?> showPurchaseSheet(
  BuildContext context,
  Biz biz, {
  bool readOnly = false,
  String initialCard = '',
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _PurchaseSheet(
      biz: biz,
      readOnly: readOnly,
      initialCard: initialCard,
    ),
  );
}

class _PurchaseSheet extends StatefulWidget {
  const _PurchaseSheet({
    required this.biz,
    required this.readOnly,
    required this.initialCard,
  });

  final Biz biz;
  final bool readOnly;
  final String initialCard;

  @override
  State<_PurchaseSheet> createState() => _PurchaseSheetState();
}

class _PurchaseSheetState extends State<_PurchaseSheet> {
  final _amount = TextEditingController();
  final _receipt = TextEditingController();
  final _tourist = TextEditingController();
  final _card = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final digits = widget.initialCard.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isNotEmpty) {
      _card.text =
          digits.length > 8 ? digits.substring(digits.length - 8) : digits;
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _receipt.dispose();
    _tourist.dispose();
    _card.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amount.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      _toast('Məbləği düzgün yazın.');
      return;
    }
    if (_receipt.text.trim().isEmpty) {
      _toast('Qəbz nömrəsini yazın.');
      return;
    }
    final card = _card.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (card.isNotEmpty && card.length < 4) {
      _toast('Kartın son 4 rəqəmini yazın.');
      return;
    }
    setState(() => _busy = true);
    try {
      await Api.createTransaction(
        business: widget.biz,
        amount: amount,
        receiptRef: _receipt.text,
        touristName: _tourist.text,
        cardLast8: card,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      _toast(Api.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final readOnly = widget.readOnly;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Alış qeydə al',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(widget.biz.name,
                style: TextStyle(color: Theme.of(context).hintColor)),
            const SizedBox(height: 18),
            TextField(
              controller: _amount,
              enabled: !readOnly,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Alış məbləği (AZN)',
                hintText: '100.00',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.payments_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _receipt,
              enabled: !readOnly,
              decoration: const InputDecoration(
                labelText: 'Qəbz nömrəsi',
                hintText: 'Məs. 0012345',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.receipt_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _tourist,
              enabled: !readOnly,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Turistin adı (istəyə bağlı)',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _card,
              enabled: !readOnly,
              keyboardType: TextInputType.number,
              maxLength: 8,
              decoration: const InputDecoration(
                labelText: 'Kartın son 8 rəqəmi (istəyə bağlı)',
                hintText: '12345678',
                counterText: '',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.credit_card),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Komissiya serverdə hesablanır və obyekt təsdiqindən sonra '
              'balansınıza düşür.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: readOnly || _busy ? null : _submit,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                ),
                child: _busy
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(readOnly ? 'Hesab təsdiqlənməyib' : 'Göndər'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
