import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_settings.dart';
import '../core/push_notifications.dart';
import '../models/product.dart';
import '../models/sb_models.dart';

String _t(String key, [Map<String, String>? values]) =>
    AppStrings.lookup(AppSettings.instance.language.value, key, values);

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
    // Rol istifadəçi tərəfindən sonradan dəyişdirilmir; admin təsdiqdə təyin edir.
    await _db.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'full_name': fullName.trim(),
        'phone': phone.trim(),
        'role': cleanRole,
      },
    );
  }

  static Future<void> signOut() async {
    await PushNotifications.unregister();
    await _db.auth.signOut();
  }

  /// Cari istifadəçi öz hesabını birdəfəlik silir və cihazdan çıxır.
  /// Serverdə `delete_my_account` funksiyası çağırılır (20261227000001).
  static Future<void> deleteMyAccount() async {
    await _db.rpc('delete_my_account');
    try {
      await PushNotifications.unregister();
    } catch (_) {
      // Push token silinməd i — hesab artıq yoxdur.
    }
    await _db.auth.signOut(scope: SignOutScope.local);
  }

  /// Cari istifadəçinin profili + bələdçi məlumatı.
  static Future<GuideInfo> me() async {
    final uid = userId;
    if (uid == null) return const GuideInfo();

    Map<String, dynamic>? profile;
    try {
      final row = await _db
          .from('profiles')
          .select(
            'id, full_name, phone, phone_verified, email, role, status, avatar_url',
          )
          .eq('id', uid)
          .maybeSingle();
      profile = row;
    } catch (_) {
      try {
        final row = await _db
            .from('profiles')
            .select(
              'id, full_name, phone, phone_verified, email, role, status',
            )
            .eq('id', uid)
            .maybeSingle();
        profile = row;
      } catch (_) {
        profile = null;
      }
    }

    Map<String, dynamic>? guide;
    try {
      final row = await _db
          .from('guides')
          .select('user_id, guide_code, verification, valid_until')
          .eq('user_id', uid)
          .maybeSingle();
      guide = row;
    } catch (_) {
      guide = null;
    }

    final meta = _db.auth.currentUser?.userMetadata ?? const {};
    final role = (profile?['role'] ?? 'guide').toString();
    return GuideInfo(
      fullName: (profile?['full_name'] ?? meta['full_name'] ?? '').toString(),
      phone: (profile?['phone'] ?? meta['phone'] ?? '').toString(),
      phoneVerified: profile?['phone_verified'] == true ||
          profile?['phone_verified'] == 'true',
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
    if (uid == null) throw Exception(_t('api.sessionEnded'));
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
    if (uid == null) throw Exception(_t('api.sessionEnded'));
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
    if (uid == null) throw Exception(_t('api.sessionEnded'));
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
    if (uid == null) throw Exception(_t('api.sessionEnded'));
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
        throw Exception(_t('biz.linkFailed'));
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

  /// Mağaza sahibi öz mağazasını silir (serverdə).
  static Future<void> deleteOwnBusiness(String businessId) async {
    await _db.from('businesses').delete().eq('id', businessId);
  }

  /// Cari istifadəçinin obyektlərinə aid aktiv komissiya qaydaları.
  static Future<Map<String, CommissionRule>> myCommissionRules() async {
    final uid = userId;
    if (uid == null) return const <String, CommissionRule>{};
    try {
      final links = await _db
          .from('business_users')
          .select('business_id')
          .eq('user_id', uid);
      final ids = links
          .map((e) => (e['business_id'] ?? '').toString())
          .where((e) => e.isNotEmpty)
          .toList();
      if (ids.isEmpty) return const <String, CommissionRule>{};
      final rows = await _db
          .from('commission_rules')
          .select()
          .inFilter('business_id', ids)
          .eq('is_active', true);
      final out = <String, CommissionRule>{};
      for (final r in rows) {
        final rule = CommissionRule.fromJson(r);
        if (!rule.isActiveNow) continue;
        final bizId = (r['business_id'] ?? '').toString();
        final current = out[bizId];
        if (current == null || rule.version >= current.version) {
          out[bizId] = rule;
        }
      }
      return out;
    } catch (_) {
      return const <String, CommissionRule>{};
    }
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
    if (uid == null) throw Exception(_t('api.sessionEnded'));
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

    return rows.map((r) {
      final t = Txn.fromJson(r);
      final gid = (r['guide_id'] ?? '').toString();
      return t.copyWith(
          guideName: names[gid] ?? '', guideCode: codes[gid] ?? '');
    }).toList();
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
  /// Daxili SQL/sxem mətnləri istifadəçiyə ötürülmür.
  static String errorText(Object e) {
    if (e is PostgrestException) {
      final msg = e.message;
      final lower = msg.toLowerCase();
      final code = e.code;
      if (code == '23505' || lower.contains('duplicate')) {
        return _t('api.receiptDuplicate');
      }
      if (lower.contains('commission')) {
        return _t('api.noCommissionRule');
      }
      if (lower.contains('jwt') || code == '401' || code == 'PGRST301') {
        return _t('api.sessionExpired');
      }
      final allowed = <String>[
        'məbləğ', 'icazə', 'çek', 'sorğu', 'profil', 'rol',
        'admin', 'status', 'mağaza', 'fiskal', 'balans',
        'sessiya', 'token', 'yenilə', 'təsdiq', 'rədd',
      ];
      final safe = msg.isNotEmpty &&
          allowed.any(lower.contains) &&
          !lower.contains('violates') &&
          !lower.contains('relation') &&
          !lower.contains('column') &&
          !lower.contains('syntax') &&
          !lower.contains('policy') &&
          !lower.contains('permission denied');
      return safe ? msg : _t('api.serverErrorRetry');
    }
    if (e is AuthException) {
      final m = e.message.toLowerCase();
      if (m.contains('invalid login')) return _t('api.wrongEmailPassword');
      if (m.contains('already registered')) {
        return _t('api.emailTaken');
      }
      if (m.contains('password')) return _t('auth.passwordShort');
      return _t('api.loginFailed');
    }
    final s = e.toString();
    if (s.contains('SocketException') || s.contains('Failed host lookup')) {
      return _t('api.network');
    }
    return s.replaceFirst('Exception: ', '');
  }
}
