import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../state/app_navigator.dart';
import '../state/download_controller.dart';
import 'download_screen.dart';
import 'library_screen.dart';
import 'settings_screen.dart';

/// Kerangka utama dengan navigasi bawah tiga tab.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  @override
  Widget build(BuildContext context) {
    final navigator = context.watch<AppNavigator>();
    final activeCount = context.select<DownloadController, int>(
      (controller) => controller.activeCount,
    );

    Widget historyIcon() => Badge.count(
          count: activeCount,
          isLabelVisible: activeCount > 0,
          backgroundColor: Theme.of(context).colorScheme.primary,
          textColor: Theme.of(context).colorScheme.onPrimary,
          child: const Icon(Icons.history_rounded),
        );

    return Scaffold(
      body: IndexedStack(
        index: navigator.index,
        children: const [
          DownloadScreen(),
          LibraryScreen(),
          SettingsScreen(),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: AppColors.cardBorder(context)),
          ),
        ),
        child: NavigationBar(
          selectedIndex: navigator.index,
          onDestinationSelected: navigator.goTo,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.download_outlined),
              selectedIcon: Icon(Icons.download_rounded),
              label: 'Unduh',
            ),
            NavigationDestination(
              icon: historyIcon(),
              selectedIcon: historyIcon(),
              label: 'Riwayat',
            ),
            const NavigationDestination(
              icon: Icon(Icons.tune_rounded),
              selectedIcon: Icon(Icons.tune_rounded),
              label: 'Pengaturan',
            ),
          ],
        ),
      ),
    );
  }
}
