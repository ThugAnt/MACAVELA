import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_settings.dart';
import '../../core/money.dart';
import '../../data/app_events.dart';
import '../../data/cash_out_store.dart';

/// Kart məlumatları bölməsindəki nağdlaşdırma:
/// 16 rəqəmli kart + bitmə müddəti -> 4 rəqəmli bildiriş kodu -> təsdiq.
class CashOutScreen extends StatefulWidget {
  const CashOutScreen({super.key, required this.available});

  final Money available;

  @override
  State<CashOutScreen> createState() => _CashOutScreenState();
}

class _CashOutScreenState extends State<CashOutScreen> {
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _card = TextEditingController();
  final TextEditingController _expiry = TextEditingController();
  final TextEditingController _code = TextEditingController();

  bool _codeSent = false;
  bool _done = false;
  String? _error;
  CashOutRequest? _request;

  @override
  void initState() {
    super.initState();
    _amount.text = _plainAmount(widget.available);
  }

  @override
  void dispose() {
    _amount.dispose();
    _card.dispose();
    _expiry.dispose();
    _code.dispose();
    super.dispose();
  }

  String _plainAmount(Money money) {
    final whole = money.qepik ~/ 100;
    final frac = money.qepik % 100;
    return frac == 0 ? '$whole' : '$whole.${frac.toString().padLeft(2, '0')}';
  }

  Money get _available =>
      CashOutStore.availableFrom(widget.available);

  void _sendCode() {
    final digits = _card.text.replaceAll(RegExp(r'\D'), '');
    final expiryDigits = _expiry.text.replaceAll(RegExp(r'\D'), '');

    if (digits.length != 16) {
      setState(() => _error = context.tr('cashout.invalidCard'));
      return;
    }
    if (!_validExpiry(expiryDigits)) {
      setState(() => _error = context.tr('cashout.invalidExpiry'));
      return;
    }
    Money amount;
    try {
      amount = Money.parse(_amount.text.trim().replaceAll(',', '.'));
    } catch (_) {
      setState(() => _error = context.tr('cashout.invalidAmount'));
      return;
    }
    if (amount.qepik <= 0 || amount.qepik > _available.qepik) {
      setState(() => _error = context.tr('cashout.invalidAmount'));
      return;
    }

    final request = CashOutRequest(
      id: 'cash-${DateTime.now().millisecondsSinceEpoch}',
      cardNumber: digits,
      expiry: '${expiryDigits.substring(0, 2)}/${expiryDigits.substring(2)}',
      amount: amount,
      code: CashOutStore.newCode(),
      createdAt: DateTime.now(),
    );

    setState(() {
      _error = null;
      _request = request;
      _codeSent = true;
      _code.clear();
    });
  }

  bool _validExpiry(String digits) {
    if (digits.length != 4) return false;
    final month = int.tryParse(digits.substring(0, 2));
    final year = int.tryParse(digits.substring(2));
    if (month == null || year == null) return false;
    if (month < 1 || month > 12) return false;
    final now = DateTime.now();
    // Kart bitmə müddəti ayın sonuna qədər etibarlıdır.
    final expiryEnd = DateTime(2000 + year, month + 1, 1);
    return expiryEnd.isAfter(now);
  }

  void _resendCode() {
    final current = _request;
    if (current == null) return;
    final renewed = CashOutRequest(
      id: current.id,
      cardNumber: current.cardNumber,
      expiry: current.expiry,
      amount: current.amount,
      code: CashOutStore.newCode(),
      createdAt: current.createdAt,
    );
    setState(() {
      _request = renewed;
      _code.clear();
      _error = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.tr('cashout.resent'))),
    );
  }

  void _confirm() {
    final request = _request;
    if (request == null) return;
    if (_code.text.trim() != request.code) {
      setState(() => _error = context.tr('cashout.wrongCode'));
      return;
    }
    CashOutStore.complete(request);
    AppEvents.add(AppEventKind.cashOut, <String, String>{
      'amount': request.amount.toString(),
      'card': request.maskedCard,
    });
    setState(() {
      _error = null;
      _done = true;
      _codeSent = false;
    });
  }

  void _reset() {
    setState(() {
      _done = false;
      _codeSent = false;
      _request = null;
      _error = null;
      _code.clear();
      _card.clear();
      _expiry.clear();
      _amount.text = _plainAmount(_available);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('cashout.title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          _availableCard(scheme),
          const SizedBox(height: 16),
          if (_done)
            _successCard(scheme)
          else if (_codeSent)
            _codeCard(scheme)
          else
            _formCard(),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: TextStyle(color: scheme.error, fontSize: 13),
            ),
          ],
          const SizedBox(height: 20),
          _history(scheme),
        ],
      ),
    );
  }

  Widget _availableCard(ColorScheme scheme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [scheme.primary, scheme.primary.withValues(alpha: 0.78)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.account_balance_wallet_outlined,
                  color: scheme.onPrimary, size: 20),
              const SizedBox(width: 8),
              Text(
                context.tr('balance.available'),
                style: TextStyle(
                  color: scheme.onPrimary.withValues(alpha: 0.8),
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _available.toString(),
            style: TextStyle(
              color: scheme.onPrimary,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _formCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('cashout.cardInfo'),
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amount,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: InputDecoration(
                labelText: context.tr('cashout.amount'),
                prefixIcon: const Icon(Icons.payments_outlined),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _card,
              keyboardType: TextInputType.number,
              inputFormatters: [_CardNumberFormatter()],
              decoration: InputDecoration(
                labelText: context.tr('cashout.cardNumber'),
                hintText: '0000 0000 0000 0000',
                prefixIcon: const Icon(Icons.credit_card),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _expiry,
              keyboardType: TextInputType.number,
              inputFormatters: [_ExpiryFormatter()],
              decoration: InputDecoration(
                labelText: context.tr('cashout.expiry'),
                hintText: 'MM/YY',
                prefixIcon: const Icon(Icons.event_outlined),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _sendCode,
                icon: const Icon(Icons.sms_outlined),
                label: Text(context.tr('cashout.sendCode')),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              context.tr('cashout.note'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _codeCard(ColorScheme scheme) {
    final request = _request;
    if (request == null) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.notifications_active_outlined, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.tr('cashout.sent'),
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${request.maskedCard} • ${request.amount}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.secondaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('cashout.notification'),
                    style: TextStyle(
                      color: scheme.onSecondaryContainer,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    context.tr('cashout.codeIs', {'code': request.code}),
                    style: TextStyle(
                      color: scheme.onSecondaryContainer,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 4,
                      fontSize: 18,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              maxLength: 4,
              onChanged: (_) => setState(() {}),
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: context.tr('cashout.code'),
                prefixIcon: const Icon(Icons.password_outlined),
                counterText: '',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _code.text.length == 4 ? _confirm : null,
                child: Text(context.tr('cashout.confirm')),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _resendCode,
                child: Text(context.tr('cashout.resend')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _successCard(ColorScheme scheme) {
    final request = _request;
    return Card(
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.check_circle,
                    color: scheme.onPrimaryContainer, size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.tr('cashout.done'),
                    style: TextStyle(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (request != null)
              Text(
                context.tr('cashout.doneBody', {
                  'amount': request.amount.toString(),
                  'card': request.maskedCard,
                }),
                style: TextStyle(color: scheme.onPrimaryContainer),
              ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(context.tr('cashout.close')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _reset,
                    child: Text(context.tr('cashout.newRequest')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _history(ColorScheme scheme) {
    return ValueListenableBuilder<List<CashOutRequest>>(
      valueListenable: CashOutStore.requests,
      builder: (context, items, _) {
        final completed =
            items.where((r) => r.completed).toList().reversed.toList();
        return Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.history, color: scheme.primary),
                    const SizedBox(width: 8),
                    Text(
                      context.tr('cashout.history'),
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (completed.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(context.tr('cashout.historyEmpty')),
                  )
                else
                  for (final item in completed)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Icon(Icons.south_west,
                          color: scheme.primary, size: 20),
                      title: Text(item.maskedCard),
                      subtitle: Text(formatDateTime(item.createdAt)),
                      trailing: Text(
                        item.amount.toString(),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Kart nömrəsini 4-4 qruplaşdırır və 16 rəqəmlə məhdudlaşdırır.
class _CardNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final limited = digits.length > 16 ? digits.substring(0, 16) : digits;
    final buffer = StringBuffer();
    for (var i = 0; i < limited.length; i++) {
      if (i > 0 && i % 4 == 0) buffer.write(' ');
      buffer.write(limited[i]);
    }
    final text = buffer.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// Bitmə müddətini "MM/YY" kimi formatlaşdırır.
class _ExpiryFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final limited = digits.length > 4 ? digits.substring(0, 4) : digits;
    final text = limited.length > 2
        ? '${limited.substring(0, 2)}/${limited.substring(2)}'
        : limited;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
