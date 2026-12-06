import '../core/money.dart';
import '../models/business.dart';
import '../models/guide_balance.dart';
import '../models/guide_transaction.dart';

/// Administrator test rejimi üçün nümunə məlumatlar.
///
/// Yalnız admin123 / admin456 ilə daxil olduqda istifadə olunur.
/// Real bələdçi girişi həmişə serverdən oxuyur; bu məlumatlar heç bir
/// serverə göndərilmir və real hesab sayılmır.
class AdminDemoData {
  static const List<Business> businesses = [
    Business(
      id: 'demo-1',
      name: 'Old City Restaurant',
      category: 'Restoran',
      address: 'İçərişəhər, Bakı',
      latitude: 40.3661,
      longitude: 49.8355,
      commissionLabel: '10%',
    ),
    Business(
      id: 'demo-2',
      name: 'Flame Towers Cafe',
      category: 'Kafe',
      address: 'Neftçilər prospekti, Bakı',
      latitude: 40.3593,
      longitude: 49.8327,
      commissionLabel: '8%',
    ),
    Business(
      id: 'demo-3',
      name: 'Nizami Street Boutique',
      category: 'Mağaza',
      address: 'Nizami küçəsi, Bakı',
      latitude: 40.3719,
      longitude: 49.8354,
      commissionLabel: '12%',
    ),
    Business(
      id: 'demo-4',
      name: 'Heydər Əliyev Mərkəzi Kafe',
      category: 'Kafe',
      address: 'Heydər Əliyev prospekti, Bakı',
      latitude: 40.3958,
      longitude: 49.8677,
      commissionLabel: '7%',
    ),
    Business(
      id: 'demo-5',
      name: 'Boulevard Mall',
      category: 'Ticarət mərkəzi',
      address: 'Dəniz kənarı bulvar, Bakı',
      latitude: 40.3736,
      longitude: 49.8457,
      commissionLabel: '9%',
    ),
  ];

  static const GuideBalance balance = GuideBalance(
    totalEarned: Money(482000),
    available: Money(125000),
    pending: Money(43050),
    paid: Money(280000),
    cancelled: Money(33950),
  );

  static List<GuideTransaction> get transactions => [
        GuideTransaction(
          id: 'demo-tx-1',
          businessName: 'Old City Restaurant',
          status: 'approved',
          grossAmount: const Money(12000),
          commission: const Money(1200),
          createdAt: DateTime(2026, 12, 5, 14, 30),
        ),
        GuideTransaction(
          id: 'demo-tx-2',
          businessName: 'Flame Towers Cafe',
          status: 'pending',
          grossAmount: const Money(6450),
          commission: const Money(516),
          createdAt: DateTime(2026, 12, 3, 19, 10),
        ),
        GuideTransaction(
          id: 'demo-tx-3',
          businessName: 'Nizami Street Boutique',
          status: 'paid',
          grossAmount: const Money(24000),
          commission: const Money(2880),
          createdAt: DateTime(2026, 11, 28, 11, 5),
        ),
        GuideTransaction(
          id: 'demo-tx-4',
          businessName: 'Boulevard Mall',
          status: 'approved',
          grossAmount: const Money(8500),
          commission: const Money(765),
          createdAt: DateTime(2026, 11, 24, 18, 40),
        ),
        GuideTransaction(
          id: 'demo-tx-5',
          businessName: 'Heydər Əliyev Mərkəzi Kafe',
          status: 'rejected',
          grossAmount: const Money(4500),
          commission: null,
          createdAt: DateTime(2026, 11, 20, 9, 15),
        ),
        GuideTransaction(
          id: 'demo-tx-6',
          businessName: 'Old City Restaurant',
          status: 'reversed',
          grossAmount: const Money(3000),
          commission: const Money(300),
          createdAt: DateTime(2026, 11, 15, 16, 20),
        ),
      ];
}
