import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/download_task.dart';

/// Menyimpan riwayat unduhan yang sudah selesai ke SharedPreferences.
class HistoryStore {
  static const storageKey = 'unduhin_history_v1';

  Future<List<DownloadTask>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      final tasks = <DownloadTask>[];
      for (final item in decoded) {
        if (item is Map) {
          tasks.add(
            DownloadTask.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
      return tasks;
    } catch (_) {
      return [];
    }
  }

  Future<void> save(List<DownloadTask> tasks) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = jsonEncode(
      tasks.where((task) => task.isCompleted).map((task) => task.toJson()).toList(),
    );
    await prefs.setString(storageKey, payload);
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(storageKey);
  }
}
