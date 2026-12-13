import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/product.dart';
import '../models/sb_models.dart';

/// Supabase ilə bütün əlaqə burada saxlanılır.
class Api {
  Api._();

  static SupabaseClient get _db => Supabase.instance.client;

  static User? get user => _db.auth.currentUser;
  static String? get userId => _db.auth.currentUser?.id;
  static Session? get session => _db.auth.currentSession;

  // ---------------- Giriş / qeydiyyat ----------------

  static Future<void> signIn(String email, String password) async {
    await _db.auth.signInWithPassword(email: email.trim(), password: password);
  }

  static Future<void> signUp({
    required String email,
    required String password,
    required String fullName,
    String phone = '',
    String role = 'guide',
  }) async {
    final cleanRole = role == 'business' ? 'business' : 'guide';
    final result = await _db.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'full_name': fullName.trim(),
        'phone': phone.trim(),
        'role': cleanRole,
      },
    );
    // Profil sətri avtomatik yaradılmayıbsa, rolu burada yazırıq.
    final uid = result.user?.id;
    if (uid != null && result.session != null) {
      try {
        await _db.from('profiles').update({'role': cleanRole}).eq('id', uid);
      } catch (_) {
        // Profil hələ yoxdur — admin təsdiqi rolu yenə təyin edəcək.
      }
    }
  }

  static Future<void> signOut() => _db.auth.signOut();

  /// Cari istifadəçinin profili + bələdçi məlumatı.
  static Future<GuideInfo> me() async {
    final uid = userId;
    if (uid == null) return const GuideInfo();

    Map<String, dynamic>? profile;
    try {
      final row = await _db
          .from('profiles')
          .select(
            'id, full_name, phone, email, role, status, avatar_url',
          )
          .eq('id', uid)
          .maybeSingle();
      profile = row;
    } catch (_) {
      try {
        final row = await _db
            .from('profiles')
            .select('id, full_name, phone, email, role, status')
            .eq('id', uid)
            .maybeSingle();
        profile = row;
      } catch (_) {
        profile = null;
      }
    }

    Map<String, dynamic>? guide;
    try {
      final row =
          await _db.from('guides').select().eq('user_id', uid).maybeSingle();
      guide = row;
    } catch (_) {
      guide = null;
    }

    final meta = _db.auth.currentUser?.userMetadata ?? const {};
    var role = (profile?['role'] ?? meta['role'] ?? 'guide').toString();
    // Qeydiyyatda seçilən növ profildə yazılmayıbsa, onu burada yazırıq.
    final wantedRole = (meta['role'] ?? '').toString();
    if (wantedRole == 'business' && role == 'guide') {
      try {
        await _db.from('profiles').update({'role': 'business'}).eq('id', uid);
        role = 'business';
      } catch (_) {
        // Profil yenilənmədi — rol sonra admin tərəfindən təyin olunur.
      }
    }
    return GuideInfo(
      fullName: (profile?['full_name'] ?? meta['full_name'] ?? '').toString(),
      phone: (profile?['phone'] ?? meta['phone'] ?? '').toString(),
      email:
          (profile?['email'] ?? _db.auth.currentUser?.email ?? '').toString(),
      role: role,
      guideCode: (guide?['guide_code'] ?? '').toString(),
      verification: (guide?['verification'] ?? 'pending').toString(),
      status: (profile?['status'] ?? 'active').toString(),
      validUntil: DateTime.tryParse('${guide?['valid_until'] ?? ''}'),
      avatarUrl: (profile?['avatar_url'] ?? '').toString(),
    );
  }

  // ---------------- Şəkillər ----------------

  /// Şəkli `business-images` bucket-inə yükləyir və public ünvanı qaytarır.
  /// Server sessiyası yoxdursa `null` qaytarır.
  static Future<String?> uploadImage(
    Uint8List bytes, {
    String extension = 'jpg',
  }) async {
    final uid = userId;
    if (uid == null) return null;
    final safeExt =
        extension.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final path =
        'businesses/$uid-${DateTime.now().millisecondsSinceEpoch}.${safeExt.isEmpty ? 'jpg' : safeExt}';
    await _db.storage.from('business-images').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: safeExt == 'png'
                ? 'image/png'
                : safeExt == 'webp'
                    ? 'image/webp'
                    : 'image/jpeg',
            upsert: true,
          ),
        );
    return _db.storage.from('business-images').getPublicUrl(path);
  }

  // ---------------- Bələdçilik müddətinin uzadılması ----------------

  /// +1 il uzatma sorğusunu adminə göndərir.
  /// Müddət yalnız admin təsdiqindən sonra uzadılır.
  static Future<void> requestValidityExtension({
    required String fullName,
  }) async {
    final uid = userId;
    if (uid == null) throw Exception('Sessiya bitib');
    await _db.from('guide_extension_requests').insert({
      'user_id': uid,
      'full_name': fullName.trim(),
      'status': 'pending',
    });
  }

  // ---------------- Obyektlər və komissiya ----------------

  static Future<List<Biz>> businesses() async {
    final rows = await _db.from('businesses').select().eq('status', 'active');

    final Map<String, List<BizProduct>> products = {};
    try {
      final productRows = await _db.from('business_products').select();
      for (final p in productRows) {
        final bid = (p['business_id'] ?? '').toString();
        if (bid.isEmpty) continue;
        products
            .putIfAbsent(bid, () => <BizProduct>[])
            .add(BizProduct.fromJson(p));
      }
    } catch (_) {
      // Məhsul cədvəli yoxdur — obyektlər məhsulsuz göstərilir.
    }

    final rules = <String, CommissionRule>{};
    try {
      final ruleRows =
          await _db.from('commission_rules').select().eq('is_active', true);
      final picked = <String, CommissionRule>{};
      for (final r in ruleRows) {
        final rule = CommissionRule.fromJson(r);
        if (!rule.isActiveNow) continue;
        final bizId = (r['business_id'] ?? '').toString();
        final current = picked[bizId];
        if (current == null || rule.version >= current.version) {
          picked[bizId] = rule;
        }
      }
      rules.addAll(picked);
    } catch (_) {
      // Komissiya qaydası oxunmadı — obyektlər yenə göstərilir.
    }

    final list = rows.map<Biz>((r) {
      final id = (r['id'] ?? '').toString();
      return Biz.fromJson(
        r,
        rule: rules[id],
        products: products[id] ?? const <BizProduct>[],
      );
    }).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  // ---------------- Bələdçi: balans, əməliyyatlar ----------------

  static Future<Balance> balance() async {
    final rows = await _db.from('guide_balance').select();
    if (rows.isEmpty) return const Balance();
    return Balance.fromJson(rows.first);
  }

  static Future<List<Txn>> guideTransactions() async {
    final uid = userId;
    if (uid == null) return const [];
    final rows = await _db
        .from('transactions')
        .select('*, businesses(name)')
        .eq('guide_id', uid)
        .order('created_at', ascending: false);

    final list = rows.map<Txn>(Txn.fromJson).toList();
    return _withItems(await _withCommission(list));
  }

  /// Çek məhsullarını `transaction_items` cədvəlindən əlavə edir.
  static Future<List<Txn>> _withItems(List<Txn> list) async {
    if (list.isEmpty) return list;
    final Map<String, List<TxnItem>> items = {};
    try {
      final rows = await _db
          .from('transaction_items')
          .select()
          .inFilter('transaction_id', list.map((t) => t.id).toList());
      for (final r in rows) {
        final txId = (r['transaction_id'] ?? '').toString();
        if (txId.isEmpty) continue;
        items.putIfAbsent(txId, () => <TxnItem>[]).add(TxnItem.fromJson(r));
      }
    } catch (_) {
      return list;
    }
    return list
        .map(
            (t) => items.containsKey(t.id) ? t.copyWith(items: items[t.id]) : t)
        .toList();
  }

  /// Bir çeki id ilə oxuyur (QR ilə çek axtarışı üçün).
  static Future<Txn?> transactionById(String id) async {
    try {
      final row = await _db
          .from('transactions')
          .select('*, businesses(name)')
          .eq('id', id)
          .maybeSingle();
      if (row == null) return null;
      final list = await _withItems(await _withCommission([Txn.fromJson(row)]));
      return list.isEmpty ? null : list.first;
    } catch (_) {
      return null;
    }
  }

  /// Komissiya məbləğlərini `commission_entries` cədvəlindən əlavə edir.
  static Future<List<Txn>> _withCommission(List<Txn> list) async {
    if (list.isEmpty) return list;
    final ids = list.map((t) => t.id).toList();
    final Map<String, double> sums = {};
    try {
      final entries = await _db
          .from('commission_entries')
          .select()
          .inFilter('transaction_id', ids);
      for (final e in entries) {
        final txId = (e['transaction_id'] ?? '').toString();
        sums[txId] = (sums[txId] ?? 0) + asDouble(e['amount']);
      }
    } catch (_) {
      return list;
    }
    return list.map((t) {
      final sum = sums[t.id];
      return sum == null ? t : t.copyWith(commission: sum);
    }).toList();
  }

  static Future<void> createTransaction({
    required Biz business,
    required double amount,
    required String receiptRef,
    String touristName = '',
    String cardLast8 = '',
  }) async {
    final uid = userId;
    if (uid == null) throw Exception('Sessiya bitib');
    await _db.from('transactions').insert({
      'guide_id': uid,
      'business_id': business.id,
      'gross_amount': amount,
      'receipt_ref': receiptRef.trim(),
      'tourist_name': touristName.trim(),
      'card_last8': cardLast8.trim(),
      'status': 'pending',
    });
  }

  /// Profil məlumatlarını (ad, telefon) yeniləyir.
  static Future<void> updateProfile({
    required String fullName,
    required String phone,
  }) async {
    final uid = userId;
    if (uid == null) throw Exception('Sessiya bitib');
    final data = {
      'full_name': fullName.trim(),
      'phone': phone.trim(),
    };
    final updated =
        await _db.from('profiles').update(data).eq('id', uid).select();
    if (updated.isEmpty) {
      await _db.from('profiles').insert({'id': uid, ...data});
    }
  }

  static Future<void> requestPayout(double amount) async {
    final uid = userId;
    if (uid == null) throw Exception('Sessiya bitib');
    await _db.from('payouts').insert({
      'guide_id': uid,
      'amount': amount,
      'status': 'requested',
    });
  }

  /// Çıxarış sorğularının tarixçəsi (varsa).
  static Future<List<Map<String, dynamic>>> payouts() async {
    final uid = userId;
    if (uid == null) return const [];
    try {
      return await _db
          .from('payouts')
          .select()
          .eq('guide_id', uid)
          .order('created_at', ascending: false);
    } catch (_) {
      return const [];
    }
  }

  // ---------------- Admin: mağaza əlavə etmə ----------------

  /// Bazadakı `businesses_category_check` qaydası `pub` və `cafe`
  /// kateqoriyalarını qəbul etmir. Belə mağazalar `other` kimi yazılır,
  /// əsl növ isə açıqlamanın əvvəlinə `[[pin:pub]]` şəklində əlavə olunur.
  static const Set<String> _pinOnlyCategories = <String>{'pub', 'cafe'};

  /// Açıqlamanın əvvəlindəki növ işarəsi (bax: `Biz.fromJson`).
  static const String pinMarker = '[[pin:';

  /// Yeni mağaza əlavə edir (serverə). Uğurlu olarsa mağazanın id-sini
  /// qaytarır. `linkToOwner` açıqdırsa mağaza cari istifadəçiyə bağlanır və
  /// istifadə olunmuş mağaza icazəsi bağlanır.
  static Future<String?> insertBusiness({
    required String name,
    required String category,
    required String address,
    required double latitude,
    required double longitude,
    required String description,
    required String photoUrl,
    double? commissionPercent,
    required List<Product> products,
    bool linkToOwner = false,
  }) async {
    final uid = userId;
    if (uid == null) return null;
    // Baza `pub` və `cafe` növlərini qəbul etmir; növ açıqlamada saxlanılır.
    final pinOnly = _pinOnlyCategories.contains(category);
    final inserted = await _db
        .from('businesses')
        .insert({
          'name': name,
          'category': pinOnly ? 'other' : category,
          'address': address,
          'latitude': latitude,
          'longitude': longitude,
          'description':
              pinOnly ? '$pinMarker$category]]$description' : description,
          'photo_url': photoUrl,
          'status': 'active',
        })
        .select()
        .single();
    final id = (inserted['id'] ?? '').toString();
    if (id.isEmpty) return null;

    if (linkToOwner) {
      final link = await _db
          .from('business_users')
          .insert({'business_id': id, 'user_id': uid}).select('business_id');
      if (link.isEmpty) {
        throw Exception('Mağaza istifadəçiyə bağlanmadı.');
      }
      // İkinci mağaza icazəsi bir dəfəlikdir: istifadə olunanda bağlanır.
      try {
        await _db.rpc('consume_business_store_request');
      } catch (_) {
        // Köhnə baza: icazə sayı yoxdur.
      }
    }

    if (commissionPercent != null) {
      try {
        await _db.from('commission_rules').insert({
          'business_id': id,
          'type': 'percent',
          'value': commissionPercent,
          'is_active': true,
          'version': 1,
        });
      } catch (_) {
        // Komissiya qaydası yazılmadı — mağaza yenə görünür.
      }
    }

    for (final p in products) {
      try {
        await _db.from('business_products').insert({
          'business_id': id,
          'name': p.name,
          'description': p.description,
          'price_qepik': p.price.qepik,
          'image_url': p.imageUrl,
          'sales_count': p.salesCount,
        });
      } catch (_) {
        // Məhsul yazılmadı — davam edir.
      }
    }
    return id;
  }

  // ---------------- Obyekt nümayəndəsi ----------------

  static Future<List<Biz>> myBusinesses() async {
    final uid = userId;
    if (uid == null) return const [];
    final links = await _db
        .from('business_users')
        .select('business_id')
        .eq('user_id', uid);
    final ids = links
        .map((e) => (e['business_id'] ?? '').toString())
        .where((e) => e.isNotEmpty)
        .toList();
    if (ids.isEmpty) return const [];
    final rows = await _db.from('businesses').select().inFilter('id', ids);
    return rows.map<Biz>(Biz.fromJson).toList();
  }

  /// Mağaza sahibinin mağazaları — redaktə üçün: məhsullar və komissiya ilə.
  static Future<List<Biz>> myBusinessesDetailed() async {
    final uid = userId;
    if (uid == null) return const [];
    final links = await _db
        .from('business_users')
        .select('business_id')
        .eq('user_id', uid);
    final ids = links
        .map((e) => (e['business_id'] ?? '').toString())
        .where((e) => e.isNotEmpty)
        .toList();
    if (ids.isEmpty) return const [];
    final rows = await _db.from('businesses').select().inFilter('id', ids);

    final Map<String, List<BizProduct>> products = {};
    try {
      final productRows = await _db
          .from('business_products')
          .select()
          .inFilter('business_id', ids);
      for (final p in productRows) {
        final bid = (p['business_id'] ?? '').toString();
        if (bid.isEmpty) continue;
        products
            .putIfAbsent(bid, () => <BizProduct>[])
            .add(BizProduct.fromJson(p));
      }
    } catch (_) {
      // Məhsullar gəlmədi — mağaza yenə redaktə olunur.
    }

    final Map<String, CommissionRule> rules = {};
    try {
      final ruleRows = await _db
          .from('commission_rules')
          .select()
          .inFilter('business_id', ids)
          .eq('is_active', true);
      for (final r in ruleRows) {
        final rule = CommissionRule.fromJson(r);
        final bid = (r['business_id'] ?? '').toString();
        final current = rules[bid];
        if (current == null || rule.version >= current.version) {
          rules[bid] = rule;
        }
      }
    } catch (_) {
      // Komissiya qaydası gəlmədi.
    }

    return rows
        .map<Biz>((r) {
          final id = (r['id'] ?? '').toString();
          return Biz.fromJson(
            r,
            rule: rules[id],
            products: products[id] ?? const <BizProduct>[],
          );
        })
        .toList();
  }

  /// Mağaza sahibi öz mağazasının bütün məlumatını yeniləyir.
  /// Məhsullar: boş id — yeni sətir, dolu id — yenilənmə.
  /// Siyahıda olmayan köhnə məhsullar silinir.
  static Future<void> updateOwnBusiness({
    required String businessId,
    required String name,
    required String category,
    required String address,
    required double latitude,
    required double longitude,
    required String description,
    required String photoUrl,
    double? commissionPercent,
    required List<BizProduct> products,
  }) async {
    // Baza `pub` və `cafe` növlərini qəbul etmir; növ açıqlamada saxlanılır.
    final pinOnly = _pinOnlyCategories.contains(category);
    final rows = await _db
        .from('businesses')
        .update({
          'name': name.trim(),
          'category': pinOnly ? 'other' : category,
          'address': address.trim(),
          'latitude': latitude,
          'longitude': longitude,
          'description':
              pinOnly ? '$pinMarker$category]]$description' : description,
          'photo_url': photoUrl.trim(),
        })
        .eq('id', businessId)
        .select('id');
    if (rows.isEmpty) {
      throw Exception('Mağaza yenilənmədi. İcazələri yoxlayın.');
    }

    if (commissionPercent != null) {
      var version = 1;
      try {
        final old = await _db
            .from('commission_rules')
            .select('version')
            .eq('business_id', businessId)
            .order('version', ascending: false)
            .limit(1);
        if (old.isNotEmpty) {
          version = ((old.first['version'] as num?)?.toInt() ?? 0) + 1;
        }
        await _db
            .from('commission_rules')
            .update({'is_active': false})
            .eq('business_id', businessId)
            .eq('is_active', true);
      } catch (_) {
        // Köhnə qaydalar bağlanmadı — yeni qayda yenə yazılır.
      }
      await _db.from('commission_rules').insert({
        'business_id': businessId,
        'type': 'percent',
        'value': commissionPercent,
        'is_active': true,
        'version': version,
      });
    }

    // Məhsullar: silinənlər, yenilər və dəyişənlər.
    final keep = products
        .map((p) => p.id)
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    final existing = await _db
        .from('business_products')
        .select('id')
        .eq('business_id', businessId);
    final remove = existing
        .map((e) => (e['id'] ?? '').toString())
        .where((id) => id.isNotEmpty && !keep.contains(id))
        .toList();
    if (remove.isNotEmpty) {
      await _db.from('business_products').delete().inFilter('id', remove);
    }

    for (final p in products) {
      final row = {
        'business_id': businessId,
        'name': p.name.trim(),
        'description': p.description.trim(),
        'price_qepik': p.priceQepik ?? (p.price * 100).round(),
        'image_url': p.imageUrl.trim(),
      };
      if (p.id.isEmpty) {
        await _db.from('business_products').insert(row);
      } else {
        await _db
            .from('business_products')
            .update(row)
            .eq('id', p.id);
      }
    }
  }

  /// Mağaza sahibi öz mağazasını silir (serverdə).
  static Future<void> deleteOwnBusiness(String businessId) async {
    await _db.from('businesses').delete().eq('id', businessId);
  }

  /// Cari istifadəçinin ikinci mağaza üçün etdiyi sorğular.
  static Future<List<Map<String, dynamic>>> myStoreRequests() async {
    final uid = userId;
    if (uid == null) return const [];
    try {
      return await _db
          .from('business_store_requests')
          .select('id, status, used, note, created_at')
          .eq('user_id', uid)
          .order('created_at', ascending: false);
    } catch (_) {
      return const [];
    }
  }

  /// İkinci mağaza üçün adminə sorğu göndərir.
  static Future<void> requestSecondStore({
    required String fullName,
    String note = '',
  }) async {
    final uid = userId;
    if (uid == null) throw Exception('Sessiya bitib');
    await _db.from('business_store_requests').insert({
      'user_id': uid,
      'full_name': fullName.trim(),
      'note': note.trim(),
      'status': 'pending',
      'used': false,
    });
  }

  /// Mağaza sahibinin istifadə edə biləcəyi mağaza sayı.
  /// Birinci mağaza pulsuzdur; hər təsdiqlənmiş sorğu bir yer açır.
  static Future<int> storeSlots() async {
    final requests = await myStoreRequests();
    final approved = requests.where((r) {
      final used = r['used'] == true || r['used'] == 'true';
      return r['status'] == 'approved' && !used;
    }).length;
    return 1 + approved;
  }

  /// Gözləyən mağaza sorğusu var? (Təkrar sorğunun qarşısını alır.)
  static Future<bool> hasPendingStoreRequest() async {
    final requests = await myStoreRequests();
    return requests.any((r) => r['status'] == 'pending');
  }

  static Future<List<Txn>> businessTransactions(
      List<String> businessIds) async {
    if (businessIds.isEmpty) return const [];
    final rows = await _db
        .from('transactions')
        .select('*, businesses(name)')
        .inFilter('business_id', businessIds)
        .order('created_at', ascending: false);

    final list = rows
        .map<Txn>(Txn.fromJson)
        .map((t) => t.copyWith(businessName: t.businessName))
        .toList();
    if (list.isEmpty) return list;

    // Bələdçi adı və kodu
    final guideIds = rows
        .map((e) => (e['guide_id'] ?? '').toString())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();

    final Map<String, String> names = {};
    final Map<String, String> codes = {};
    try {
      final guides = await _db
          .from('guides')
          .select('user_id, guide_code')
          .inFilter('user_id', guideIds);
      for (final g in guides) {
        codes[(g['user_id'] ?? '').toString()] =
            (g['guide_code'] ?? '').toString();
      }
      final profiles = await _db
          .from('profiles')
          .select('id, full_name')
          .inFilter('id', guideIds);
      for (final p in profiles) {
        names[(p['id'] ?? '').toString()] = (p['full_name'] ?? '').toString();
      }
    } catch (_) {
      // Ad/kol gəlmədi — əməliyyatlar yenə göstərilir.
    }

    final detailed = rows.map((r) {
      final t = Txn.fromJson(r);
      final gid = (r['guide_id'] ?? '').toString();
      return t.copyWith(
          guideName: names[gid] ?? '', guideCode: codes[gid] ?? '');
    }).toList();
    // Mağaza sahibi də çekin məhsullarını görsün.
    return _withItems(detailed);
  }

  /// Serverdə komissiya hesablayır. Mobil tətbiq hesablamır.
  static Future<void> approve(String txId, double eligibleAmount) async {
    await _db.rpc('approve_transaction', params: {
      'p_tx': txId,
      'p_eligible': eligibleAmount,
    });
  }

  static Future<void> reject(String txId, String reason) async {
    await _db.rpc('reject_transaction', params: {
      'p_tx': txId,
      'p_reason': reason,
    });
  }

  /// Server xətalarını istifadəçiyə oxunaqlı göstərir.
  static String errorText(Object e) {
    if (e is PostgrestException) {
      final msg = e.message;
      final code = e.code;
      if (code == '23505' || msg.toLowerCase().contains('duplicate')) {
        return 'Bu qəbz artıq daxil edilib.';
      }
      if (msg.toLowerCase().contains('commission')) {
        return 'Bu obyekt üçün aktiv komissiya qaydası yoxdur.';
      }
      if (msg.toLowerCase().contains('jwt') ||
          code == '401' ||
          code == 'PGRST301') {
        return 'Sessiya bitib. Yenidən daxil olun.';
      }
      return msg.isEmpty ? 'Server xətası.' : msg;
    }
    if (e is AuthException) {
      final m = e.message.toLowerCase();
      if (m.contains('invalid login')) return 'E-poçt və ya parol yanlışdır.';
      if (m.contains('already registered')) {
        return 'Bu e-poçt artıq qeydiyyatdan keçib.';
      }
      if (m.contains('password')) return 'Parol ən azı 6 simvol olmalıdır.';
      return e.message;
    }
    final s = e.toString();
    if (s.contains('SocketException') || s.contains('Failed host lookup')) {
      return 'Şəbəkə xətası. İnternet bağlantısını yoxlayın.';
    }
    return s.replaceFirst('Exception: ', '');
  }
}
