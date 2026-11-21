import 'package:flutter/material.dart';

import 'app.dart';
import 'services/demo_accounts.dart';
import 'services/demo_civic_store.dart';
import 'services/local_storage_service.dart';
import 'theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize local storage first
  await LocalStorageService.instance.init();

  // Initialize demo account service (loads registered accounts from persistence)
  await DemoAccountService.instance.init();

  // Initialize demo civic store (loads persisted data + seeds demo data if empty)
  await DemoCivicStore.instance.initialize();

  await ThemeController.initialize();
  runApp(const CivicPulseApp());
}
