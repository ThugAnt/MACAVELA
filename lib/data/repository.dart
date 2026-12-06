import '../core/api_client.dart';
import '../models/business.dart';
import '../models/guide_balance.dart';
import '../models/guide_transaction.dart';

class Repository {
  static Future<List<Business>> businesses() async {
    final data = await ApiClient.instance.get('/businesses') as List<dynamic>;
    return data
        .map((e) => Business.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<GuideBalance> balance() async {
    final data =
        await ApiClient.instance.get('/guide/balance') as Map<String, dynamic>;
    return GuideBalance.fromJson(data);
  }

  static Future<List<GuideTransaction>> transactions() async {
    final data =
        await ApiClient.instance.get('/guide/transactions') as List<dynamic>;
    return data
        .map((e) => GuideTransaction.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
