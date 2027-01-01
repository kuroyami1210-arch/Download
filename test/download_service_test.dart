import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unduhin/services/api_client.dart';
import 'package:unduhin/services/download_service.dart';
import 'package:unduhin/services/storage_service.dart';

class _TempStorage implements MediaStorage {
  _TempStorage(this.root);

  final Directory root;

  @override
  Future<String> downloadsDirectoryPath() async => root.path;

  @override
  Future<String> partFilePath(String id) async =>
      '${root.path}${Platform.pathSeparator}$id.part';

  @override
  Future<String> commitFile({
    required String partPath,
    required String fileName,
  }) async {
    final target = '${root.path}${Platform.pathSeparator}$fileName';
    await File(partPath).rename(target);
    return target;
  }

  @override
  Future<String?> exportToDownloads({
    required String filePath,
    required String format,
  }) async =>
      null;

  @override
  Future<bool> exists(String path) async => File(path).exists();

  @override
  Future<int> fileSize(String path) async => File(path).length();

  @override
  Future<void> deleteFile(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }
}

void main() {
  late HttpServer server;
  late String baseUrl;
  late Directory tempDir;
  late _TempStorage storage;
  late DownloadService service;

  final requests = <Map<String, String>>[];
  final payload = List<int>.generate(120 * 1024, (i) => i % 251);

  setUp(() async {
    requests.clear();
    tempDir = await Directory.systemTemp.createTemp('unduhin_service_test_');
    storage = _TempStorage(tempDir);
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://127.0.0.1:${server.port}';

    server.listen((request) async {
      try {
        // Tanpa ini Dart menahan output di buffer (default 16 KB) sampai
        // respons ditutup, sehingga chunk pertama tidak benar-benar dikirim.
        request.response.bufferOutput = false;
        final path = request.uri.path;
        if (path != '/api/download') {
          request.response.statusCode = 404;
          await request.response.close();
          return;
        }
        requests.add(Map<String, String>.from(request.uri.queryParameters));
        final url = request.uri.queryParameters['url'];
        if (url == 'https://youtu.be/error') {
          request.response.statusCode = 502;
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode({'error': 'Video tidak tersedia.'}));
          await request.response.close();
          return;
        }
        if (url == 'https://youtu.be/slow') {
          request.response.headers.contentLength = 100000;
          request.response.add(List<int>.filled(1024, 7));
          await request.response.flush();
          await Future<void>.delayed(const Duration(seconds: 3));
          request.response.add(List<int>.filled(100000 - 1024, 7));
          await request.response.close();
          return;
        }
        request.response.headers.contentLength = payload.length;
        request.response.headers.contentType = ContentType.binary;
        const chunkSize = 16 * 1024;
        for (var i = 0; i < payload.length; i += chunkSize) {
          final end = math.min(i + chunkSize, payload.length);
          request.response.add(payload.sublist(i, end));
          await request.response.flush();
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
        await request.response.close();
      } catch (_) {
        // Klien membatalkan koneksi (mis. saat test cancel) — abaikan.
      }
    });

    service = DownloadService(dio: Dio(), storage: storage);
  });

  tearDown(() async {
    await server.close(force: true);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('mengunduh file dengan progres dan parameter yang benar', () async {
    final progress = <int>[];
    var lastTotal = -1;

    final partPath = await service.download(
      id: 'task-1',
      baseUrl: baseUrl,
      url: 'https://youtu.be/abc',
      format: 'mp3',
      quality: 'best',
      bitrate: 320,
      onProgress: (received, total) {
        progress.add(received);
        lastTotal = total;
      },
    );

    expect(partPath, endsWith('task-1.part'));
    final file = File(partPath);
    expect(await file.exists(), isTrue);
    expect(await file.length(), payload.length);
    expect(lastTotal, payload.length);
    expect(progress.first, 0);
    expect(progress.last, payload.length);
    expect(progress.length, greaterThan(2));

    expect(requests.single['url'], 'https://youtu.be/abc');
    expect(requests.single['format'], 'mp3');
    expect(requests.single['bitrate'], '320');
    expect(requests.single.containsKey('quality'), isFalse);
  });

  test('format mp4 mengirim parameter quality', () async {
    final partPath = await service.download(
      id: 'task-2',
      baseUrl: baseUrl,
      url: 'https://youtu.be/abc',
      format: 'mp4',
      quality: '720',
      onProgress: (_, _) {},
    );
    expect(await File(partPath).length(), payload.length);
    expect(requests.single['format'], 'mp4');
    expect(requests.single['quality'], '720');
    expect(requests.single.containsKey('bitrate'), isFalse);
  });

  test('error dari server dilempar sebagai ApiException dan file dihapus',
      () async {
    final partPath = await storage.partFilePath('task-3');
    await expectLater(
      service.download(
        id: 'task-3',
        baseUrl: baseUrl,
        url: 'https://youtu.be/error',
        format: 'mp4',
        quality: 'best',
        onProgress: (_, _) {},
      ),
      throwsA(isA<ApiException>()
          .having((e) => e.message, 'message', 'Video tidak tersedia.')
          .having((e) => e.statusCode, 'statusCode', 502)),
    );
    expect(await File(partPath).exists(), isFalse);
  });

  test('membatalkan unduhan melempar DownloadCancelled dan menghapus part',
      () async {
    final started = Completer<void>();
    final partPath = await storage.partFilePath('task-4');

    final future = service.download(
      id: 'task-4',
      baseUrl: baseUrl,
      url: 'https://youtu.be/slow',
      format: 'mp4',
      quality: 'best',
      onProgress: (received, _) {
        if (received > 0 && !started.isCompleted) started.complete();
      },
    );

    await started.future;
    expect(await File(partPath).exists(), isTrue);
    service.cancel('task-4');

    await expectLater(future, throwsA(isA<DownloadCancelled>()));
    expect(await File(partPath).exists(), isFalse);
    expect(service.isDownloading('task-4'), isFalse);
  });

  test('alamat server kosong ditolak sebelum request', () async {
    await expectLater(
      service.download(
        id: 'task-5',
        baseUrl: '   ',
        url: 'https://youtu.be/abc',
        format: 'mp3',
        quality: 'best',
        onProgress: (_, _) {},
      ),
      throwsA(isA<ApiException>()),
    );
    expect(requests, isEmpty);
  });
}
