import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../core/url_utils.dart';
import 'api_client.dart';
import 'storage_service.dart';

/// Dilempar saat unduhan dibatalkan oleh pengguna.
class DownloadCancelled implements Exception {
  const DownloadCancelled();
}

typedef DownloadProgressCallback = void Function(int received, int total);

/// Mengunduh file dari backend sambil melaporkan progres dan mendukung batal.
class DownloadService {
  DownloadService({Dio? dio, required this.storage}) : dio = dio ?? Dio();

  final Dio dio;
  final MediaStorage storage;
  final Map<String, CancelToken> _tokens = {};

  Future<String> download({
    required String id,
    required String baseUrl,
    required String url,
    required String format,
    required String quality,
    int? bitrate,
    required DownloadProgressCallback onProgress,
  }) async {
    final base = normalizeBaseUrl(baseUrl);
    if (base.isEmpty) {
      throw const ApiException(
        'Alamat server belum diatur. Buka Pengaturan untuk mengisinya.',
      );
    }

    final query = <String, String>{'url': url, 'format': format};
    if (format == 'mp3') {
      query['bitrate'] = '${bitrate ?? 320}';
    } else {
      query['quality'] = quality;
    }
    final uri = Uri.parse('$base/api/download').replace(queryParameters: query);

    final token = CancelToken();
    _tokens[id] = token;
    final partPath = await storage.partFilePath(id);
    final partFile = File(partPath);
    IOSink? sink;

    try {
      final response = await dio.get<ResponseBody>(
        uri.toString(),
        options: Options(
          responseType: ResponseType.stream,
          // Server bisa butuh waktu lama untuk mengunduh & mengonversi dulu.
          receiveTimeout: const Duration(minutes: 15),
          validateStatus: (_) => true,
          headers: {'Accept': '*/*'},
        ),
        cancelToken: token,
      );
      final body = response.data;
      if (body == null) {
        throw const ApiException('Respon server kosong.');
      }

      final status = response.statusCode ?? 0;
      if (status < 200 || status >= 300) {
        final text = await _readErrorBody(body.stream);
        if (token.isCancelled) throw const DownloadCancelled();
        throw ApiException(
          errorMessageFromBody(text) ??
              'Gagal mengunduh dari server (kode $status).',
          statusCode: status,
        );
      }

      final rawLength = response.headers.value(Headers.contentLengthHeader);
      final total = int.tryParse(rawLength ?? '') ?? -1;

      await partFile.parent.create(recursive: true);
      sink = partFile.openWrite();
      var received = 0;
      onProgress(0, total);

      // Baca stream secara manual agar pembatalan langsung bekerja, tanpa
      // bergantung pada apakah adapter Dio berhasil meng-abort koneksi.
      final finished = Completer<void>();
      Object? streamError;
      StackTrace? streamStack;
      late final StreamSubscription<Uint8List> subscription;
      subscription = body.stream.listen(
        (chunk) {
          if (token.isCancelled) return;
          sink!.add(chunk);
          received += chunk.length;
          onProgress(received, total);
        },
        onError: (Object error, StackTrace stackTrace) {
          streamError = error;
          streamStack = stackTrace;
          if (!finished.isCompleted) finished.complete();
        },
        onDone: () {
          if (!finished.isCompleted) finished.complete();
        },
        cancelOnError: true,
      );

      unawaited(token.whenCancel.then((_) async {
        if (!finished.isCompleted) finished.complete();
        try {
          await subscription.cancel();
        } catch (_) {
          // abaikan error saat membatalkan langganan stream
        }
      }));

      await finished.future;
      if (token.isCancelled) throw const DownloadCancelled();
      if (streamError != null) {
        Error.throwWithStackTrace(
          streamError!,
          streamStack ?? StackTrace.current,
        );
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (received == 0) {
        throw const ApiException('File yang diterima dari server kosong.');
      }
      return partPath;
    } on DownloadCancelled {
      await _closeQuietly(sink);
      await _deleteQuietly(partFile);
      rethrow;
    } on ApiException {
      await _closeQuietly(sink);
      await _deleteQuietly(partFile);
      rethrow;
    } on DioException catch (error) {
      await _closeQuietly(sink);
      await _deleteQuietly(partFile);
      if (token.isCancelled ||
          CancelToken.isCancel(error) ||
          error.type == DioExceptionType.cancel) {
        throw const DownloadCancelled();
      }
      throw ApiException(friendlyDioMessage(error, base));
    } catch (_) {
      await _closeQuietly(sink);
      await _deleteQuietly(partFile);
      rethrow;
    } finally {
      _tokens.remove(id);
    }
  }

  /// Batalkan unduhan yang sedang berjalan.
  void cancel(String id) {
    final token = _tokens[id];
    if (token != null && !token.isCancelled) {
      token.cancel('Dibatalkan pengguna');
    }
  }

  bool isDownloading(String id) => _tokens.containsKey(id);

  Future<String> _readErrorBody(Stream<Uint8List> stream) async {
    final bytes = BytesBuilder(copy: false);
    try {
      await for (final chunk in stream) {
        bytes.add(chunk);
        if (bytes.length > 64 * 1024) break;
      }
    } catch (_) {
      // Abaikan error saat membaca body error.
    }
    return utf8.decode(bytes.takeBytes(), allowMalformed: true);
  }

  Future<void> _closeQuietly(IOSink? sink) async {
    if (sink == null) return;
    try {
      await sink.close();
    } catch (_) {
      // abaikan
    }
  }

  Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {
      // abaikan
    }
  }
}
