import '../core/money.dart';
import '../models/business.dart';
import '../models/guide_balance.dart';
import '../models/guide_transaction.dart';
import '../models/product.dart';
import '../models/sb_models.dart' as sb;
import 'admin_store_store.dart';
import 'supabase_api.dart';

/// Bütün rollar üçün eyni server məlumatı (Supabase).
class Repository {
  static Future<List<Business>> businesses() async {
    final list = await Api.businesses();
    final server = list.map(_business).toList();

    // Yerli mağazalar yalnız serverdə olmayanda göstərilir.
    final local = AdminStores.added.value.where((store) {
      return !server.any((item) =>
          item.name.trim().toLowerCase() ==
              store.name.trim().toLowerCase() &&
          (item.latitude - store.latitude).abs() < 0.0001 &&
          (item.longitude - store.longitude).abs() < 0.0001);
    });

    return <Business>[...server, ...local];
  }

  static Future<GuideBalance> balance() async {
    final b = await Api.balance();
    return GuideBalance(
      totalEarned: _money(b.totalEarned),
      available: _money(b.available),
      pending: _money(b.pendingGross),
      paid: _money(b.paid),
      cancelled: _money(b.cancelled),
    );
  }

  static Future<List<GuideTransaction>> transactions() async {
    final list = await Api.guideTransactions();
    return list.map(_txn).toList();
  }

  static Money _money(double value) => Money((value * 100).round());

  /// Pub və kafe üçün ad; digərləri serverdəki etiketdən gəlir.
  static String _categoryLabel(sb.Biz b) {
    switch (b.category) {
      case 'pub':
        return 'Pub';
      case 'cafe':
        return 'Kafe';
      default:
        return b.categoryLabel;
    }
  }

  static Business _business(sb.Biz b) {
    final rule = b.rule;
    final isPercent = rule != null && rule.type != 'fixed';
    return Business(
      id: b.id,
      name: b.name,
      category: _categoryLabel(b),
      address: b.address,
      latitude: b.latitude,
      longitude: b.longitude,
      commissionLabel: rule?.label ?? '',
      commissionPercent: isPercent ? rule.value : null,
      description: b.description,
      imageUrl: b.photoUrl,
      products: <Product>[
        for (var i = 0; i < b.products.length; i++)
          Product(
            id: '${b.id}-$i',
            name: b.products[i].name,
            price: Money(
              b.products[i].priceQepik ??
                  (b.products[i].price * 100).round(),
            ),
            imageUrl: b.products[i].imageUrl,
            salesCount: b.products[i].salesCount,
            description: b.products[i].description,
          ),
      ],
    );
  }

  static GuideTransaction _txn(sb.Txn t) => GuideTransaction(
        id: t.id,
        businessName: t.businessName,
        status: t.status,
        grossAmount: _money(t.gross),
        commission: t.commission == null ? null : _money(t.commission!),
        createdAt: t.createdAt ?? DateTime.now(),
        touristName: t.touristName,
        cardLast8: t.cardLast8,
        items: t.items
            .map((item) => ReceiptItem(
                  name: item.name,
                  quantity: item.quantity,
                  unitPrice: Money(
                    item.unitPriceQepik ?? (item.unitPrice * 100).round(),
                  ),
                ))
            .toList(),
      );
}
