import 'package:flutter/material.dart';

import '../data/supabase_api.dart';
import 'api_client.dart';
import 'app_settings.dart';

/// Çıxışdan əvvəl təsdiq pəncərəsi: "Çıxmaq istədiyinizdən əminsiniz?"
/// "Qal" pəncərəni bağlayır, "Çıx" hesabdan çıxır.
Future<bool> confirmLogout(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(context.tr('logout.title')),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(context.tr('logout.stay')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFC92A2A),
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(context.tr('logout.confirm')),
        ),
      ],
    ),
  );
  return ok == true;
}

/// Təsdiqdən sonra hesabdan çıxır.
Future<void> logoutWithConfirm(BuildContext context) async {
  if (!await confirmLogout(context)) return;
  await Api.signOut();
  await ApiClient.instance.logout();
}
