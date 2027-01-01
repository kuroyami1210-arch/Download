import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/theme.dart';
import 'screens/home_shell.dart';
import 'state/app_navigator.dart';
import 'state/download_controller.dart';
import 'state/settings_controller.dart';

class UnduhinApp extends StatelessWidget {
  const UnduhinApp({
    super.key,
    required this.settings,
    required this.controller,
    required this.navigator,
  });

  final SettingsController settings;
  final DownloadController controller;
  final AppNavigator navigator;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsController>.value(value: settings),
        ChangeNotifierProvider<DownloadController>.value(value: controller),
        ChangeNotifierProvider<AppNavigator>.value(value: navigator),
      ],
      child: Consumer<SettingsController>(
        builder: (context, settings, _) {
          return MaterialApp(
            title: 'Unduhin',
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(Brightness.light),
            darkTheme: buildAppTheme(Brightness.dark),
            themeMode: settings.themeMode,
            home: const HomeShell(),
          );
        },
      ),
    );
  }
}
