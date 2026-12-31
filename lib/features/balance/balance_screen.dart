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
import 'payout_screen.dart';
import 'transactions_screen.dart';

class BalanceScreen extends StatelessWidget {
  const BalanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: SafeArea(
        bottom: false,
        child: AsyncView<GuideBalance>(
          load: Repository.balance,
          loading: const AppSkeletonList(count: 4),
          builder: (context, b) {
            return ValueListenableBuilder<List<CashOutRequest>>(
              valueListenable: CashOutStore.requests,
              builder: (context, _, __) {
                final available = CashOutStore.availableFrom(b.available);
                final withdrawn = CashOutStore.withdrawnQepik;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  children: <Widget>[
                    _BankCard(balance: available),
                    const SizedBox(height: 14),
                    _QuickActions(available: available),
                    const SizedBox(height: 22),
                    AppSectionTitle(
                      title: context.tr('balance.available'),
                      subtitle: context.tr('balance.total'),
                    ),
                    const SizedBox(height: 10),
                    MacavelaGlassSurface(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      radius: AppRadius.xl,
                      child: Column(
                        children: <Widget>[
                          _AmountTile(
                            icon: Icons.hourglass_empty_rounded,
                            label: context.tr('balance.pending'),
                            amount: b.pending,
                            title: context.tr('balance.pendingTitle'),
                            filter: TransactionFilter.pending,
                            color: AppPalette.of(context).warning,
                          ),
                          _AmountTile(
                            icon: Icons.check_circle_outline_rounded,
                            label: context.tr('balance.paid'),
                            amount: b.paid,
                            title: context.tr('balance.paidTitle'),
                            filter: TransactionFilter.paid,
                            color: AppPalette.of(context).success,
                          ),
                          _AmountTile(
                            icon: Icons.cancel_outlined,
                            label: context.tr('balance.cancelled'),
                            amount: b.cancelled,
                            title: context.tr('balance.cancelledTitle'),
                            filter: TransactionFilter.cancelled,
                            color: AppPalette.of(context).danger,
                          ),
                          const Divider(height: 1, indent: 16, endIndent: 16),
                          _AmountTile(
                            icon: Icons.summarize_outlined,
                            label: context.tr('balance.total'),
                            amount: b.totalEarned,
                            title: context.tr('balance.totalTitle'),
                            filter: TransactionFilter.total,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          if (withdrawn > 0) ...<Widget>[
                            const Divider(height: 1, indent: 16, endIndent: 16),
                            _AmountTile(
                              icon: Icons.payments_outlined,
                              label: context.tr('cashout.withdrawn'),
                              amount: Money(withdrawn),
                              title: context.tr('cashout.withdrawn'),
                              filter: TransactionFilter.total,
                              color: AppPalette.of(context).gold,
                              onTapOverride: () {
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
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.available});

  final Money available;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: FilledButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CashOutScreen(available: available),
                ),
              );
            },
            icon: const Icon(Icons.payments_outlined, size: 20),
            label: Text(context.tr('cashout.button')),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton.tonalIcon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PayoutScreen(),
                ),
              );
            },
            icon: const Icon(Icons.account_balance_outlined, size: 20),
            label: const Text('Çıxarış sorğusu'),
          ),
        ),
      ],
    );
  }
}

/// Real bank-card proportions (ISO/IEC 7810 ID-1: 85.60 × 53.98 mm).
class _BankCard extends StatelessWidget {
  const _BankCard({required this.balance});

  final Money balance;

  @override
  Widget build(BuildContext context) {
    final profile = GuideProfile.current;
    final expiry = GuideValidity.validUntil.value;
    final white = Colors.white.withValues(alpha: 0.92);
    final muted = Colors.white.withValues(alpha: 0.58);

    return AspectRatio(
      aspectRatio: AppTheme.cardAspectRatio,
      child: MacavelaPremiumCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const MacavelaLogo(height: 26, color: Colors.white),
                const Spacer(),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Text(
                      context.tr('balance.available'),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.65),
                        fontSize: 10,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      balance.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const Spacer(),
            Row(
              children: <Widget>[
                Container(
                  width: 38,
                  height: 28,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(7),
                    gradient: const LinearGradient(
                      colors: <Color>[Color(0xFFF4DA92), Color(0xFFC99A2E)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      Container(
                        width: 38,
                        height: 1,
                        color: Colors.black.withValues(alpha: 0.12),
                      ),
                      Container(
                        width: 1,
                        height: 28,
                        color: Colors.black.withValues(alpha: 0.12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Icon(
                  Icons.contactless_outlined,
                  color: Colors.white.withValues(alpha: 0.78),
                  size: 22,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              context.tr('balance.cardNumber'),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.55),
                fontSize: 9,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                formatCardNumber(profile.cardNumber),
                maxLines: 1,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 2,
                ),
              ),
            ),
            const Spacer(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        context.tr('balance.cardHolder'),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.55),
                          fontSize: 8.5,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        profile.fullName.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      context.tr('balance.validThru'),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.55),
                        fontSize: 8.5,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      cardExpiry(expiry),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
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
    required this.color,
    this.onTapOverride,
  });

  final IconData icon;
  final String label;
  final Money amount;
  final String title;
  final TransactionFilter filter;
  final Color color;
  final VoidCallback? onTapOverride;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      onTap: onTapOverride ??
          () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    TransactionsScreen(title: title, filter: filter),
              ),
            );
          },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Row(
          children: <Widget>[
            AppIconBadge(icon: icon, color: color, size: 42, iconSize: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
            Text(
              amount.toString(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.1,
                  ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 20, color: p.textMuted),
          ],
        ),
      ),
    );
  }
}
