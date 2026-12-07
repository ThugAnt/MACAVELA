import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/async_view.dart';
import '../../core/money.dart';
import '../../data/cash_out_store.dart';
import '../../data/guide_profile.dart';
import '../../data/repository.dart';
import '../../models/guide_balance.dart';
import 'cash_out_screen.dart';
import 'transactions_screen.dart';

class BalanceScreen extends StatelessWidget {
  const BalanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AsyncView<GuideBalance>(
        load: Repository.balance,
        builder: (context, b) {
          return ValueListenableBuilder<List<CashOutRequest>>(
            valueListenable: CashOutStore.requests,
            builder: (context, _, __) {
              final available = CashOutStore.availableFrom(b.available);
              final withdrawn = CashOutStore.withdrawnQepik;
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  _BankCard(balance: available),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => CashOutScreen(available: available),
                        ),
                      );
                    },
                    icon: const Icon(Icons.payments_outlined),
                    label: Text(context.tr('cashout.button')),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(
                            Icons.account_balance_wallet_outlined,
                          ),
                          title: Text(context.tr('balance.available')),
                          trailing: Text(
                            available.toString(),
                            style:
                                const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        const Divider(height: 1),
                    _AmountTile(
                      icon: Icons.hourglass_empty,
                      label: context.tr('balance.pending'),
                      amount: b.pending,
                      title: context.tr('balance.pendingTitle'),
                      filter: TransactionFilter.pending,
                    ),
                    _AmountTile(
                      icon: Icons.check_circle_outline,
                      label: context.tr('balance.paid'),
                      amount: b.paid,
                      title: context.tr('balance.paidTitle'),
                      filter: TransactionFilter.paid,
                    ),
                    _AmountTile(
                      icon: Icons.cancel_outlined,
                      label: context.tr('balance.cancelled'),
                      amount: b.cancelled,
                      title: context.tr('balance.cancelledTitle'),
                      filter: TransactionFilter.cancelled,
                    ),
                    const Divider(height: 1),
                        _AmountTile(
                          icon: Icons.summarize_outlined,
                          label: context.tr('balance.total'),
                          amount: b.totalEarned,
                          title: context.tr('balance.totalTitle'),
                          filter: TransactionFilter.total,
                        ),
                        if (withdrawn > 0) ...[
                          const Divider(height: 1),
                          ListTile(
                            leading:
                                const Icon(Icons.payments_outlined),
                            title: Text(context.tr('cashout.withdrawn')),
                            trailing: Text(
                              Money(withdrawn).toString(),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      CashOutScreen(available: available),
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// 16 rəqəmli kart nömrəsi olan bank kartı görünüşü.
class _BankCard extends StatelessWidget {
  const _BankCard({required this.balance});

  final Money balance;

  @override
  Widget build(BuildContext context) {
    final profile = GuideProfile.current;
    final expiry = GuideValidity.validUntil.value;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [Color(0xFF0B1F3A), Color(0xFF1E3A5F)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'MACAVELA',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2.5,
                ),
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    context.tr('balance.available'),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 11,
                    ),
                  ),
                  Text(
                    balance.toString(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Container(
                width: 42,
                height: 32,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  gradient: const LinearGradient(
                    colors: [Color(0xFFF2D27A), Color(0xFFC99A2E)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Icon(
                Icons.contactless_outlined,
                color: Colors.white.withValues(alpha: 0.8),
                size: 24,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            context.tr('balance.cardNumber'),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 10,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatCardNumber(profile.cardNumber),
              maxLines: 1,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w600,
                letterSpacing: 2,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('balance.cardHolder'),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.6),
                        fontSize: 9,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      profile.fullName.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('balance.validThru'),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 9,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    cardExpiry(expiry),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AmountTile extends StatelessWidget {
  const _AmountTile({
    required this.icon,
    required this.label,
    required this.amount,
    required this.title,
    required this.filter,
  });

  final IconData icon;
  final String label;
  final Money amount;
  final String title;
  final TransactionFilter filter;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            amount.toString(),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right),
        ],
      ),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => TransactionsScreen(title: title, filter: filter),
          ),
        );
      },
    );
  }
}
