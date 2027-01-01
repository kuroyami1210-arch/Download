import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/url_utils.dart';

/// Pengaturan aplikasi yang disimpan secara lokal.
class SettingsController extends ChangeNotifier {
  SettingsController(this._prefs) {
    final storedUrl = _prefs.getString(_keyServerUrl);
    _serverUrl = (storedUrl == null || storedUrl.isEmpty)
        ? defaultServerUrl
        : storedUrl;
    final themeIndex = _prefs.getInt(_keyThemeMode) ?? ThemeMode.system.index;
    _themeMode = ThemeMode.values[
        themeIndex.clamp(0, ThemeMode.values.length - 1)];
    _autoExport = _prefs.getBool(_keyAutoExport) ?? true;
  }

  static const defaultServerUrl = 'http://10.0.2.2:8000';
  static const _keyServerUrl = 'unduhin_server_url';
  static const _keyThemeMode = 'unduhin_theme_mode';
  static const _keyAutoExport = 'unduhin_auto_export';

  final SharedPreferences _prefs;

  late String _serverUrl;
  late ThemeMode _themeMode;
  late bool _autoExport;

  String get serverUrl => _serverUrl;
  ThemeMode get themeMode => _themeMode;
  bool get autoExport => _autoExport;

  /// Simpan alamat server (dinormalisasi). Mengembalikan alamat tersimpan,
  /// atau string kosong bila tidak valid.
  Future<String> setServerUrl(String raw) async {
    final normalized = normalizeBaseUrl(raw);
    if (normalized.isEmpty) return '';
    if (normalized != _serverUrl) {
      _serverUrl = normalized;
      await _prefs.setString(_keyServerUrl, normalized);
      notifyListeners();
    }
    return normalized;
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == _themeMode) return;
    _themeMode = mode;
    await _prefs.setInt(_keyThemeMode, mode.index);
    notifyListeners();
  }

  Future<void> setAutoExport(bool value) async {
    if (value == _autoExport) return;
    _autoExport = value;
    await _prefs.setBool(_keyAutoExport, value);
    notifyListeners();
  }
}
