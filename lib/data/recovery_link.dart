import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';

import '../core/recovery_link_utils.dart';

/// Tətbiqə gələn parol bərpa linklərini dinləyir.
///
/// Link yükləmə ekranı bitməmiş gələ bilər; ona görə son link [incoming]
/// dəyərində saxlanılır və ekran onu götürəndə təmizlənir.
class RecoveryLink {
  RecoveryLink._();

  static final ValueNotifier<Uri?> incoming = ValueNotifier<Uri?>(null);

  static StreamSubscription<Uri>? _sub;
  static String? _lastText;
  static DateTime? _lastAt;

  /// Dinləməni başladır. Bir dəfədən çox çağırılsa, təkrar qoşulmur.
  static Future<void> start() async {
    if (_sub != null) return;
    final links = AppLinks();
    _sub = links.uriLinkStream.listen(
      _accept,
      onError: (_) {
        // Link axını xətası tətbiqi dayandırmır.
      },
    );
    try {
      final initial = await links.getInitialLink();
      if (initial != null) _accept(initial);
    } catch (_) {
      // İlkin link oxunmadı — axın yenə işləyir.
    }
  }

  static void _accept(Uri uri) {
    if (!isPasswordResetLink(uri)) return;
    final now = DateTime.now();
    final text = uri.toString();
    // Eyni link həm ilkin, həm də axın vasitəsilə gələ bilər.
    if (_lastText == text &&
        _lastAt != null &&
        now.difference(_lastAt!) < const Duration(seconds: 3)) {
      return;
    }
    _lastText = text;
    _lastAt = now;
    incoming.value = uri;
  }
}
