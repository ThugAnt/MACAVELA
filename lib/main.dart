import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/api_client.dart';
import 'core/app_settings.dart';
import 'core/config.dart';
import 'core/prefs.dart';
import 'data/admin_store_store.dart';
import 'data/app_events.dart';
import 'data/cash_out_store.dart';
import 'data/guide_profile.dart';
import 'data/scan_history.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabaseAnonKey,
  );
  await Prefs.init();
  await ApiClient.instance.loadToken();
  await ScanHistory.load();
  await AppEvents.load();
  await AdminStores.load();
  await CashOutStore.load();
  await GuideValidity.load();
  await AppSettings.instance.load();
  runApp(const MacavelaApp());
}
