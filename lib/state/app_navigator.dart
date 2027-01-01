import 'package:flutter/foundation.dart';

/// Navigasi tab utama aplikasi (Unduh, Riwayat, Pengaturan).
class AppNavigator extends ChangeNotifier {
  int _index = 0;
  int get index => _index;

  void goTo(int index) {
    if (_index == index) return;
    _index = index;
    notifyListeners();
  }
}
