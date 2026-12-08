import 'package:supabase_flutter/supabase_flutter.dart';

/// Admin üçün hesab açma sorğusu (`profiles` + `guides`).
class AccountRequest {
  const AccountRequest({
    required this.userId,
    this.fullName = '',
    this.email = '',
    this.phone = '',
    this.guideCode = '',
    this.verification = 'pending',
  });

  final String userId;
  final String fullName;
  final String email;
  final String phone;
  final String guideCode;
  final String verification;

  bool get rejected => verification == 'rejected';

  String get statusLabel => rejected ? 'Rədd edilib' : 'Təsdiq gözləyir';

  String get displayName => fullName.isEmpty ? email : fullName;
}

/// Yeni mağaza əlavə edilərkən göndərilən məhsul.
class BusinessProductInput {
  const BusinessProductInput({
    required this.name,
    this.description = '',
    this.priceQepik = 0,
    this.imageUrl = '',
  });

  final String name;
  final String description;
  final int priceQepik;
  final String imageUrl;
}

/// Yalnız admin hüququ olan əməliyyatlar.
class AdminApi {
  AdminApi._();

  static SupabaseClient get _db => Supabase.instance.client;

  /// Təsdiq gözləyən və rədd edilmiş istifadəçi hesabları.
  static Future<List<AccountRequest>> accountRequests() async {
    final Map<String, Map<String, dynamic>> profiles = {};
    final profileRows = await _db
        .from('profiles')
        .select('id, full_name, email, phone, role');
    for (final row in profileRows) {
      profiles[(row['id'] ?? '').toString()] = row;
    }

    final Map<String, Map<String, dynamic>> guides = {};
    try {
      final guideRows = await _db
          .from('guides')
          .select('user_id, guide_code, verification');
      for (final row in guideRows) {
        guides[(row['user_id'] ?? '').toString()] = row;
      }
    } catch (_) {
      // `guides` cədvəli oxunmadı — hesablar yenə göstərilir.
    }

    final self = _db.auth.currentUser?.id;
    final list = <AccountRequest>[];
    final seen = <String>{};

    void add(String id) {
      if (id.isEmpty || id == self || seen.contains(id)) return;
      final profile = profiles[id];
      final role = (profile?['role'] ?? 'guide').toString();
      if (role != 'guide') return;
      final guide = guides[id];
      final verification = (guide?['verification'] ?? 'pending').toString();
      if (verification == 'verified') return;
      seen.add(id);
      list.add(AccountRequest(
        userId: id,
        fullName: (profile?['full_name'] ?? '').toString(),
        email: (profile?['email'] ?? '').toString(),
        phone: (profile?['phone'] ?? '').toString(),
        guideCode: (guide?['guide_code'] ?? '').toString(),
        verification: verification,
      ));
    }

    for (final entry in guides.entries) {
      add(entry.key);
    }
    for (final entry in profiles.entries) {
      add(entry.key);
    }

    list.sort((a, b) =>
        a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()));
    return list;
  }

  /// Hesabı qəbul edir və ya rədd edir (`guides.verification`).
  static Future<void> setVerification(
    String userId, {
    required bool approved,
  }) async {
    final value = approved ? 'verified' : 'rejected';
    final updated = await _db
        .from('guides')
        .update({'verification': value})
        .eq('user_id', userId)
        .select();
    if (updated.isNotEmpty) return;
    final digits = userId.replaceAll('-', '');
    await _db.from('guides').insert({
      'user_id': userId,
      'verification': value,
      'guide_code': 'MAC-${digits.substring(0, 6).toUpperCase()}',
    });
  }

  /// Yeni mağazanı (və məhsullarını) serverə yazır.
  static Future<void> createBusiness({
    required String name,
    required String category,
    required String address,
    required double latitude,
    required double longitude,
    String description = '',
    String photoUrl = '',
    double? commissionPercent,
    List<BusinessProductInput> products = const <BusinessProductInput>[],
  }) async {
    final row = await _db
        .from('businesses')
        .insert({
          'name': name.trim(),
          'category': category,
          'address': address.trim(),
          'latitude': latitude,
          'longitude': longitude,
          'description': description.trim(),
          'photo_url': photoUrl.trim(),
          'status': 'active',
        })
        .select()
        .single();
    final businessId = (row['id'] ?? '').toString();
    if (businessId.isEmpty) return;

    if (products.isNotEmpty) {
      await _db.from('business_products').insert([
        for (final p in products)
          {
            'business_id': businessId,
            'name': p.name.trim(),
            'description': p.description.trim(),
            'price_qepik': p.priceQepik,
            'image_url': p.imageUrl.trim(),
            'sales_count': 0,
          },
      ]);
    }

    if (commissionPercent != null) {
      try {
        await _db.from('commission_rules').insert({
          'business_id': businessId,
          'type': 'percent',
          'value': commissionPercent,
          'is_active': true,
          'version': 1,
        });
      } catch (_) {
        // Komissiya qaydası yazılmadı — mağaza yenə əlavə olunub.
      }
    }
  }
}
