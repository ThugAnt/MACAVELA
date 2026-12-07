import 'package:flutter/material.dart';

import 'app.dart';
import 'core/api_client.dart';
import 'core/app_settings.dart';
import 'core/prefs.dart';
import 'data/app_events.dart';
import 'data/scan_history.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Prefs.init();
  await AppSettings.instance.load();
  await ScanHistory.load();
  await AppEvents.load();
  await ApiClient.instance.loadToken();
  runApp(const MacavelaApp());
}