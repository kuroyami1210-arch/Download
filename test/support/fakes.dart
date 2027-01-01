import 'dart:async';
import 'dart:io';

import 'package:unduhin/models/media_info.dart';
import 'package:unduhin/models/media_platform.dart';
import 'package:unduhin/models/server_status.dart';
import 'package:unduhin/services/api_client.dart';
import 'package:unduhin/services/download_service.dart';
import 'package:unduhin/services/storage_service.dart';

/// ApiClient palsu untuk test tanpa jaringan.
class FakeApiClient extends ApiClient {
  FakeApiClient();

  ServerStatus? healthResult;
  Object? healthError;
  MediaInfo? infoResult;
  Object? infoError;
  int healthCalls = 0;
  int infoCalls = 0;

  @override
  Future<ServerStatus> health(String baseUrl) async {
    healthCalls++;
    if (healthError != null) throw healthError!;
    return healthResult ??
        const ServerStatus(
          version: '1.0.0',
          ytDlpVersion: '2026.12.12',
          ffmpegAvailable: true,
        );
  }

  @override
  Future<MediaInfo> fetchInfo(String baseUrl, String url) async {
    infoCalls++;
    if (infoError != null) throw infoError!;
    return infoResult ??
        const MediaInfo(
          id: 'abc',
          title: 'Video Contoh',
          uploader: 'Kreator Contoh',
          durationSeconds: 125,
          webpageUrl: 'https://youtu.be/abc',
          platform: MediaPlatform.youtube,
          qualities: [1080, 720, 360],
        );
  }
}

/// Penyimpanan in-memory untuk test.
class FakeStorage implements MediaStorage {
  final Map<String, int> files = {};
  final List<String> deleted = [];
  bool exportShouldFail = false;
  String? exportLabel;

  @override
  Future<String> downloadsDirectoryPath() async => '/fake/Unduhin';

  @override
  Future<String> partFilePath(String id) async => '/fake/parts/$id.part';

  @override
  Future<String> commitFile({
    required String partPath,
    required String fileName,
  }) async {
    final path = '/fake/Unduhin/$fileName';
    files[path] = files.remove(partPath) ?? 0;
    return path;
  }

  @override
  Future<String?> exportToDownloads({
    required String filePath,
    required String format,
  }) async {
    if (exportShouldFail) throw const FileSystemException('gagal ekspor');
    final name = filePath.split('/').last;
    return exportLabel ?? 'Download/Unduhin/$name';
  }

  @override
  Future<bool> exists(String path) async => files.containsKey(path);

  @override
  Future<int> fileSize(String path) async => files[path] ?? 0;

  @override
  Future<void> deleteFile(String path) async {
    deleted.add(path);
    files.remove(path);
  }
}

/// DownloadService palsu yang bisa dikendalikan dari test.
class FakeDownloadService extends DownloadService {
  FakeDownloadService(MediaStorage storage) : super(storage: storage);

  final List<String> cancelled = [];
  Completer<String>? _current;
  DownloadProgressCallback? _onProgress;
  String? lastFormat;
  String? lastQuality;
  int? lastBitrate;
  String? lastBaseUrl;
  String? lastUrl;
  int downloadCalls = 0;

  /// Selesaikan unduhan yang sedang berjalan dengan path file sementara.
  void completeDownload({String? partPath}) {
    final completer = _current;
    if (completer == null || completer.isCompleted) return;
    completer.complete(partPath ?? '/fake/parts/part.part');
  }

  void failDownload(Object error) {
    final completer = _current;
    if (completer == null || completer.isCompleted) return;
    completer.completeError(error);
  }

  void reportProgress(int received, int total) {
    _onProgress?.call(received, total);
  }

  @override
  Future<String> download({
    required String id,
    required String baseUrl,
    required String url,
    required String format,
    required String quality,
    int? bitrate,
    required DownloadProgressCallback onProgress,
  }) {
    downloadCalls++;
    lastBaseUrl = baseUrl;
    lastUrl = url;
    lastFormat = format;
    lastQuality = quality;
    lastBitrate = bitrate;
    _onProgress = onProgress;
    final completer = Completer<String>();
    _current = completer;
    return completer.future;
  }

  @override
  void cancel(String id) {
    cancelled.add(id);
    final completer = _current;
    if (completer != null && !completer.isCompleted) {
      completer.completeError(const DownloadCancelled());
    }
  }
}
