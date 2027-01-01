import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_settings.dart';
import '../models/receipt_request.dart';
import 'supabase_api.dart';

/// Çek sorğuları ilə iş: göndərmə, siyahı və status dəyişmə.
/// Bütün yazmalar server funksiyaları ilə aparılır
/// (bax: supabase/receipt_requests.sql).
class ReceiptRequestsApi {
  ReceiptRequestsApi._();

  static SupabaseClient get _db => Supabase.instance.client;

  /// Çekin şəklini `business-images` bucket-inə yükləyir.
  static Future<String> uploadReceipt(
    Uint8List bytes, {
    String extension = 'jpg',
  }) async {
    final uid = Api.userId;
    if (uid == null) {
      throw Exception(AppStrings.lookup(
          AppSettings.instance.language.value, 'api.sessionEnded'));
    }
    final ext =
        extension.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final path = 'receipts/$uid-${DateTime.now().millisecondsSinceEpoch}'
        '.${ext.isEmpty ? 'jpg' : ext}';
    await _db.storage.from('business-images').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: ext == 'png' ? 'image/png' : 'image/jpeg',
            upsert: true,
          ),
        );
    return _db.storage.from('business-images').getPublicUrl(path);
  }

  /// Yeni sorğu göndərir. Eyni fiskal ID aktiv sorğuda varsa server
  /// xəta qaytarır (unikal indeks).
  static Future<void> create({
    required String businessId,
    required String fiscalId,
    required double amount,
    required String imageUrl,
    String note = '',
  }) async {
    final uid = Api.userId;
    if (uid == null) {
      throw Exception(AppStrings.lookup(
          AppSettings.instance.language.value, 'api.sessionEnded'));
    }
    await _db.from('receipt_requests').insert({
      'guide_id': uid,
      'business_id': businessId,
      'fiscal_id': fiscalId.trim(),
      'amount': amount,
      'receipt_image_url': imageUrl,
      'note': note.trim(),
      'status': 'pending',
    });
  }

  /// Bələdçinin öz sorğuları.
  static Future<List<ReceiptRequest>> myRequests() async {
    final uid = Api.userId;
    if (uid == null) return const <ReceiptRequest>[];
    final rows = await _db
        .from('receipt_requests_view')
        .select()
        .eq('guide_id', uid)
        .order('created_at', ascending: false);
    return rows.map<ReceiptRequest>(ReceiptRequest.fromJson).toList();
  }

  /// Mağaza sahibinin mağazalarına gələn sorğular.
  static Future<List<ReceiptRequest>> businessRequests(
      List<String> businessIds) async {
    if (businessIds.isEmpty) return const <ReceiptRequest>[];
    final rows = await _db
        .from('receipt_requests_view')
        .select()
        .inFilter('business_id', businessIds)
        .order('created_at', ascending: false);
    return rows.map<ReceiptRequest>(ReceiptRequest.fromJson).toList();
  }

  /// Admin üçün bütün çek sorğuları (RLS adminə hamısını göstərir).
  static Future<List<ReceiptRequest>> allRequests() async {
    try {
      final rows = await _db
          .from('receipt_requests_view')
          .select()
          .order('created_at', ascending: false)
          .limit(100);
      return rows.map<ReceiptRequest>(ReceiptRequest.fromJson).toList();
    } catch (_) {
      return const <ReceiptRequest>[];
    }
  }

  static Future<void> approve(String id) =>
      _db.rpc('receipt_request_approve', params: {'p_id': id});

  /// Sahib: pul köçürməsini tamamlayır. Yalnız sorğunu göndərən
  /// bələdçi hesabına köçürülə bilər. Köçürmə tamamlanmasa çek
  /// təsdiqlənmir və sorğularda qalır.
  static Future<void> transfer(String id) async {
    await approve(id);
    await markPaid(id);
  }

  static Future<void> reject(String id, String reason) =>
      _db.rpc('receipt_request_reject', params: {
        'p_id': id,
        'p_reason': reason.trim(),
      });

  /// Sahib: "Ödədim".
  static Future<void> markPaid(String id) =>
      _db.rpc('receipt_request_mark_paid', params: {'p_id': id});

  /// Bələdçi: "Aldım".
  static Future<void> confirmReceived(String id) =>
      _db.rpc('receipt_request_confirm_received', params: {'p_id': id});

  /// Gecikən ödənişlərin sayı (xatırlatma).
  static Future<int> overdueCount() async {
    try {
      final value = await _db.rpc('receipt_overdue_count');
      if (value is int) return value;
      return int.tryParse('$value') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Xəta mətnini istifadəçiyə uyğun göstərir.
  static String errorText(Object e) {
    if (e is PostgrestException && e.code == '23505') {
      return AppStrings.lookup(
          AppSettings.instance.language.value, 'req.duplicate');
    }
    return Api.errorText(e);
  }
}
