import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../core/formatters.dart';
import '../models/download_task.dart';
import '../models/media_info.dart';
import '../models/media_platform.dart';
import '../models/server_status.dart';
import '../services/api_client.dart';
import '../services/download_service.dart';
import '../services/history_store.dart';
import '../services/storage_service.dart';
import 'settings_controller.dart';

class _SpeedSample {
  const _SpeedSample(this.time, this.bytes);
  final DateTime time;
  final int bytes;
}

/// Mengelola informasi media, antrean unduhan, dan riwayat.
class DownloadController extends ChangeNotifier {
  DownloadController({
    required this.api,
    required this.downloader,
    required this.storage,
    required this.history,
    required this.settings,
  });

  final ApiClient api;
  final DownloadService downloader;
  final MediaStorage storage;
  final HistoryStore history;
  final SettingsController settings;

  final List<DownloadTask> _tasks = [];
  final Map<String, DateTime> _lastNotify = {};
  final Map<String, _SpeedSample> _speedSamples = {};

  ServerStatus? _serverStatus;
  bool _serverChecking = false;
  String? _serverError;
  int _serverCheckSeq = 0;
  int _idSequence = 0;
  bool _historyLoaded = false;

  List<DownloadTask> get tasks => List.unmodifiable(_tasks);
  ServerStatus? get serverStatus => _serverStatus;
  bool get serverChecking => _serverChecking;
  String? get serverError => _serverError;
  bool get historyLoaded => _historyLoaded;

  List<DownloadTask> get activeTasks =>
      _tasks.where((task) => task.isActive).toList(growable: false);

  List<DownloadTask> get failedTasks =>
      _tasks.where((task) => task.isFailed).toList(growable: false);

  List<DownloadTask> get completedTasks {
    final completed = _tasks.where((task) => task.isCompleted).toList();
    completed.sort((a, b) {
      final aTime = a.completedAt ?? a.createdAt;
      final bTime = b.completedAt ?? b.createdAt;
      return bTime.compareTo(aTime);
    });
    return completed;
  }

  int get activeCount => _tasks.where((task) => task.isActive).length;

  /// Muat riwayat unduhan yang selesai dari penyimpanan lokal.
  Future<void> init() async {
    if (_historyLoaded) return;
    final saved = await history.load();
    for (final task in saved) {
      if (!_tasks.any((existing) => existing.id == task.id)) {
        _tasks.add(task);
      }
    }
    _historyLoaded = true;
    notifyListeners();
  }

  /// Cek kesehatan server yang sedang diatur.
  Future<void> checkServer() async {
    final seq = ++_serverCheckSeq;
    _serverChecking = true;
    _serverError = null;
    notifyListeners();
    try {
      final status = await api.health(settings.serverUrl);
      if (seq != _serverCheckSeq) return;
      _serverStatus = status;
      _serverError = null;
    } catch (error) {
      if (seq != _serverCheckSeq) return;
      _serverStatus = null;
      _serverError = error is ApiException
          ? error.message
          : 'Tidak dapat terhubung ke server.';
    } finally {
      if (seq == _serverCheckSeq) {
        _serverChecking = false;
        notifyListeners();
      }
    }
  }

  /// Ambil metadata media dari link yang ditempel pengguna.
  Future<MediaInfo> fetchInfo(String rawInput) async {
    final url = extractUrlFromText(rawInput);
    if (url == null) {
      throw const ApiException(
        'Link tidak ditemukan. Tempel link YouTube, TikTok, atau Instagram.',
      );
    }
    if (detectPlatformFromUrl(url) == MediaPlatform.unknown) {
      throw const ApiException(
        'Link tidak didukung. Hanya YouTube, TikTok, dan Instagram yang tersedia.',
      );
    }
    return api.fetchInfo(settings.serverUrl, url);
  }

  /// Mulai unduhan baru dari [MediaInfo].
  Future<void> startDownload({
    required MediaInfo info,
    required String sourceUrl,
    required String format,
    required String quality,
    required String qualityLabel,
    int? bitrate,
  }) {
    return _enqueue(
      title: info.title,
      uploader: info.uploader,
      sourceUrl: sourceUrl,
      platform: info.platform,
      thumbnail: info.thumbnail,
      format: format,
      quality: quality,
      qualityLabel: qualityLabel,
      bitrate: bitrate,
    );
  }

  Future<void> _enqueue({
    required String title,
    required String uploader,
    required String sourceUrl,
    required MediaPlatform platform,
    required String? thumbnail,
    required String format,
    required String quality,
    required String qualityLabel,
    required int? bitrate,
  }) {
    final now = DateTime.now();
    final id = '${now.microsecondsSinceEpoch}-${_idSequence++}';
    final task = DownloadTask(
      id: id,
      title: title,
      uploader: uploader,
      sourceUrl: sourceUrl,
      platform: platform,
      thumbnail: thumbnail,
      format: format,
      quality: quality,
      qualityLabel: qualityLabel,
      bitrate: bitrate,
      createdAt: now,
      status: DownloadStatus.preparing,
    );
    _tasks.insert(0, task);
    notifyListeners();
    return _run(task);
  }

  Future<void> _run(DownloadTask original) async {
    final baseUrl = settings.serverUrl;
    final shouldExport = settings.autoExport;
    try {
      final partPath = await downloader.download(
        id: original.id,
        baseUrl: baseUrl,
        url: original.sourceUrl,
        format: original.format,
        quality: original.quality,
        bitrate: original.bitrate,
        onProgress: (received, total) =>
            _onProgress(original.id, received, total),
      );

      if (_find(original.id) == null) {
        // Dibatalkan saat proses unduh berjalan.
        await storage.deleteFile(partPath);
        return;
      }

      _update(
        original.id,
        (task) => task.copyWith(status: DownloadStatus.saving),
      );

      final fileName = '${sanitizeFileName(original.title)}.${original.format}';
      final finalPath = await storage.commitFile(
        partPath: partPath,
        fileName: fileName,
      );

      String? exportedPath;
      var exportFailed = false;
      if (shouldExport) {
        try {
          exportedPath = await storage.exportToDownloads(
            filePath: finalPath,
            format: original.format,
          );
        } catch (_) {
          exportFailed = true;
        }
      }

      final size = await storage.fileSize(finalPath);
      final current = _find(original.id);
      if (current == null) {
        // Tugas dihapus/dibatalkan saat file sedang dipindahkan.
        await storage.deleteFile(finalPath);
        return;
      }

      final completed = current.copyWith(
        status: DownloadStatus.completed,
        fileName: p.basename(finalPath),
        filePath: finalPath,
        exportedPath: exportedPath,
        exportFailed: exportFailed,
        sizeBytes: size,
        receivedBytes: size,
        totalBytes: size,
        speedBytesPerSec: 0,
        completedAt: DateTime.now(),
      );
      _replace(completed);
      _cleanupTracking(original.id);
      await _persistHistory();
    } on DownloadCancelled {
      _removeInternal(original.id);
    } catch (error) {
      if (_find(original.id) == null) return;
      _update(
        original.id,
        (task) => task.copyWith(
          status: DownloadStatus.failed,
          speedBytesPerSec: 0,
          error: _friendlyError(error),
        ),
      );
      _cleanupTracking(original.id);
    }
  }

  void _onProgress(String id, int received, int total) {
    final task = _find(id);
    if (task == null ||
        task.status == DownloadStatus.completed ||
        task.status == DownloadStatus.failed) {
      return;
    }

    final now = DateTime.now();
    var speed = task.speedBytesPerSec;
    final previous = _speedSamples[id];
    if (previous != null) {
      final elapsedMs = now.difference(previous.time).inMilliseconds;
      if (elapsedMs >= 150) {
        final bytesPerSecond =
            (received - previous.bytes) * 1000 / elapsedMs;
        if (bytesPerSecond >= 0) {
          speed = speed <= 0
              ? bytesPerSecond
              : speed * 0.6 + bytesPerSecond * 0.4;
        }
        _speedSamples[id] = _SpeedSample(now, received);
      }
    } else {
      _speedSamples[id] = _SpeedSample(now, received);
    }

    final updated = task.copyWith(
      status: DownloadStatus.downloading,
      receivedBytes: received,
      totalBytes: total > 0 ? total : 0,
      speedBytesPerSec: speed,
    );
    final index = _tasks.indexWhere((item) => item.id == id);
    if (index < 0) return;
    _tasks[index] = updated;

    final last = _lastNotify[id];
    final finished = total > 0 && received >= total;
    if (last == null ||
        finished ||
        now.difference(last).inMilliseconds >= 100) {
      _lastNotify[id] = now;
      notifyListeners();
    }
  }

  /// Batalkan unduhan yang sedang berjalan.
  void cancel(String id) {
    final task = _find(id);
    if (task == null || !task.isActive) return;
    downloader.cancel(id);
    _removeInternal(id);
  }

  /// Ulangi unduhan yang gagal dengan pengaturan server terbaru.
  Future<void> retry(String id) {
    final task = _find(id);
    if (task == null || !task.isFailed) return Future.value();
    _removeInternal(id);
    return _enqueue(
      title: task.title,
      uploader: task.uploader,
      sourceUrl: task.sourceUrl,
      platform: task.platform,
      thumbnail: task.thumbnail,
      format: task.format,
      quality: task.quality,
      qualityLabel: task.qualityLabel,
      bitrate: task.bitrate,
    );
  }

  /// Hapus tugas dari daftar. File lokal ikut dihapus bila [deleteFile].
  Future<void> removeTask(String id, {bool deleteFile = true}) async {
    final task = _find(id);
    if (task == null) return;
    if (task.isActive) {
      downloader.cancel(id);
    }
    _removeInternal(id);
    if (deleteFile && task.filePath != null) {
      await storage.deleteFile(task.filePath!);
    }
    if (task.isCompleted) {
      await _persistHistory();
    }
  }

  /// Salin manual file yang sudah selesai ke folder Download publik.
  Future<bool> exportTask(String id) async {
    final task = _find(id);
    if (task == null || !task.isCompleted || task.filePath == null) {
      return false;
    }
    try {
      final label = await storage.exportToDownloads(
        filePath: task.filePath!,
        format: task.format,
      );
      if (label == null) {
        _update(id, (t) => t.copyWith(exportFailed: true));
        return false;
      }
      _update(
        id,
        (t) => t.copyWith(exportedPath: label, exportFailed: false),
      );
      await _persistHistory();
      return true;
    } catch (_) {
      _update(id, (t) => t.copyWith(exportFailed: true));
      return false;
    }
  }

  /// Hapus semua riwayat unduhan yang sudah selesai (file tidak dihapus).
  Future<void> clearCompleted() async {
    _tasks.removeWhere((task) => task.isCompleted);
    notifyListeners();
    await _persistHistory();
  }

  Future<bool> fileExists(String? path) async {
    if (path == null || path.isEmpty) return false;
    return storage.exists(path);
  }

  Future<String> downloadsDirectoryPath() => storage.downloadsDirectoryPath();

  Future<void> _persistHistory() =>
      history.save(_tasks.where((task) => task.isCompleted).toList());

  DownloadTask? _find(String id) {
    for (final task in _tasks) {
      if (task.id == id) return task;
    }
    return null;
  }

  void _update(
    String id,
    DownloadTask Function(DownloadTask task) transform,
  ) {
    final index = _tasks.indexWhere((task) => task.id == id);
    if (index < 0) return;
    _tasks[index] = transform(_tasks[index]);
    notifyListeners();
  }

  void _replace(DownloadTask task) {
    final index = _tasks.indexWhere((item) => item.id == task.id);
    if (index < 0) return;
    _tasks[index] = task;
    notifyListeners();
  }

  void _removeInternal(String id) {
    final before = _tasks.length;
    _tasks.removeWhere((task) => task.id == id);
    _cleanupTracking(id);
    if (_tasks.length != before) notifyListeners();
  }

  void _cleanupTracking(String id) {
    _lastNotify.remove(id);
    _speedSamples.remove(id);
  }

  String _friendlyError(Object error) {
    if (error is ApiException) return error.message;
    return 'Terjadi kesalahan saat mengunduh. Coba lagi.';
  }
}
