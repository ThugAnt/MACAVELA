import 'package:flutter/material.dart';

import '../data/supabase_api.dart';
import 'api_client.dart';
import 'confirm_dialog.dart';

/// Çıxışdan əvvəl təsdiq pəncərəsi: "Çıxmaq istədiyinizdən əminsiniz?"
/// "Qal" pəncərəni bağlayır, "Çıx" hesabdan çıxır.
Future<bool> confirmLogout(BuildContext context) {
  return showConfirmDialog(
    context,
    title: 'Çıxmaq istədiyinizdən əminsiniz?',
    cancelLabel: 'Qal',
    confirmLabel: 'Çıx',
    destructive: true,
  );
}

/// Təsdiqdən sonra hesabdan çıxır.
Future<void> logoutWithConfirm(BuildContext context) async {
  if (!await confirmLogout(context)) return;
  await Api.signOut();
  await ApiClient.instance.logout();
}
