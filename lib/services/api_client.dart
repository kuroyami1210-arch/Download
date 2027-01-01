import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import '../core/url_utils.dart';
import '../models/media_info.dart';
import '../models/server_status.dart';

/// Kesalahan yang ramah pengguna untuk ditampilkan di UI.
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Klien untuk endpoint JSON backend Unduhin.
class ApiClient {
  ApiClient({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 10),
                sendTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 60),
                headers: {'Accept': 'application/json'},
              ),
            );

  final Dio _dio;

  /// Cek apakah server hidup dan ffmpeg tersedia.
  Future<ServerStatus> health(String baseUrl) async {
    final base = normalizeBaseUrl(baseUrl);
    if (base.isEmpty) {
      throw const ApiException(
        'Alamat server belum diatur. Buka Pengaturan untuk mengisinya.',
      );
    }
    try {
      final response = await _dio.get<dynamic>(
        '$base/api/health',
        options: Options(receiveTimeout: const Duration(seconds: 15)),
      );
      final data = response.data;
      if (data is Map) {
        return ServerStatus.fromJson(Map<String, dynamic>.from(data));
      }
      throw const ApiException('Respon server tidak dikenali.');
    } on DioException catch (error) {
      throw ApiException(friendlyDioMessage(error, base));
    }
  }

  /// Ambil metadata media (judul, thumbnail, kualitas) dari link.
  Future<MediaInfo> fetchInfo(String baseUrl, String url) async {
    final base = normalizeBaseUrl(baseUrl);
    if (base.isEmpty) {
      throw const ApiException(
        'Alamat server belum diatur. Buka Pengaturan untuk mengisinya.',
      );
    }
    try {
      final response = await _dio.get<dynamic>(
        '$base/api/info',
        queryParameters: {'url': url},
        // Ekstraksi metadata bisa memakan waktu belasan detik.
        options: Options(receiveTimeout: const Duration(seconds: 75)),
      );
      final data = response.data;
      if (data is Map) {
        return MediaInfo.fromJson(Map<String, dynamic>.from(data));
      }
      throw const ApiException('Respon server tidak dikenali.');
    } on DioException catch (error) {
      throw ApiException(friendlyDioMessage(error, base));
    }
  }

  void close() => _dio.close();
}

/// Pesan error yang ramah untuk [DioException].
String friendlyDioMessage(DioException error, String baseUrl) {
  switch (error.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.transformTimeout:
      return 'Waktu koneksi habis. Pastikan server berjalan dan alamat server benar.';
    case DioExceptionType.connectionError:
      return _cannotConnectMessage(baseUrl);
    case DioExceptionType.badResponse:
      final status = error.response?.statusCode;
      final message = errorMessageFromBody(error.response?.data);
      return message ?? 'Server mengembalikan kesalahan (kode $status).';
    case DioExceptionType.cancel:
      return 'Permintaan dibatalkan.';
    case DioExceptionType.badCertificate:
      return 'Sertifikat server tidak valid.';
    case DioExceptionType.unknown:
      if (error.error is SocketException) return _cannotConnectMessage(baseUrl);
      final message = errorMessageFromBody(error.response?.data);
      return message ?? 'Terjadi kesalahan saat menghubungi server.';
  }
}

String _cannotConnectMessage(String baseUrl) =>
    'Tidak dapat terhubung ke server ($baseUrl). Pastikan server berjalan dan '
    'perangkat berada di jaringan yang sama.';

/// Mengambil pesan `{"error": "..."}` dari body respon, bila ada.
String? errorMessageFromBody(dynamic body) {
  if (body is Map && body['error'] != null) {
    final message = '${body['error']}'.trim();
    if (message.isNotEmpty) return message;
  }
  if (body is String) {
    final text = body.trim();
    if (text.isEmpty) return null;
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map && decoded['error'] != null) {
        final message = '${decoded['error']}'.trim();
        if (message.isNotEmpty) return message;
      }
    } catch (_) {
      // Bukan JSON — abaikan.
    }
    if (!text.startsWith('<') && text.length <= 300) return text;
  }
  return null;
}
