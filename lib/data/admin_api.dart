import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_settings.dart';

String _t(String key, [Map<String, String>? values]) =>
    AppStrings.lookup(AppSettings.instance.language.value, key, values);

/// Admin üçün hesab açma sorğusu (`profiles` + `guides`).
class AccountRequest {
  const AccountRequest({
    required this.userId,
    this.fullName = '',
    this.email = '',
    this.phone = '',
    this.role = 'guide',
    this.guideCode = '',
    this.verification = 'pending',
  });

  final String userId;
  final String fullName;
  final String email;
  final String phone;

  /// İstifadəçinin qeydiyyatda seçdiyi növ: guide | business.
  final String role;
  final String guideCode;
  final String verification;

  bool get rejected => verification == 'rejected';

  String get roleLabel =>
      _t(role == 'business' ? 'role.business' : 'profile.guide');

  String get statusLabel =>
      _t(rejected ? 'status.rejected' : 'verify.pending');

  String get displayName => fullName.isEmpty ? email : fullName;
}

/// Admin siyahısındakı istifadəçi.
class ManagedUser {
  const ManagedUser({
    required this.userId,
    this.fullName = '',
    this.email = '',
    this.phone = '',
    this.role = 'guide',
    this.guideCode = '',
    this.verification = 'pending',
    this.status = 'active',
    this.validUntil,
    this.avatarUrl = '',
    this.createdAt,
  });

  final String userId;
  final String fullName;
  final String email;
  final String phone;
  final String role;
  final String guideCode;
  final String verification;
  final String status;
  final DateTime? validUntil;

  /// Profil kartındakı şəkil (admin redaktə edir).
  final String avatarUrl;

  /// Qeydiyyat tarixi (`profiles.created_at`).
  final DateTime? createdAt;

  /// Serverdə dondurulmuş hesab `disabled` statusu ilə saxlanılır.
  bool get frozen => status == 'frozen' || status == 'disabled';
  bool get deleted => status == 'deleted';

  String get displayName => fullName.trim().isEmpty
      ? (email.trim().isEmpty ? _t('users.noName') : email)
      : fullName.trim();

  String get statusLabel {
    switch (status) {
      case 'frozen':
      case 'disabled':
        return _t('users.statusFrozen');
      case 'deleted':
        return _t('users.statusDeleted');
      default:
        return _t('users.statusActive');
    }
  }

  String get verificationLabel {
    switch (verification) {
      case 'verified':
        return _t('status.approved');
      case 'rejected':
        return _t('status.rejected');
      default:
        return _t('verify.pending');
    }
  }
}

/// Bələdçilik müddətinin +1 il uzadılması sorğusu.
class ExtensionRequest {
  const ExtensionRequest({
    required this.id,
    required this.userId,
    this.fullName = '',
    this.status = 'pending',
  });

  final String id;
  final String userId;
  final String fullName;
  final String status;

  String get displayName =>
      fullName.trim().isEmpty ? _t('common.user') : fullName.trim();

  String get message => _t('admin.extMessage', {'name': displayName});
}

/// Mağaza sahibinin ikinci mağaza üçün etdiyi sorğu.
class StoreRequest {
  const StoreRequest({
    required this.id,
    required this.userId,
    this.fullName = '',
    this.note = '',
    this.status = 'pending',
  });

  final String id;
  final String userId;
  final String fullName;
  final String note;
  final String status;

  String get displayName =>
      fullName.trim().isEmpty ? _t('role.business') : fullName.trim();

  String get message => _t('admin.storeMessage', {'name': displayName});
}

/// Admin siyahısındakı mağazanın məhsulu.
class AdminProduct {
  const AdminProduct({
    required this.id,
    this.name = '',
    this.description = '',
    this.priceQepik = 0,
    this.imageUrl = '',
  });

  final String id;
  final String name;
  final String description;
  final int priceQepik;
  final String imageUrl;

  String get priceText => '${(priceQepik / 100).toStringAsFixed(2)} AZN';
}

/// Admin siyahısındakı mağaza (`businesses` sətri).
class AdminBusiness {
  const AdminBusiness({
    required this.id,
    this.name = '',
    this.category = '',
    this.address = '',
    this.description = '',
    this.photoUrl = '',
    this.status = 'active',
    this.products = const <AdminProduct>[],
    this.latitude = 0,
    this.longitude = 0,
    this.workingHours = '',
    this.phone = '',
  });

  final String id;
  final String name;
  final String category;
  final String address;
  final String description;
  final String photoUrl;
  final String status;
  final List<AdminProduct> products;
  final double latitude;
  final double longitude;
  final String workingHours;
  final String phone;

  /// Serverdə dondurulmuş mağaza `disabled` statusu ilə saxlanılır.
  bool get frozen => status == 'frozen' || status == 'disabled';
  bool get deleted => status == 'deleted';

  /// Mağazanın növü (açıqlamadakı `[[pin:...]]` işarəsi də nəzərə alınır).
  String get displayCategory {
    const marker = '[[pin:';
    if (category.isNotEmpty && category != 'other') return category;
    if (description.startsWith(marker)) {
      final end = description.indexOf(']]');
      if (end > marker.length) {
        return description.substring(marker.length, end);
      }
    }
    return category.isEmpty ? 'other' : category;
  }

  String get statusLabel {
    switch (status) {
      case 'frozen':
      case 'disabled':
        return _t('users.statusFrozen');
      case 'deleted':
        return _t('users.statusDeleted');
      default:
        return _t('users.statusActive');
    }
  }

  AdminBusiness copyWith({List<AdminProduct>? products, String? status}) =>
      AdminBusiness(
        id: id,
        name: name,
        category: category,
        address: address,
        description: description,
        photoUrl: photoUrl,
        status: status ?? this.status,
        products: products ?? this.products,
        latitude: latitude,
        longitude: longitude,
        workingHours: workingHours,
        phone: phone,
      );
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

  /// Admin əməliyyatları yalnız cari Supabase admin sessiyası ilə mümkündür.
  static Future<void> _ensureSession() async {
    if (_db.auth.currentSession == null) {
      throw Exception(_t('admin.sessionRequired'));
    }
  }

  /// Server dəyişikliyi qəbul etməyibsə istifadəçiyə aydın xəta göstərilir.
  static void _ensureWritten(List<dynamic> rows) {
    if (rows.isEmpty) {
      throw Exception(_t('admin.notAccepted'));
    }
  }

  /// Təsdiq gözləyən və rədd edilmiş istifadəçi hesabları.
  static Future<List<AccountRequest>> accountRequests() async {
    final Map<String, Map<String, dynamic>> profiles = {};
    List<dynamic> profileRows;
    try {
      profileRows = await _db
          .from('profiles')
          .select('id, full_name, email, phone, role, status');
    } catch (_) {
      profileRows =
          await _db.from('profiles').select('id, full_name, email, phone, role');
    }
    for (final row in profileRows) {
      profiles[(row['id'] ?? '').toString()] = row;
    }

    final Map<String, Map<String, dynamic>> guides = {};
    try {
      final guideRows =
          await _db.from('guides').select('user_id, guide_code, verification');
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
      // Silinmiş və ya dondurulmuş hesab yeni hesab sorğusu sayılmır.
      // İstifadəçi yeni müraciət etsə, yeni sətir yaranır və sorğu görünür.
      final status = (profile?['status'] ?? 'active').toString();
      if (status != 'active') return;
      final role = (profile?['role'] ?? 'guide').toString();
      if (role != 'guide' && role != 'business') return;
      final guide = guides[id];
      final verification = (guide?['verification'] ?? 'pending').toString();
      if (verification == 'verified') return;
      seen.add(id);
      list.add(AccountRequest(
        userId: id,
        fullName: (profile?['full_name'] ?? '').toString(),
        email: (profile?['email'] ?? '').toString(),
        phone: (profile?['phone'] ?? '').toString(),
        role: role,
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

  /// Hesabı təsdiqləyir (rol ilə) və ya rədd edir.
  /// `role`: guide | business | admin.
  static Future<void> setVerification(
    String userId, {
    required bool approved,
    String role = 'guide',
  }) async {
    await _ensureSession();
    final value = approved ? 'verified' : 'rejected';
    final cleanRole = switch (role) {
      'business' => 'business',
      'admin' => 'admin',
      _ => 'guide',
    };
    if (approved) {
      final rows = await _db
          .from('profiles')
          .update({'role': cleanRole})
          .eq('id', userId)
          .select('id');
      if (rows.isEmpty) {
        // Profil sətri hələ yaradılmayıbsa, onu burada yaradırıq.
        try {
          await _db
              .from('profiles')
              .insert({'id': userId, 'role': cleanRole}).select('id');
        } catch (_) {
          // Profil yaradıla bilmədi — istifadəçi yenə təsdiqlənir.
        }
      }
    }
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

  /// Bütün istifadəçilər (admin siyahısı üçün).
  static Future<List<ManagedUser>> users() async {
    List<dynamic> profileRows;
    try {
      profileRows = await _db.from('profiles').select(
          'id, full_name, email, phone, role, status, avatar_url, created_at');
    } catch (_) {
      try {
        profileRows = await _db
            .from('profiles')
            .select('id, full_name, email, phone, role, status, created_at');
      } catch (_) {
        profileRows = await _db
            .from('profiles')
            .select('id, full_name, email, phone, role');
      }
    }

    final Map<String, Map<String, dynamic>> guides = {};
    try {
      final guideRows = await _db
          .from('guides')
          .select('user_id, guide_code, verification, valid_until');
      for (final row in guideRows) {
        guides[(row['user_id'] ?? '').toString()] = row;
      }
    } catch (_) {
      try {
        final guideRows = await _db
            .from('guides')
            .select('user_id, guide_code, verification');
        for (final row in guideRows) {
          guides[(row['user_id'] ?? '').toString()] = row;
        }
      } catch (_) {
        // `guides` oxunmadı — istifadəçilər yenə göstərilir.
      }
    }

    final list = profileRows.map<ManagedUser>((row) {
      final id = (row['id'] ?? '').toString();
      final guide = guides[id];
      return ManagedUser(
        userId: id,
        fullName: (row['full_name'] ?? '').toString(),
        email: (row['email'] ?? '').toString(),
        phone: (row['phone'] ?? '').toString(),
        role: (row['role'] ?? 'guide').toString(),
        guideCode: (guide?['guide_code'] ?? '').toString(),
        verification: (guide?['verification'] ?? 'pending').toString(),
        status: (row['status'] ?? 'active').toString(),
        validUntil: DateTime.tryParse('${guide?['valid_until'] ?? ''}'),
        avatarUrl: (row['avatar_url'] ?? '').toString(),
        createdAt: DateTime.tryParse('${row['created_at'] ?? ''}'),
      );
    }).toList()
      ..sort((a, b) =>
          a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()));
    return list;
  }

  /// İstifadəçinin profil kartı şəklini dəyişir və ya silir (`''`).
  static Future<void> setUserAvatar(String userId, String url) async {
    await _ensureSession();
    final rows = await _db
        .from('profiles')
        .update({'avatar_url': url.trim()})
        .eq('id', userId)
        .select('id');
    _ensureWritten(rows);
  }

  /// Hesabı dondurur və ya yenidən aktiv edir.
  static Future<void> setAccountStatus(
    String userId, {
    required String status,
  }) async {
    await _ensureSession();
    // `profiles.status` enum-dur: aktiv | disabled. Dondurmaq = disabled.
    final value = status == 'active' ? 'active' : 'disabled';
    final rows = await _db
        .from('profiles')
        .update({'status': value})
        .eq('id', userId)
        .select('id');
    _ensureWritten(rows);
  }

  /// Hesabı tam silir: auth istifadəçisi, profili və şəxsi məlumatları yox olur.
  /// Silmə serverdə `admin_delete_account` funksiyası ilə aparılır (admin yoxlaması).
  static Future<void> deleteAccount(String userId) async {
    await _ensureSession();
    await _db.rpc('admin_delete_account', params: {'p_user_id': userId});
  }

  /// Gözləyən +1 il uzatma sorğuları.
  static Future<List<ExtensionRequest>> extensionRequests() async {
    try {
      final rows = await _db
          .from('guide_extension_requests')
          .select('id, user_id, full_name, status')
          .eq('status', 'pending')
          .order('created_at', ascending: true);
      return rows
          .map<ExtensionRequest>((row) => ExtensionRequest(
                id: (row['id'] ?? '').toString(),
                userId: (row['user_id'] ?? '').toString(),
                fullName: (row['full_name'] ?? '').toString(),
                status: (row['status'] ?? 'pending').toString(),
              ))
          .toList();
    } catch (_) {
      return const <ExtensionRequest>[];
    }
  }

  /// Uzatma sorğusunu təsdiqləyir (1 il əlavə edir) və ya rədd edir.
  static Future<void> decideExtension(
    ExtensionRequest request, {
    required bool approved,
  }) async {
    await _ensureSession();
    if (approved) {
      final guide = await _db
          .from('guides')
          .select('valid_until')
          .eq('user_id', request.userId)
          .maybeSingle();
      final current = DateTime.tryParse('${guide?['valid_until'] ?? ''}');
      final now = DateTime.now();
      final base = current != null && current.isAfter(now) ? current : now;
      final next = DateTime(base.year + 1, base.month, base.day);
      final date = next.toIso8601String().substring(0, 10);
      final updated = await _db
          .from('guides')
          .update({'valid_until': date})
          .eq('user_id', request.userId)
          .select();
      if (updated.isEmpty) {
        final digits = request.userId.replaceAll('-', '');
        await _db.from('guides').insert({
          'user_id': request.userId,
          'verification': 'verified',
          'valid_until': date,
          'guide_code': digits.length >= 6
              ? 'MAC-${digits.substring(0, 6).toUpperCase()}'
              : 'MAC-${request.userId}',
        });
      }
    }
    await _db.from('guide_extension_requests').update({
      'status': approved ? 'approved' : 'rejected',
    }).eq('id', request.id);
  }

  /// Gözləyən ikinci mağaza sorğuları.
  static Future<List<StoreRequest>> storeRequests() async {
    try {
      final rows = await _db
          .from('business_store_requests')
          .select('id, user_id, full_name, note, status')
          .eq('status', 'pending')
          .order('created_at', ascending: true);
      return rows
          .map<StoreRequest>((row) => StoreRequest(
                id: (row['id'] ?? '').toString(),
                userId: (row['user_id'] ?? '').toString(),
                fullName: (row['full_name'] ?? '').toString(),
                note: (row['note'] ?? '').toString(),
                status: (row['status'] ?? 'pending').toString(),
              ))
          .toList();
    } catch (_) {
      return const <StoreRequest>[];
    }
  }

  /// İkinci mağaza sorğusunu təsdiqləyir və ya rədd edir.
  static Future<void> decideStoreRequest(
    StoreRequest request, {
    required bool approved,
  }) async {
    await _ensureSession();
    final rows = await _db
        .from('business_store_requests')
        .update({
          'status': approved ? 'approved' : 'rejected',
          'decided_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', request.id)
        .select('id');
    _ensureWritten(rows);
  }

  /// Admin üçün bütün mağazalar.
  static Future<List<AdminBusiness>> businesses() async {
    final rows = await _db.from('businesses').select();

    final Map<String, List<AdminProduct>> products = {};
    try {
      final productRows = await _db
          .from('business_products')
          .select('id, business_id, name, description, price_qepik, image_url');
      for (final p in productRows) {
        final bid = (p['business_id'] ?? '').toString();
        if (bid.isEmpty) continue;
        products.putIfAbsent(bid, () => <AdminProduct>[]).add(
              AdminProduct(
                id: (p['id'] ?? '').toString(),
                name: (p['name'] ?? '').toString(),
                description: (p['description'] ?? '').toString(),
                priceQepik: (p['price_qepik'] as num?)?.toInt() ?? 0,
                imageUrl: (p['image_url'] ?? '').toString(),
              ),
            );
      }
    } catch (_) {
      // Məhsullar oxunmadı — mağazalar yenə göstərilir.
    }

    final list = rows.map<AdminBusiness>((r) {
      final id = (r['id'] ?? '').toString();
      return AdminBusiness(
        id: id,
        name: (r['name'] ?? '').toString(),
        category: (r['category'] ?? '').toString(),
        address: (r['address'] ?? '').toString(),
        description: (r['description'] ?? '').toString(),
        photoUrl: (r['photo_url'] ?? r['image_url'] ?? '').toString(),
        status: (r['status'] ?? 'active').toString(),
        products: products[id] ?? const <AdminProduct>[],
        latitude: (r['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (r['longitude'] as num?)?.toDouble() ?? 0,
        workingHours: (r['working_hours'] ?? '').toString(),
        phone: (r['phone'] ?? '').toString(),
      );
    }).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  /// Mağazanı dondurur (`disabled`), aktiv edir və ya tamamilə silir.
  static Future<void> setBusinessStatus(
    String businessId, {
    required String status,
  }) async {
    await _ensureSession();
    if (status == 'deleted') {
      // Mağaza sətri silinir; məhsulları server tərəfində də silinir.
      final rows = await _db
          .from('businesses')
          .delete()
          .eq('id', businessId)
          .select('id');
      _ensureWritten(rows);
      return;
    }
    // `businesses.status` enum-dur: aktiv | disabled. Dondurmaq = disabled.
    final value = status == 'active' ? 'active' : 'disabled';
    final rows = await _db
        .from('businesses')
        .update({'status': value})
        .eq('id', businessId)
        .select('id');
    _ensureWritten(rows);
  }

  /// Mağazanın əsas şəklini dəyişir.
  static Future<void> setBusinessPhoto(String businessId, String url) async {
    await _ensureSession();
    final rows = await _db
        .from('businesses')
        .update({'photo_url': url.trim()})
        .eq('id', businessId)
        .select('id');
    _ensureWritten(rows);
  }

  /// Mağazaya yeni məhsul əlavə edir.
  static Future<AdminProduct> addProduct({
    required String businessId,
    required String name,
    String description = '',
    int priceQepik = 0,
    String imageUrl = '',
  }) async {
    await _ensureSession();
    final row = await _db
        .from('business_products')
        .insert({
          'business_id': businessId,
          'name': name.trim(),
          'description': description.trim(),
          'price_qepik': priceQepik,
          'image_url': imageUrl.trim(),
          'sales_count': 0,
        })
        .select()
        .single();
    return AdminProduct(
      id: (row['id'] ?? '').toString(),
      name: name.trim(),
      description: description.trim(),
      priceQepik: priceQepik,
      imageUrl: imageUrl.trim(),
    );
  }

  /// Məhsulu redaktə edir.
  static Future<void> updateProduct(
    String productId, {
    required String name,
    String description = '',
    int priceQepik = 0,
    String imageUrl = '',
  }) async {
    await _ensureSession();
    await _db.from('business_products').update({
      'name': name.trim(),
      'description': description.trim(),
      'price_qepik': priceQepik,
      'image_url': imageUrl.trim(),
    }).eq('id', productId);
  }

  /// Məhsulu silir.
  static Future<void> deleteProduct(String productId) async {
    await _ensureSession();
    final rows = await _db
        .from('business_products')
        .delete()
        .eq('id', productId)
        .select('id');
    _ensureWritten(rows);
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
    await _ensureSession();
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
