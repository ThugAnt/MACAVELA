import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_settings.dart';
import '../models/sb_models.dart';
import 'admin_api.dart';

String _t(String key, [Map<String, String>? values]) =>
    AppStrings.lookup(AppSettings.instance.language.value, key, values);

/// Admin paneli üçün real Supabase məlumatları.
/// Bütün göstəricilər canlı cədvəllərdən hesablanır; demo rəqəm yoxdur.
class AdminOpsApi {
  AdminOpsApi._();

  static SupabaseClient get _db => Supabase.instance.client;

  static Future<bool> isSuperAdmin() async {
    try {
      final rows = await _db
          .from('profiles')
          .select('role')
          .eq('id', _db.auth.currentUser?.id ?? '')
          .maybeSingle();
      return (rows?['role'] ?? '') == 'super_admin';
    } catch (_) {
      return false;
    }
  }

  // ---------------- Dashboard ----------------

  static const int _pageSize = 1000;

  /// 1000 sətir limitini aşmamaq üçün bütün səhifələri oxuyur.
  /// Xəta baş verərsə istisna yuxarı ötürülür (boş siyahı qaytarılmır).
  static Future<List<Map<String, dynamic>>> _fetchAll(
    String table,
    String columns,
  ) async {
    final all = <Map<String, dynamic>>[];
    var from = 0;
    while (true) {
      final rows = await _db
          .from(table)
          .select(columns)
          .range(from, from + _pageSize - 1);
      all.addAll(rows);
      if (rows.length < _pageSize) break;
      from += _pageSize;
    }
    return all;
  }

  /// Dashboard məlumatları. Heç bir sorğu xətası gizlədilmir:
  /// sorğu uğursuz olsa, Future xəta ilə bitir və ekran sıfır əvəzinə
  /// «yüklənmədi» vəziyyətini göstərir.
  static Future<AdminDashboard> dashboard() async {
    final profiles = await _fetchAll('profiles', 'id, role, status');
    final businesses = await _fetchAll('businesses', 'id, status');
    final txns =
        await _fetchAll('transactions', 'id, status, gross_amount');
    final entries =
        await _fetchAll('commission_entries', 'amount, status');
    final payouts =
        await _fetchAll('payouts', 'id, status, amount, guide_id');
    final recentRows = await _db
        .from('transactions')
        .select('id, status, gross_amount, eligible_amount, created_at, '
            'businesses(name)')
        .order('created_at', ascending: false)
        .limit(10);
    final audit = await _db
        .from('security_audit_log')
        .select('id, occurred_at, actor_role, action, table_name, row_id')
        .order('occurred_at', ascending: false)
        .limit(8);

    int countPending(List<dynamic> rows) => rows.where((r) {
          final s = (r['status'] ?? '').toString();
          return s == 'pending' || s == 'requested';
        }).length;

    final appeals = await _db
        .from('admin_appeals')
        .select('id')
        .eq('status', 'pending');
    final receipts = await _db
        .from('receipt_requests')
        .select('id')
        .eq('status', 'pending');
    final ext = await _db
        .from('guide_extension_requests')
        .select('id')
        .eq('status', 'pending');
    final storeReq = await _db
        .from('business_store_requests')
        .select('id')
        .eq('status', 'pending');

    double sum(List<dynamic> rows, String key) => rows.fold<double>(
        0, (s, r) => s + asDouble(r[key]));

    final approvedEntries = entries
        .where((e) => (e['status'] ?? 'approved').toString() == 'approved')
        .toList();
    final paidPayouts = payouts
        .where((p) => (p['status'] ?? '').toString() == 'paid')
        .toList();
    final pendingPayouts = payouts
        .where((p) {
          final s = (p['status'] ?? '').toString();
          return s == 'requested' || s == 'processing';
        })
        .toList();

    final recent =
        recentRows.map<AdminTxn>(AdminTxn.fromJson).toList();

    return AdminDashboard(
      totalUsers: profiles.length,
      activeGuides: profiles
          .where((p) =>
              p['role'] == 'guide' && (p['status'] ?? 'active') == 'active')
          .length,
      businessAccounts: profiles
          .where((p) =>
              p['role'] == 'business' && (p['status'] ?? 'active') == 'active')
          .length,
      activeBusinesses: businesses
          .where((b) => (b['status'] ?? 'active') == 'active')
          .length,
      totalBusinesses: businesses.length,
      totalTransactions: txns.length,
      pendingTransactions: txns
          .where((t) {
            final s = (t['status'] ?? '').toString();
            return s == 'pending' || s == 'disputed' || s == 'draft';
          })
          .length,
      approvedTransactions: txns
          .where((t) => (t['status'] ?? '').toString() == 'approved')
          .length,
      grossTurnover: txns
          .where((t) => (t['status'] ?? '') == 'approved')
          .fold<double>(0, (s, t) => s + asDouble(t['gross_amount'])),
      commissionTotal: sum(approvedEntries, 'amount'),
      paidOut: sum(paidPayouts, 'amount'),
      pendingPayoutCount: pendingPayouts.length,
      pendingPayoutAmount: sum(pendingPayouts, 'amount'),
      pendingRequests: appeals.length +
          receipts.length +
          ext.length +
          storeReq.length +
          countPending(payouts),
      recentTransactions: recent,
      recentAudit: audit.map((r) => AdminAuditEntry.fromJson(r)).toList(),
    );
  }

  // ---------------- İstifadəçi detalları ----------------

  static Future<AdminUserDetail> userDetail(String userId) async {
    final txns = await _safe(() => _db
        .from('transactions')
        .select('id, status, gross_amount, eligible_amount, created_at, '
            'businesses(name)')
        .eq('guide_id', userId)
        .order('created_at', ascending: false)
        .limit(100));
    final entries = await _safe(() => _db
        .from('commission_entries')
        .select('id, amount, status, created_at, transaction_id')
        .eq('guide_id', userId)
        .order('created_at', ascending: false)
        .limit(100));
    final payouts = await _safe(() => _db
        .from('payouts')
        .select('id, amount, status, created_at, processed_at, provider_ref')
        .eq('guide_id', userId)
        .order('created_at', ascending: false)
        .limit(100));
    final businessLinks = await _safe(
        () => _db.from('business_users').select('business_id').eq('user_id', userId));

    final businesses = <AdminBusiness>[];
    if (businessLinks.isNotEmpty) {
      final ids = businessLinks
          .map((e) => (e['business_id'] ?? '').toString())
          .where((e) => e.isNotEmpty)
          .toList();
      final rows =
          await _safe(() => _db.from('businesses').select().inFilter('id', ids));
      businesses.addAll(rows.map<AdminBusiness>((r) => AdminBusiness(
            id: (r['id'] ?? '').toString(),
            name: (r['name'] ?? '').toString(),
            category: (r['category'] ?? '').toString(),
            address: (r['address'] ?? '').toString(),
            description: (r['description'] ?? '').toString(),
            photoUrl: (r['photo_url'] ?? r['image_url'] ?? '').toString(),
            status: (r['status'] ?? 'active').toString(),
          )));
    }

    final txList = txns.map<AdminTxn>(AdminTxn.fromJson).toList();
    final earned = entries
        .where((e) => (e['status'] ?? 'approved') == 'approved')
        .fold<double>(0, (s, e) => s + asDouble(e['amount']));
    final paid = payouts
        .where((p) => p['status'] == 'paid')
        .fold<double>(0, (s, p) => s + asDouble(p['amount']));

    return AdminUserDetail(
      transactions: txList,
      commissions: entries.map(AdminCommissionEntry.fromJson).toList(),
      payouts: payouts.map(AdminPayout.fromJson).toList(),
      businesses: businesses,
      totalEarned: earned,
      totalPaidOut: paid,
      approvedCount: txList.where((t) => t.status == 'approved').length,
      pendingCount: txList.where((t) => t.status == 'pending').length,
    );
  }

  // ---------------- Obyekt redaktəsi ----------------

  static Future<void> updateBusiness({
    required String businessId,
    required String name,
    required String category,
    required String address,
    required String description,
    required String workingHours,
    required String phone,
    String? photoUrl,
    String status = 'active',
  }) async {
    final data = <String, dynamic>{
      'name': name.trim(),
      'category': category,
      'address': address.trim(),
      'description': description.trim(),
      'working_hours': workingHours.trim(),
      'phone': phone.trim(),
      'status': status,
    };
    if (photoUrl != null) {
      data['photo_url'] = photoUrl.trim();
      data['image_url'] = photoUrl.trim();
    }
    final rows = await _db
        .from('businesses')
        .update(data)
        .eq('id', businessId)
        .select('id');
    if (rows.isEmpty) {
      throw Exception(_t('admin.notAccepted'));
    }
  }

  static Future<void> updateBusinessLocation({
    required String businessId,
    required double latitude,
    required double longitude,
  }) async {
    final rows = await _db.from('businesses').update({
      'latitude': latitude,
      'longitude': longitude,
    }).eq('id', businessId).select('id');
    if (rows.isEmpty) throw Exception(_t('admin.notAccepted'));
  }

  static Future<void> linkBusinessOwner(
      String businessId, String userId) async {
    await _db.from('business_users').upsert(
      {'business_id': businessId, 'user_id': userId},
      onConflict: 'business_id,user_id',
    );
  }

  // ---------------- Komissiya qaydaları ----------------

  static Future<List<AdminCommissionRule>> commissionRules() async {
    final rows = await _safe(() => _db
        .from('commission_rules')
        .select('id, business_id, type, value, valid_from, valid_to, version, '
            'is_active, label, created_at, created_by, businesses(name)')
        .order('business_id', ascending: true));
    final list = rows.map(AdminCommissionRule.fromJson).toList();
    list.sort((a, b) {
      final byBiz = a.businessName.toLowerCase().compareTo(b.businessName.toLowerCase());
      if (byBiz != 0) return byBiz;
      return b.version.compareTo(a.version);
    });
    return list;
  }

  static Future<void> addCommissionRule({
    required String businessId,
    required String type,
    required double value,
    DateTime? validFrom,
    DateTime? validTo,
    String label = '',
  }) async {
    await _db.rpc('admin_set_commission_rule', params: {
      'p_business_id': businessId,
      'p_type': type,
      'p_value': value,
      'p_valid_from': _date(validFrom),
      'p_valid_to': _date(validTo),
      'p_label': label.trim(),
    });
  }

  static Future<void> toggleCommissionRule(String ruleId, bool active) async {
    await _db.rpc('admin_set_commission_rule_active', params: {
      'p_rule_id': ruleId,
      'p_active': active,
    });
  }

  static String? _date(DateTime? d) {
    if (d == null) return null;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }

  // ---------------- Əməliyyatlar ----------------

  static Future<List<AdminTxn>> transactions({
    String status = '',
    String search = '',
  }) async {
    var query = _db
        .from('transactions')
        .select('id, guide_id, business_id, gross_amount, eligible_amount, '
            'status, receipt_ref, reject_reason, created_at, tourist_name, '
            'card_last8, businesses(name)');
    if (status.isNotEmpty) query = query.eq('status', status);
    final rows = await _safe(
        () => query.order('created_at', ascending: false).limit(300));

    final guideIds = rows
        .map((r) => (r['guide_id'] ?? '').toString())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
    final Map<String, String> names = {};
    final Map<String, String> codes = {};
    if (guideIds.isNotEmpty) {
      final profiles = await _safe(() =>
          _db.from('profiles').select('id, full_name').inFilter('id', guideIds));
      for (final p in profiles) {
        names[(p['id'] ?? '').toString()] = (p['full_name'] ?? '').toString();
      }
      final guides = await _safe(() => _db
          .from('guides')
          .select('user_id, guide_code')
          .inFilter('user_id', guideIds));
      for (final g in guides) {
        codes[(g['user_id'] ?? '').toString()] = (g['guide_code'] ?? '').toString();
      }
    }

    final commission = <String, double>{};
    if (rows.isNotEmpty) {
      final ids = rows.map((r) => (r['id'] ?? '').toString()).toList();
      final entries = await _safe(() => _db
          .from('commission_entries')
          .select('transaction_id, amount')
          .inFilter('transaction_id', ids));
      for (final e in entries) {
        final id = (e['transaction_id'] ?? '').toString();
        commission[id] = (commission[id] ?? 0) + asDouble(e['amount']);
      }
    }

    final list = rows.map<AdminTxn>((r) {
      final t = AdminTxn.fromJson(r);
      final gid = (r['guide_id'] ?? '').toString();
      return t.copyWith(
        guideName: names[gid] ?? '',
        guideCode: codes[gid] ?? '',
        commission: commission[t.id],
      );
    }).toList();

    final q = search.trim().toLowerCase();
    if (q.isEmpty) return list;
    return list.where((t) {
      return t.guideName.toLowerCase().contains(q) ||
          t.guideCode.toLowerCase().contains(q) ||
          t.businessName.toLowerCase().contains(q) ||
          t.receiptRef.toLowerCase().contains(q) ||
          t.id.toLowerCase().contains(q);
    }).toList();
  }

  static Future<void> approveTransaction(String id, double eligible) =>
      _db.rpc('approve_transaction', params: {
        'p_tx': id,
        'p_eligible': eligible,
      });

  static Future<void> rejectTransaction(String id, String reason) =>
      _db.rpc('reject_transaction', params: {
        'p_tx': id,
        'p_reason': reason,
      });

  // ---------------- Maliyyə / çıxarışlar ----------------

  static Future<List<AdminPayout>> payouts() async {
    final rows = await _safe(() => _db
        .from('payouts')
        .select('id, guide_id, amount, currency, provider_ref, status, '
            'created_at, processed_at')
        .order('created_at', ascending: false)
        .limit(300));
    final guideIds = rows
        .map((r) => (r['guide_id'] ?? '').toString())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
    final Map<String, String> names = {};
    if (guideIds.isNotEmpty) {
      final profiles = await _safe(() =>
          _db.from('profiles').select('id, full_name, email').inFilter('id', guideIds));
      for (final p in profiles) {
        final name = (p['full_name'] ?? '').toString().trim();
        names[(p['id'] ?? '').toString()] =
            name.isEmpty ? (p['email'] ?? '').toString() : name;
      }
    }
    return rows.map<AdminPayout>((r) {
      return AdminPayout.fromJson(r)
          .copyWith(guideName: names[(r['guide_id'] ?? '').toString()] ?? '');
    }).toList();
  }

  static Future<List<GuideBalanceRow>> guideBalances() async {
    final guides = await _safe(() => _db
        .from('profiles')
        .select('id, full_name, email')
        .eq('role', 'guide'));
    final entries = await _safe(() =>
        _db.from('commission_entries').select('guide_id, amount, status'));
    final payouts = await _safe(() =>
        _db.from('payouts').select('guide_id, amount, status'));

    final earned = <String, double>{};
    final reserved = <String, double>{};
    for (final e in entries) {
      if ((e['status'] ?? 'approved').toString() != 'approved') continue;
      final id = (e['guide_id'] ?? '').toString();
      earned[id] = (earned[id] ?? 0) + asDouble(e['amount']);
    }
    for (final p in payouts) {
      final s = (p['status'] ?? '').toString();
      if (s != 'requested' && s != 'processing' && s != 'paid') continue;
      final id = (p['guide_id'] ?? '').toString();
      reserved[id] = (reserved[id] ?? 0) + asDouble(p['amount']);
    }
    final list = guides.map<GuideBalanceRow>((g) {
      final id = (g['id'] ?? '').toString();
      final name = (g['full_name'] ?? '').toString().trim();
      final total = earned[id] ?? 0;
      final used = reserved[id] ?? 0;
      return GuideBalanceRow(
        userId: id,
        name: name.isEmpty ? (g['email'] ?? '').toString() : name,
        earned: total,
        reserved: used,
        available: total - used,
      );
    }).toList()
      ..sort((a, b) => b.available.compareTo(a.available));
    return list;
  }

  static Future<String> decidePayout(
    String payoutId,
    String status, {
    String? providerRef,
  }) async {
    final result = await _db.rpc('admin_set_payout_status', params: {
      'p_payout_id': payoutId,
      'p_status': status,
      'p_provider_ref': providerRef,
    });
    return (result ?? '').toString();
  }

  // ---------------- Bildirişlər ----------------

  static Future<int> sendNotification({
    required String title,
    required String body,
    required String audience,
    String? userId,
  }) async {
    final result = await _db.rpc('admin_send_notification', params: {
      'p_title': title.trim(),
      'p_body': body.trim(),
      'p_audience': audience,
      'p_user_id': userId,
    });
    if (result is num) return result.toInt();
    return int.tryParse('$result') ?? 0;
  }

  static Future<List<AdminNotificationRow>> notificationHistory() async {
    final rows = await _safe(() => _db
        .from('notifications')
        .select('id, user_id, title, body, kind, read_at, pushed_at, created_at')
        .order('created_at', ascending: false)
        .limit(200));
    return rows.map(AdminNotificationRow.fromJson).toList();
  }

  // ---------------- Audit ----------------

  static Future<List<AdminAuditEntry>> auditLog() async {
    final rows = await _safe(() => _db
        .from('security_audit_log')
        .select('id, occurred_at, actor_id, actor_role, action, table_name, '
            'row_id, details')
        .order('occurred_at', ascending: false)
        .limit(200));
    return rows.map(AdminAuditEntry.fromJson).toList();
  }

  // ---------------- RBAC (Super Admin) ----------------

  static Future<void> setRole(String userId, String role) =>
      _db.rpc('admin_set_role', params: {'p_user_id': userId, 'p_role': role});

  static Future<void> setUserStatus(String userId, String status) =>
      _db.rpc('admin_set_user_status', params: {
        'p_user_id': userId,
        'p_status': status,
      });

  static Future<List<Map<String, dynamic>>> _safe(
      Future<List<Map<String, dynamic>>> Function() action) async {
    try {
      return await action();
    } catch (_) {
      return const <Map<String, dynamic>>[];
    }
  }
}

class AdminDashboard {
  const AdminDashboard({
    this.totalUsers = 0,
    this.activeGuides = 0,
    this.businessAccounts = 0,
    this.activeBusinesses = 0,
    this.totalBusinesses = 0,
    this.totalTransactions = 0,
    this.pendingTransactions = 0,
    this.approvedTransactions = 0,
    this.grossTurnover = 0,
    this.commissionTotal = 0,
    this.paidOut = 0,
    this.pendingPayoutCount = 0,
    this.pendingPayoutAmount = 0,
    this.pendingRequests = 0,
    this.recentTransactions = const <AdminTxn>[],
    this.recentAudit = const <AdminAuditEntry>[],
  });

  final int totalUsers;
  final int activeGuides;
  final int businessAccounts;
  final int activeBusinesses;
  final int totalBusinesses;
  final int totalTransactions;
  final int pendingTransactions;
  final int approvedTransactions;
  final double grossTurnover;
  final double commissionTotal;
  final double paidOut;
  final int pendingPayoutCount;
  final double pendingPayoutAmount;
  final int pendingRequests;
  final List<AdminTxn> recentTransactions;
  final List<AdminAuditEntry> recentAudit;
}

class AdminUserDetail {
  const AdminUserDetail({
    this.transactions = const <AdminTxn>[],
    this.commissions = const <AdminCommissionEntry>[],
    this.payouts = const <AdminPayout>[],
    this.businesses = const <AdminBusiness>[],
    this.totalEarned = 0,
    this.totalPaidOut = 0,
    this.approvedCount = 0,
    this.pendingCount = 0,
  });

  final List<AdminTxn> transactions;
  final List<AdminCommissionEntry> commissions;
  final List<AdminPayout> payouts;
  final List<AdminBusiness> businesses;
  final double totalEarned;
  final double totalPaidOut;
  final int approvedCount;
  final int pendingCount;
}

class AdminTxn {
  const AdminTxn({
    required this.id,
    this.guideName = '',
    this.guideCode = '',
    this.businessId = '',
    this.businessName = '',
    this.gross = 0,
    this.eligible,
    this.status = 'pending',
    this.receiptRef = '',
    this.rejectReason = '',
    this.touristName = '',
    this.cardLast8 = '',
    this.createdAt,
    this.commission,
  });

  final String id;
  final String guideName;
  final String guideCode;
  final String businessId;
  final String businessName;
  final double gross;
  final double? eligible;
  final String status;
  final String receiptRef;
  final String rejectReason;
  final String touristName;
  final String cardLast8;
  final DateTime? createdAt;
  final double? commission;

  bool get pending =>
      status == 'pending' || status == 'draft' || status == 'disputed';

  String get statusLabel {
    const keys = <String>{
      'pending',
      'approved',
      'rejected',
      'reversed',
      'paid',
      'disputed',
      'draft',
    };
    if (!keys.contains(status)) return status;
    return _t('status.$status');
  }

  factory AdminTxn.fromJson(Map<String, dynamic> j) {
    final biz = j['businesses'];
    return AdminTxn(
      id: (j['id'] ?? '').toString(),
      businessId: (j['business_id'] ?? '').toString(),
      businessName: biz is Map && biz['name'] != null
          ? biz['name'].toString()
          : _t('biz.object'),
      gross: asDouble(j['gross_amount']),
      eligible:
          j['eligible_amount'] == null ? null : asDouble(j['eligible_amount']),
      status: (j['status'] ?? 'pending').toString(),
      receiptRef: (j['receipt_ref'] ?? '').toString(),
      rejectReason: (j['reject_reason'] ?? '').toString(),
      touristName: (j['tourist_name'] ?? '').toString(),
      cardLast8: (j['card_last8'] ?? '').toString(),
      createdAt: DateTime.tryParse('${j['created_at'] ?? ''}'),
    );
  }

  AdminTxn copyWith({
    String? guideName,
    String? guideCode,
    double? commission,
  }) =>
      AdminTxn(
        id: id,
        guideName: guideName ?? this.guideName,
        guideCode: guideCode ?? this.guideCode,
        businessId: businessId,
        businessName: businessName,
        gross: gross,
        eligible: eligible,
        status: status,
        receiptRef: receiptRef,
        rejectReason: rejectReason,
        touristName: touristName,
        cardLast8: cardLast8,
        createdAt: createdAt,
        commission: commission ?? this.commission,
      );
}

class AdminCommissionRule {
  const AdminCommissionRule({
    required this.id,
    required this.businessId,
    this.businessName = '',
    this.type = 'percent',
    this.value = 0,
    this.version = 1,
    this.isActive = false,
    this.validFrom,
    this.validTo,
    this.label = '',
  });

  final String id;
  final String businessId;
  final String businessName;
  final String type;
  final double value;
  final int version;
  final bool isActive;
  final DateTime? validFrom;
  final DateTime? validTo;
  final String label;

  String get valueLabel => type == 'fixed'
      ? '${value.toStringAsFixed(2)} AZN'
      : '${value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(1)}%';

  factory AdminCommissionRule.fromJson(Map<String, dynamic> j) {
    final biz = j['businesses'];
    return AdminCommissionRule(
      id: (j['id'] ?? '').toString(),
      businessId: (j['business_id'] ?? '').toString(),
      businessName: biz is Map && biz['name'] != null
          ? biz['name'].toString()
          : 'Obyekt',
      type: (j['type'] ?? 'percent').toString(),
      value: asDouble(j['value']),
      version: (j['version'] as num?)?.toInt() ?? 1,
      isActive: j['is_active'] == true,
      validFrom: DateTime.tryParse('${j['valid_from'] ?? ''}'),
      validTo: DateTime.tryParse('${j['valid_to'] ?? ''}'),
      label: (j['label'] ?? '').toString(),
    );
  }
}

class AdminCommissionEntry {
  const AdminCommissionEntry({
    required this.id,
    this.amount = 0,
    this.status = 'approved',
    this.createdAt,
    this.transactionId = '',
  });

  final String id;
  final double amount;
  final String status;
  final DateTime? createdAt;
  final String transactionId;

  factory AdminCommissionEntry.fromJson(Map<String, dynamic> j) =>
      AdminCommissionEntry(
        id: (j['id'] ?? '').toString(),
        amount: asDouble(j['amount']),
        status: (j['status'] ?? 'approved').toString(),
        createdAt: DateTime.tryParse('${j['created_at'] ?? ''}'),
        transactionId: (j['transaction_id'] ?? '').toString(),
      );
}

class AdminPayout {
  const AdminPayout({
    required this.id,
    this.guideId = '',
    this.guideName = '',
    this.amount = 0,
    this.currency = 'AZN',
    this.providerRef = '',
    this.status = 'requested',
    this.createdAt,
    this.processedAt,
  });

  final String id;
  final String guideId;
  final String guideName;
  final double amount;
  final String currency;
  final String providerRef;
  final String status;
  final DateTime? createdAt;
  final DateTime? processedAt;

  bool get finalStatus => status == 'paid' || status == 'rejected';
  bool get requested => status == 'requested';
  bool get processing => status == 'processing';

  String get statusLabel {
    switch (status) {
      case 'processing':
        return 'Emal olunur';
      case 'paid':
        return 'Ödənilib';
      case 'rejected':
        return 'Rədd edilib';
      default:
        return 'Gözləyir';
    }
  }

  factory AdminPayout.fromJson(Map<String, dynamic> j) => AdminPayout(
        id: (j['id'] ?? '').toString(),
        guideId: (j['guide_id'] ?? '').toString(),
        amount: asDouble(j['amount']),
        currency: (j['currency'] ?? 'AZN').toString(),
        providerRef: (j['provider_ref'] ?? '').toString(),
        status: (j['status'] ?? 'requested').toString(),
        createdAt: DateTime.tryParse('${j['created_at'] ?? ''}'),
        processedAt: DateTime.tryParse('${j['processed_at'] ?? ''}'),
      );

  AdminPayout copyWith({String? guideName}) => AdminPayout(
        id: id,
        guideId: guideId,
        guideName: guideName ?? this.guideName,
        amount: amount,
        currency: currency,
        providerRef: providerRef,
        status: status,
        createdAt: createdAt,
        processedAt: processedAt,
      );
}

class GuideBalanceRow {
  const GuideBalanceRow({
    required this.userId,
    this.name = '',
    this.earned = 0,
    this.reserved = 0,
    this.available = 0,
  });

  final String userId;
  final String name;
  final double earned;
  final double reserved;
  final double available;
}

class AdminNotificationRow {
  const AdminNotificationRow({
    required this.id,
    this.userId = '',
    this.title = '',
    this.body = '',
    this.kind = '',
    this.createdAt,
    this.readAt,
    this.pushedAt,
  });

  final String id;
  final String userId;
  final String title;
  final String body;
  final String kind;
  final DateTime? createdAt;
  final DateTime? readAt;
  final DateTime? pushedAt;

  bool get read => readAt != null;

  factory AdminNotificationRow.fromJson(Map<String, dynamic> j) =>
      AdminNotificationRow(
        id: (j['id'] ?? '').toString(),
        userId: (j['user_id'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
        body: (j['body'] ?? '').toString(),
        kind: (j['kind'] ?? '').toString(),
        createdAt: DateTime.tryParse('${j['created_at'] ?? ''}'),
        readAt: DateTime.tryParse('${j['read_at'] ?? ''}'),
        pushedAt: DateTime.tryParse('${j['pushed_at'] ?? ''}'),
      );
}

class AdminAuditEntry {
  const AdminAuditEntry({
    required this.id,
    this.occurredAt,
    this.actorId,
    this.actorRole = '',
    this.action = '',
    this.tableName = '',
    this.rowId = '',
    this.details = '',
  });

  final String id;
  final DateTime? occurredAt;
  final String? actorId;
  final String actorRole;
  final String action;
  final String tableName;
  final String rowId;
  final String details;

  factory AdminAuditEntry.fromJson(Map<String, dynamic> j) => AdminAuditEntry(
        id: (j['id'] ?? '').toString(),
        occurredAt: DateTime.tryParse('${j['occurred_at'] ?? ''}'),
        actorId: j['actor_id']?.toString(),
        actorRole: (j['actor_role'] ?? '').toString(),
        action: (j['action'] ?? '').toString(),
        tableName: (j['table_name'] ?? '').toString(),
        rowId: (j['row_id'] ?? '').toString(),
        details: (j['details'] ?? '').toString(),
      );
}
