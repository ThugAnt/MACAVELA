// Supabase bazasındakı cədvəllərə uyğun modellər.

import '../core/app_settings.dart';

String _m(String key, [Map<String, String>? values]) =>
    AppStrings.lookup(AppSettings.instance.language.value, key, values);

/// Pul məbləğini "10.00 AZN" kimi göstərir. Hesablama aparılmır.
String moneyText(Object? value) {
  final d = _toDouble(value);
  return '${d.toStringAsFixed(2)} AZN';
}

double _toDouble(Object? v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? 0;
}

double asDouble(Object? v) => _toDouble(v);

/// Komissiya qaydası: `commission_rules` sətri.
class CommissionRule {
  const CommissionRule({
    required this.type,
    required this.value,
    this.version = 0,
    this.validFrom,
    this.validTo,
  });

  final String type; // percent | fixed
  final double value;
  final int version;
  final DateTime? validFrom;
  final DateTime? validTo;

  bool get isActiveNow {
    final now = DateTime.now();
    if (validFrom != null && validFrom!.isAfter(now)) return false;
    if (validTo != null && validTo!.isBefore(now)) return false;
    return true;
  }

  /// "Komissiya: 10%" və ya "Komissiya: 5.00 AZN"
  String get label {
    if (type == 'fixed') {
      return _m('sheet.commissionValue',
          {'value': value.toStringAsFixed(2)});
    }
    final text = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);
    return _m('sheet.commissionPercent', {'value': text});
  }

  factory CommissionRule.fromJson(Map<String, dynamic> j) => CommissionRule(
        type: (j['type'] ?? 'percent').toString(),
        value: asDouble(j['value']),
        version: (j['version'] as num?)?.toInt() ?? 0,
        validFrom: DateTime.tryParse('${j['valid_from'] ?? ''}'),
        validTo: DateTime.tryParse('${j['valid_to'] ?? ''}'),
      );
}

/// Obyektin məhsulu: `business_products` sətri.
class BizProduct {
  const BizProduct({
    required this.name,
    this.description = '',
    this.price = 0,
    this.priceQepik,
    this.imageUrl = '',
    this.salesCount = 0,
  });

  final String name;
  final String description;
  final double price;
  final int? priceQepik;
  final String imageUrl;
  final int salesCount;

  String get priceText {
    final qepik = priceQepik;
    if (qepik != null) {
      return '${(qepik / 100).toStringAsFixed(2)} AZN';
    }
    return '${price.toStringAsFixed(2)} AZN';
  }

  factory BizProduct.fromJson(Map<String, dynamic> j) => BizProduct(
        name: (j['name'] ?? '').toString(),
        description: (j['description'] ?? '').toString(),
        price: asDouble(j['price']),
        priceQepik: (j['price_qepik'] as num?)?.toInt(),
        imageUrl: (j['image_url'] ?? '').toString(),
        salesCount: (j['sales_count'] as num?)?.toInt() ?? 0,
      );
}

/// Obyekt: `businesses` sətri (+ ən son aktiv komissiya qaydası).
class Biz {
  const Biz({
    required this.id,
    required this.name,
    required this.category,
    required this.address,
    required this.latitude,
    required this.longitude,
    this.description = '',
    this.workingHours = '',
    this.phone = '',
    this.photoUrl = '',
    this.status = 'active',
    this.rule,
    this.products = const <BizProduct>[],
  });

  final String id;
  final String name;
  final String category;
  final String address;
  final double latitude;
  final double longitude;
  final String description;
  final String workingHours;
  final String phone;
  final String photoUrl;
  final String status;
  final CommissionRule? rule;
  final List<BizProduct> products;

  String get commissionLabel =>
      rule?.label ?? _m('sheet.commissionNotSet');

  String get categoryLabel {
    const keys = <String>{
      'restaurant',
      'pub',
      'cafe',
      'shop',
      'souvenir',
      'transport',
      'other',
    };
    if (keys.contains(category)) return _m('cat.$category');
    return category.isEmpty ? _m('cat.other') : category;
  }

  factory Biz.fromJson(
    Map<String, dynamic> j, {
    CommissionRule? rule,
    List<BizProduct> products = const <BizProduct>[],
  }) {
    var category = (j['category'] ?? 'other').toString();
    var description = (j['description'] ?? '').toString();

    // Baza `pub` və `cafe` növünü qəbul etmədiyi üçün əsl növ açıqlamanın
    // əvvəlində `[[pin:pub]]` şəklində saxlanılır. Onu geri qaytarırıq.
    const marker = '[[pin:';
    if (description.startsWith(marker)) {
      final end = description.indexOf(']]');
      if (end > marker.length) {
        category = description.substring(marker.length, end);
        description = description.substring(end + 2);
      }
    }

    return Biz(
      id: j['id'].toString(),
      name: (j['name'] ?? '').toString(),
      category: category,
      address: (j['address'] ?? '').toString(),
      latitude: asDouble(j['latitude']),
      longitude: asDouble(j['longitude']),
      description: description,
      workingHours: (j['working_hours'] ?? '').toString(),
      phone: (j['phone'] ?? '').toString(),
      photoUrl: (j['photo_url'] ?? j['image_url'] ?? '').toString(),
      status: (j['status'] ?? 'active').toString(),
      rule: rule,
      products: products,
    );
  }
}

/// Çekdəki bir məhsul sətri (`transaction_items`).
class TxnItem {
  const TxnItem({
    required this.name,
    required this.quantity,
    required this.unitPrice,
    this.unitPriceQepik,
  });

  final String name;
  final int quantity;
  final double unitPrice;
  final int? unitPriceQepik;

  double get total {
    final q = unitPriceQepik;
    if (q != null) return (q * quantity) / 100;
    return unitPrice * quantity;
  }

  factory TxnItem.fromJson(Map<String, dynamic> j) => TxnItem(
        name: (j['name'] ?? '').toString(),
        quantity: (j['quantity'] as num?)?.toInt() ?? 1,
        unitPrice: asDouble(j['unit_price']),
        unitPriceQepik: (j['unit_price_qepik'] as num?)?.toInt(),
      );
}

/// Əməliyyat: `transactions` sətri.
class Txn {
  const Txn({
    required this.id,
    required this.businessId,
    required this.businessName,
    required this.gross,
    this.eligible,
    required this.status,
    this.receiptRef = '',
    this.rejectReason = '',
    this.createdAt,
    this.guideName = '',
    this.guideCode = '',
    this.commission,
    this.touristName = '',
    this.cardLast8 = '',
    this.items = const <TxnItem>[],
  });

  final String id;
  final String businessId;
  final String businessName;
  final double gross;
  final double? eligible;
  final String status;
  final String receiptRef;
  final String rejectReason;
  final DateTime? createdAt;
  final String guideName;
  final String guideCode;

  /// Serverin hesabladığı komissiya (mobil tətbiqdə hesablanmır).
  final double? commission;

  /// Turistin adı və ödəniş kartının yalnız son 8 rəqəmi.
  final String touristName;
  final String cardLast8;

  /// Çekdəki məhsullar.
  final List<TxnItem> items;

  /// "•••• •••• 1234 5678"
  String get maskedCard {
    if (cardLast8.length < 8) return cardLast8;
    return '•••• •••• ${cardLast8.substring(0, 4)} ${cardLast8.substring(4)}';
  }

  String get shortCard {
    if (cardLast8.length < 4) return cardLast8;
    return '•••• ${cardLast8.substring(cardLast8.length - 4)}';
  }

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
    return _m('status.$status');
  }

  factory Txn.fromJson(Map<String, dynamic> j) {
    final biz = j['businesses'];
    return Txn(
      id: j['id'].toString(),
      businessId: (j['business_id'] ?? '').toString(),
      businessName: biz is Map && biz['name'] != null
          ? biz['name'].toString()
          : _m('biz.object'),
      gross: asDouble(j['gross_amount']),
      eligible:
          j['eligible_amount'] == null ? null : asDouble(j['eligible_amount']),
      status: (j['status'] ?? 'pending').toString(),
      receiptRef: (j['receipt_ref'] ?? '').toString(),
      rejectReason: (j['reject_reason'] ?? '').toString(),
      createdAt: DateTime.tryParse('${j['created_at'] ?? ''}'),
      touristName: (j['tourist_name'] ?? '').toString(),
      cardLast8: (j['card_last8'] ?? '').toString(),
      commission: j['commission_qepik'] == null
          ? null
          : asDouble(j['commission_qepik']) / 100,
    );
  }

  Txn copyWith({
    String? businessName,
    String? guideName,
    String? guideCode,
    double? commission,
    List<TxnItem>? items,
  }) =>
      Txn(
        id: id,
        businessId: businessId,
        businessName: businessName ?? this.businessName,
        gross: gross,
        eligible: eligible,
        status: status,
        receiptRef: receiptRef,
        rejectReason: rejectReason,
        createdAt: createdAt,
        guideName: guideName ?? this.guideName,
        guideCode: guideCode ?? this.guideCode,
        commission: commission ?? this.commission,
        touristName: touristName,
        cardLast8: cardLast8,
        items: items ?? this.items,
      );
}

/// `guide_balance` görünüşü.
class Balance {
  const Balance({
    this.totalEarned = 0,
    this.paid = 0,
    this.requested = 0,
    this.cancelled = 0,
    this.pendingCount = 0,
    this.pendingGross = 0,
    this.available = 0,
  });

  final double totalEarned;
  final double paid;
  final double requested;
  final double cancelled;
  final int pendingCount;
  final double pendingGross;
  final double available;

  factory Balance.fromJson(Map<String, dynamic> j) => Balance(
        totalEarned: asDouble(j['total_earned']),
        paid: asDouble(j['paid_amount']),
        requested: asDouble(j['requested_amount']),
        cancelled: asDouble(j['cancelled_amount']),
        pendingCount: (j['pending_count'] as num?)?.toInt() ?? 0,
        pendingGross: asDouble(j['pending_gross']),
        available: asDouble(j['available_balance']),
      );
}

/// `guides` + `profiles` məlumatı.
class GuideInfo {
  const GuideInfo({
    this.fullName = '',
    this.phone = '',
    this.phoneVerified = false,
    this.email = '',
    this.role = 'guide',
    this.guideCode = '',
    this.verification = 'pending',
    this.status = 'active',
    this.validUntil,
    this.avatarUrl = '',
  });

  final String fullName;
  final String phone;

  /// Telefon yalnız real SMS OTP ilə təsdiqləndikdə `true` olur.
  final bool phoneVerified;
  final String email;
  final String role;
  final String guideCode;
  final String verification;

  /// Profil kartındakı şəkil (`profiles.avatar_url`).
  final String avatarUrl;

  /// `profiles.status`: active | disabled (server enum).
  final String status;

  /// Bələdçilik müddətinin son tarixi (`guides.valid_until`).
  final DateTime? validUntil;

  bool get verified => verification == 'verified';
  bool get frozen => status == 'frozen' || status == 'disabled';
  bool get deleted => status == 'deleted';
  bool get active => !frozen && !deleted;
  bool get isBusinessOwner => role == 'business';

  /// Hesabın növü: bələdçi, mağaza sahibi və ya admin.
  String get roleLabel {
    switch (role) {
      case 'business':
        return _m('role.business');
      case 'admin':
      case 'super_admin':
        return _m('role.admin');
      default:
        return _m('profile.guide');
    }
  }

  String get verificationLabel {
    switch (verification) {
      case 'verified':
        return _m('status.approved');
      case 'rejected':
        return _m('status.rejected');
      default:
        return _m('verify.pending');
    }
  }

  GuideInfo copyWith({
    String? fullName,
    String? phone,
    bool? phoneVerified,
    String? email,
    String? role,
    String? guideCode,
    String? verification,
    String? status,
    DateTime? validUntil,
    String? avatarUrl,
  }) =>
      GuideInfo(
        fullName: fullName ?? this.fullName,
        phone: phone ?? this.phone,
        phoneVerified: phoneVerified ?? this.phoneVerified,
        email: email ?? this.email,
        role: role ?? this.role,
        guideCode: guideCode ?? this.guideCode,
        verification: verification ?? this.verification,
        status: status ?? this.status,
        validUntil: validUntil ?? this.validUntil,
        avatarUrl: avatarUrl ?? this.avatarUrl,
      );
}

String dateText(DateTime? d) {
  if (d == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)}.${d.year} ${two(d.hour)}:${two(d.minute)}';
}
