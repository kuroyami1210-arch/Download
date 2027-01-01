import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'services/api_client.dart';
import 'services/download_service.dart';
import 'services/history_store.dart';
import 'services/storage_service.dart';
import 'state/app_navigator.dart';
import 'state/download_controller.dart';
import 'state/settings_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  final settings = SettingsController(prefs);
  final storage = DeviceStorage();
  final controller = DownloadController(
    api: ApiClient(),
    downloader: DownloadService(storage: storage),
    storage: storage,
    history: HistoryStore(),
    settings: settings,
  );
  await controller.init();

  runApp(
    UnduhinApp(
      settings: settings,
      controller: controller,
      navigator: AppNavigator(),
    ),
  );
}
