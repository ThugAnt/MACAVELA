import '../core/api_client.dart';
import '../models/business.dart';
import '../models/guide_balance.dart';
import '../models/guide_transaction.dart';
import 'admin_demo_data.dart';
import 'admin_store_store.dart';

class Repository {
  /// Admin girişi ilə işləyərkən server yox, nümunə məlumat gəlir ki,
  /// bütün ekranlar testsiz backend ilə də yoxlanıla bilsin.
  static bool get _useAdminData => ApiClient.instance.isAdmin;

  static Future<List<Business>> businesses() async {
    if (_useAdminData) {
      // Admin sessiyasında əlavə edilən mağazalar da xəritəyə düşür.
      return <Business>[
        ...AdminDemoData.businesses,
        ...AdminStores.added.value,
      ];
    }
    final data = await ApiClient.instance.get('/businesses') as List<dynamic>;
    return data
        .map((e) => Business.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<GuideBalance> balance() async {
    if (_useAdminData) return AdminDemoData.balance;
    final data =
        await ApiClient.instance.get('/guide/balance') as Map<String, dynamic>;
    return GuideBalance.fromJson(data);
  }

  static Future<List<GuideTransaction>> transactions() async {
    if (_useAdminData) return AdminDemoData.transactions;
    final data =
        await ApiClient.instance.get('/guide/transactions') as List<dynamic>;
    return data
        .map((e) => GuideTransaction.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
