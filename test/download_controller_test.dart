import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unduhin/models/download_task.dart';
import 'package:unduhin/models/media_info.dart';
import 'package:unduhin/models/media_platform.dart';
import 'package:unduhin/services/api_client.dart';
import 'package:unduhin/services/history_store.dart';
import 'package:unduhin/state/download_controller.dart';
import 'package:unduhin/state/settings_controller.dart';

import 'support/fakes.dart';

const _info = MediaInfo(
  id: 'abc',
  title: 'Lagu: Favorit / 2026',
  uploader: 'Kreator',
  durationSeconds: 125,
  webpageUrl: 'https://youtu.be/abc',
  platform: MediaPlatform.youtube,
  qualities: [1080, 720, 360],
);

void main() {
  late SharedPreferences prefs;
  late SettingsController settings;
  late FakeApiClient api;
  late FakeStorage storage;
  late FakeDownloadService downloader;
  late HistoryStore history;
  late DownloadController controller;

  DownloadController buildController() => DownloadController(
        api: api,
        downloader: downloader,
        storage: storage,
        history: history,
        settings: settings,
      );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    settings = SettingsController(prefs);
    api = FakeApiClient();
    storage = FakeStorage();
    downloader = FakeDownloadService(storage);
    history = HistoryStore();
    controller = buildController();
    await controller.init();
  });

  test('checkServer mengisi status dan pesan error', () async {
    await controller.checkServer();
    expect(controller.serverStatus, isNotNull);
    expect(controller.serverStatus!.ytDlpVersion, '2026.12.12');
    expect(controller.serverError, isNull);
    expect(controller.serverChecking, isFalse);

    api.healthError = const ApiException('Server mati');
    await controller.checkServer();
    expect(controller.serverStatus, isNull);
    expect(controller.serverError, 'Server mati');
    expect(controller.serverChecking, isFalse);
  });

  test('fetchInfo memvalidasi link dan mengekstrak URL', () async {
    await expectLater(
      controller.fetchInfo('bukan link'),
      throwsA(isA<ApiException>().having(
        (e) => e.message,
        'message',
        contains('Link tidak ditemukan'),
      )),
    );
    await expectLater(
      controller.fetchInfo('https://vimeo.com/123'),
      throwsA(isA<ApiException>().having(
        (e) => e.message,
        'message',
        contains('tidak didukung'),
      )),
    );
    expect(api.infoCalls, 0);

    final info = await controller.fetchInfo(
      'Cek ini https://youtu.be/abc seru!',
    );
    expect(info.title, 'Video Contoh');
    expect(api.infoCalls, 1);
  });

  test('unduhan MP3 berhasil, disalin ke Download, dan tersimpan di riwayat',
      () async {
    final future = controller.startDownload(
      info: _info,
      sourceUrl: 'https://youtu.be/abc',
      format: 'mp3',
      quality: 'best',
      qualityLabel: '320 kbps',
      bitrate: 320,
    );

    expect(controller.activeCount, 1);
    expect(controller.activeTasks.first.status, DownloadStatus.preparing);

    downloader.reportProgress(0, 2000);
    storage.files['/fake/parts/part.part'] = 2000;
    downloader.reportProgress(1000, 2000);
    expect(controller.activeTasks.first.status, DownloadStatus.downloading);
    expect(controller.activeTasks.first.progress, 0.5);
    expect(controller.activeTasks.first.receivedBytes, 1000);

    downloader.completeDownload(partPath: '/fake/parts/part.part');
    await future;

    expect(controller.activeCount, 0);
    expect(controller.completedTasks, hasLength(1));
    final task = controller.completedTasks.first;
    expect(task.status, DownloadStatus.completed);
    expect(task.fileName, 'Lagu Favorit 2026.mp3');
    expect(task.filePath, '/fake/Unduhin/Lagu Favorit 2026.mp3');
    expect(task.exportedPath, 'Download/Unduhin/Lagu Favorit 2026.mp3');
    expect(task.exportFailed, isFalse);
    expect(task.sizeBytes, 2000);
    expect(task.error, isNull);

    expect(downloader.lastFormat, 'mp3');
    expect(downloader.lastBitrate, 320);
    expect(downloader.lastQuality, 'best');
    expect(downloader.lastBaseUrl, settings.serverUrl);
    expect(downloader.lastUrl, 'https://youtu.be/abc');

    final saved = await history.load();
    expect(saved, hasLength(1));
    expect(saved.first.title, _info.title);
    expect(saved.first.exportedPath, 'Download/Unduhin/Lagu Favorit 2026.mp3');

    // Controller baru membaca riwayat dari penyimpanan.
    final restored = buildController();
    await restored.init();
    expect(restored.completedTasks, hasLength(1));
    expect(restored.completedTasks.first.id, task.id);
  });

  test('autoExport nonaktif tidak menyalin ke folder Download', () async {
    await settings.setAutoExport(false);

    final future = controller.startDownload(
      info: _info,
      sourceUrl: 'https://youtu.be/abc',
      format: 'mp4',
      quality: '720',
      qualityLabel: '720p',
    );
    storage.files['/fake/parts/part.part'] = 5000;
    downloader.completeDownload(partPath: '/fake/parts/part.part');
    await future;

    final task = controller.completedTasks.first;
    expect(task.format, 'mp4');
    expect(task.qualityLabel, '720p');
    expect(task.exportedPath, isNull);
    expect(task.fileName, 'Lagu Favorit 2026.mp4');
    expect(downloader.lastQuality, '720');
    expect(downloader.lastBitrate, isNull);
  });

  test('gagal menyalin ke Download tetap menyelesaikan unduhan', () async {
    storage.exportShouldFail = true;

    final future = controller.startDownload(
      info: _info,
      sourceUrl: 'https://youtu.be/abc',
      format: 'mp3',
      quality: 'best',
      qualityLabel: '128 kbps',
      bitrate: 128,
    );
    downloader.completeDownload(partPath: '/fake/parts/part.part');
    await future;

    final task = controller.completedTasks.first;
    expect(task.isCompleted, isTrue);
    expect(task.exportedPath, isNull);
    expect(task.exportFailed, isTrue);
  });

  test('unduhan gagal bisa diulang dengan pengaturan yang sama', () async {
    final future = controller.startDownload(
      info: _info,
      sourceUrl: 'https://youtu.be/abc',
      format: 'mp4',
      quality: '720',
      qualityLabel: '720p',
    );
    downloader.failDownload(const ApiException('Video tidak tersedia.'));
    await future;

    expect(controller.failedTasks, hasLength(1));
    expect(controller.failedTasks.first.error, 'Video tidak tersedia.');
    expect(controller.completedTasks, isEmpty);

    final retryFuture = controller.retry(controller.failedTasks.first.id);
    expect(controller.failedTasks, isEmpty);
    expect(controller.activeCount, 1);
    expect(downloader.downloadCalls, 2);

    storage.files['/fake/parts/part.part'] = 1234;
    downloader.completeDownload(partPath: '/fake/parts/part.part');
    await retryFuture;

    expect(controller.completedTasks, hasLength(1));
    final task = controller.completedTasks.first;
    expect(task.format, 'mp4');
    expect(task.qualityLabel, '720p');
    expect(task.sizeBytes, 1234);
  });

  test('membatalkan unduhan menghapus tugas dari daftar', () async {
    final future = controller.startDownload(
      info: _info,
      sourceUrl: 'https://youtu.be/abc',
      format: 'mp4',
      quality: 'best',
      qualityLabel: 'Terbaik',
    );
    downloader.reportProgress(10, 100);
    final id = controller.tasks.first.id;

    controller.cancel(id);
    expect(controller.tasks, isEmpty);
    expect(downloader.cancelled, contains(id));

    await future;
    expect(controller.tasks, isEmpty);
    expect(controller.completedTasks, isEmpty);
  });

  test('exportTask manual, removeTask, dan clearCompleted', () async {
    await settings.setAutoExport(false);
    final future = controller.startDownload(
      info: _info,
      sourceUrl: 'https://youtu.be/abc',
      format: 'mp3',
      quality: 'best',
      qualityLabel: '320 kbps',
      bitrate: 320,
    );
    storage.files['/fake/parts/part.part'] = 999;
    downloader.completeDownload(partPath: '/fake/parts/part.part');
    await future;

    final id = controller.completedTasks.first.id;
    expect(controller.completedTasks.first.exportedPath, isNull);

    expect(await controller.exportTask(id), isTrue);
    expect(controller.completedTasks.first.exportedPath,
        'Download/Unduhin/Lagu Favorit 2026.mp3');
    expect((await history.load()).first.exportedPath,
        'Download/Unduhin/Lagu Favorit 2026.mp3');

    expect(await controller.fileExists('/fake/Unduhin/Lagu Favorit 2026.mp3'),
        isTrue);
    expect(await controller.fileExists('/tidak/ada'), isFalse);

    await controller.removeTask(id);
    expect(controller.completedTasks, isEmpty);
    expect(storage.deleted, contains('/fake/Unduhin/Lagu Favorit 2026.mp3'));
    expect(await history.load(), isEmpty);

    // clearCompleted menghapus riwayat tanpa menghapus file.
    final future2 = controller.startDownload(
      info: _info,
      sourceUrl: 'https://youtu.be/abc',
      format: 'mp3',
      quality: 'best',
      qualityLabel: '320 kbps',
      bitrate: 320,
    );
    downloader.completeDownload(partPath: '/fake/parts/part.part');
    await future2;
    expect(controller.completedTasks, hasLength(1));

    final deletedBefore = storage.deleted.length;
    await controller.clearCompleted();
    expect(controller.completedTasks, isEmpty);
    expect(await history.load(), isEmpty);
    expect(storage.deleted.length, deletedBefore);
    expect(await controller.fileExists('/fake/Unduhin/Lagu Favorit 2026.mp3'),
        isTrue);
  });
}
