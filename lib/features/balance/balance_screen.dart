import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/app_theme.dart';
import '../../core/async_view.dart';
import '../../core/money.dart';
import '../../core/ui_kit.dart';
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
              final theme = Theme.of(context);
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
                children: [
                  Text(
                    context.tr('nav.wallet'),
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 16),
                  _BankCard(balance: available),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => CashOutScreen(available: available),
                        ),
                      );
                    },
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    icon: const Icon(Icons.payments_outlined),
                    label: Text(context.tr('cashout.button')),
                  ),
                  const SizedBox(height: 20),
                  LuxuryCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        LuxuryRow(
                          icon: Icons.account_balance_wallet_outlined,
                          title: context.tr('balance.available'),
                          trailing: Text(
                            available.toString(),
                            style: TextStyle(
                              color: LuxuryColors.goldSoft,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          onTap: null,
                        ),
                        const Divider(height: 1, indent: 68),
                        _AmountTile(
                          icon: Icons.hourglass_empty,
                          label: context.tr('balance.pending'),
                          amount: b.pending,
                          title: context.tr('balance.pendingTitle'),
                          filter: TransactionFilter.pending,
                          color: LuxuryColors.warning,
                        ),
                        _AmountTile(
                          icon: Icons.check_circle_outline,
                          label: context.tr('balance.paid'),
                          amount: b.paid,
                          title: context.tr('balance.paidTitle'),
                          filter: TransactionFilter.paid,
                          color: LuxuryColors.success,
                        ),
                        _AmountTile(
                          icon: Icons.cancel_outlined,
                          label: context.tr('balance.cancelled'),
                          amount: b.cancelled,
                          title: context.tr('balance.cancelledTitle'),
                          filter: TransactionFilter.cancelled,
                          color: LuxuryColors.danger,
                        ),
                        _AmountTile(
                          icon: Icons.summarize_outlined,
                          label: context.tr('balance.total'),
                          amount: b.totalEarned,
                          title: context.tr('balance.totalTitle'),
                          filter: TransactionFilter.total,
                          color: LuxuryColors.gold,
                          divider: false,
                        ),
                        if (withdrawn > 0) ...[
                          const Divider(height: 1, indent: 68),
                          LuxuryRow(
                            icon: Icons.payments_outlined,
                            title: context.tr('cashout.withdrawn'),
                            iconColor: LuxuryColors.info,
                            trailing: Text(
                              Money(withdrawn).toString(),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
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
    final white = Colors.white.withValues(alpha: 0.92);
    final muted = Colors.white.withValues(alpha: 0.58);

    return NavyCardSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'MACAVELA',
                style: TextStyle(
                  color: LuxuryColors.goldSoft,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.6,
                  fontSize: 13,
                ),
              ),
              const Spacer(),
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.07),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                ),
                child: Icon(
                  Icons.contactless_outlined,
                  color: white,
                  size: 19,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Text(
            context.tr('balance.available'),
            style: TextStyle(color: muted, fontSize: 12, letterSpacing: 0.3),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              balance.toString(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 34,
                letterSpacing: -0.6,
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Row(
            children: [
              CardChip(),
              SizedBox(width: 10),
              Icon(Icons.waves, color: Colors.white54, size: 22),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            context.tr('balance.cardNumber'),
            style: TextStyle(
              color: muted,
              fontSize: 9.5,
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
                fontSize: 19,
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
                        color: muted,
                        fontSize: 9,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      profile.fullName.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: white,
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
                      color: muted,
                      fontSize: 9,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    cardExpiry(expiry),
                    style: TextStyle(
                      color: white,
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
    this.color = LuxuryColors.gold,
    this.divider = true,
  });

  final IconData icon;
  final String label;
  final Money amount;
  final String title;
  final TransactionFilter filter;
  final Color color;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        LuxuryRow(
          icon: icon,
          iconColor: color,
          title: label,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                amount.toString(),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right,
                  color: LuxuryColors.muted, size: 22),
            ],
          ),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => TransactionsScreen(title: title, filter: filter),
              ),
            );
          },
        ),
        if (divider) const Divider(height: 1, indent: 68),
      ],
    );
  }
}
