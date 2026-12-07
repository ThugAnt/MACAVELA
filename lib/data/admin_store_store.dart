import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/prefs.dart';
import '../models/business.dart';

/// Admin hesabi ile elave edilen magazalar.
///
/// Magazalar telefonun yaddasinda saxlanilir: tetbiq baglanib acilanda
/// silinmir ve xeritede yeniden gorunur.
class AdminStores {
  AdminStores._();

  static const String _key = 'admin_stores_v1';

  static final ValueNotifier<List<Business>> added =
      ValueNotifier<List<Business>>(const <Business>[]);

  static Future<void> load() async {
    final raw = Prefs.getString(_key);
    if (raw == null || raw.isEmpty) return;
    try {
      final data = jsonDecode(raw) as List<dynamic>;
      added.value = List<Business>.unmodifiable(
        data
            .whereType<Map<String, dynamic>>()
            .map((e) => Business.fromJson(e))
            .toList(),
      );
    } catch (_) {
      added.value = const <Business>[];
    }
  }

  static Future<void> add(Business business) async {
    added.value = List<Business>.unmodifiable(<Business>[
      ...added.value,
      business,
    ]);
    await _save();
  }

  static Future<void> clear() async {
    added.value = const <Business>[];
    await Prefs.remove(_key);
  }

  static Map<String, dynamic> _businessJson(Business b) => <String, dynamic>{
        'id': b.id,
        'name': b.name,
        'category': b.category,
        'address': b.address,
        'latitude': b.latitude,
        'longitude': b.longitude,
        'commission_label': b.commissionLabel,
        'commission_percent': b.commissionPercent,
        'description': b.description,
        'image_url': b.imageUrl,
        'products': b.products
            .map((p) => <String, dynamic>{
                  'id': p.id,
                  'name': p.name,
                  'price_qepik': p.price.qepik,
                  'image_url': p.imageUrl,
                  'sales_count': p.salesCount,
                  'description': p.description,
                })
            .toList(),
      };

  static Future<void> _save() async {
    final data = added.value.map(_businessJson).toList();
    await Prefs.setString(_key, jsonEncode(data));
  }
}
