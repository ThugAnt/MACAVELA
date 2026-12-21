import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/app_theme.dart';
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
      _toast(context.tr('common.invalidAmount'));
      return;
    }
    if (_receipt.text.trim().isEmpty) {
      _toast(context.tr('purchase.receiptRequired'));
      return;
    }
    final card = _card.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (card.isNotEmpty && card.length < 4) {
      _toast(context.tr('purchase.cardLast4'));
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
    final theme = Theme.of(context);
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
            Text(
              context.tr('purchase.title'),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(
                  Icons.storefront_outlined,
                  size: 16,
                  color: LuxuryColors.gold,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    widget.biz.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: LuxuryColors.muted,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _amount,
              enabled: !readOnly,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: context.tr('purchase.amount'),
                hintText: '100.00',
                prefixIcon: const Icon(Icons.payments_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _receipt,
              enabled: !readOnly,
              decoration: InputDecoration(
                labelText: context.tr('purchase.receipt'),
                hintText: context.tr('purchase.receiptHint'),
                prefixIcon: const Icon(Icons.receipt_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _tourist,
              enabled: !readOnly,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: context.tr('purchase.tourist'),
                prefixIcon: const Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _card,
              enabled: !readOnly,
              keyboardType: TextInputType.number,
              maxLength: 8,
              decoration: InputDecoration(
                labelText: context.tr('purchase.cardLast8'),
                hintText: '12345678',
                counterText: '',
                prefixIcon: const Icon(Icons.credit_card),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0x0DFFFFFF),
                borderRadius: BorderRadius.circular(LuxuryRadii.sm),
                border: Border.all(color: LuxuryColors.cardBorder),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 16,
                    color: LuxuryColors.muted,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.tr('purchase.note'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: readOnly || _busy ? null : _submit,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                child: _busy
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(context.tr(
                        readOnly ? 'purchase.notVerified' : 'common.send')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
