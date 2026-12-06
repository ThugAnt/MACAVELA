import '../core/money.dart';

class GuideBalance {
  const GuideBalance({
    required this.totalEarned,
    required this.available,
    required this.pending,
    required this.paid,
    required this.cancelled,
  });

  final Money totalEarned;
  final Money available;
  final Money pending;
  final Money paid;
  final Money cancelled;

  factory GuideBalance.fromJson(Map<String, dynamic> j) => GuideBalance(
        totalEarned: Money.parse(j['total_earned'].toString()),
        available: Money.parse(j['available'].toString()),
        pending: Money.parse(j['pending'].toString()),
        paid: Money.parse(j['paid'].toString()),
        cancelled: Money.parse(j['cancelled'].toString()),
      );
}
