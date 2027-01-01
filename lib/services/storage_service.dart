import 'dart:io';

import 'package:file_saver/file_saver.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/formatters.dart';

/// Abstraksi penyimpanan file agar mudah diuji dan diganti.
abstract class MediaStorage {
  /// Folder aplikasi tempat file hasil unduhan disimpan (untuk dibuka/dibagikan).
  Future<String> downloadsDirectoryPath();

  /// Lokasi file sementara saat proses unduh berlangsung.
  Future<String> partFilePath(String id);

  /// Pindahkan file sementara menjadi file final dengan nama yang aman.
  Future<String> commitFile({
    required String partPath,
    required String fileName,
  });

  /// Salin file ke folder Download publik (Android 10+).
  ///
  /// Mengembalikan label lokasi (mis. `Download/Unduhin/`) atau `null` bila
  /// platform tidak mendukung.
  Future<String?> exportToDownloads({
    required String filePath,
    required String format,
  });

  Future<bool> exists(String path);

  Future<int> fileSize(String path);

  Future<void> deleteFile(String path);
}

/// Implementasi [MediaStorage] di perangkat (Android/iOS).
class DeviceStorage implements MediaStorage {
  static const exportFolderName = 'Unduhin';
  static const appFolderName = 'Unduhin';

  Directory? _cachedDir;

  Future<Directory> _appDownloadsDir() async {
    if (_cachedDir != null && await _cachedDir!.exists()) return _cachedDir!;
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, appFolderName));
    if (!await dir.exists()) await dir.create(recursive: true);
    _cachedDir = dir;
    return dir;
  }

  @override
  Future<String> downloadsDirectoryPath() async =>
      (await _appDownloadsDir()).path;

  @override
  Future<String> partFilePath(String id) async {
    final temp = await getTemporaryDirectory();
    final dir = Directory(p.join(temp.path, 'unduhin_parts'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return p.join(dir.path, '$id.part');
  }

  @override
  Future<String> commitFile({
    required String partPath,
    required String fileName,
  }) async {
    final dir = await _appDownloadsDir();
    final safeName = sanitizeFileName(fileName);
    final extension = p.extension(safeName);
    final baseName = p.basenameWithoutExtension(safeName);

    var target = File(p.join(dir.path, safeName));
    var counter = 1;
    while (await target.exists()) {
      target = File(p.join(dir.path, '$baseName ($counter)$extension'));
      counter++;
    }

    final part = File(partPath);
    try {
      await part.rename(target.path);
    } on FileSystemException {
      // Beberapa perangkat tidak mengizinkan rename lintas partisi.
      await part.copy(target.path);
      await part.delete();
    }
    return target.path;
  }

  @override
  Future<String?> exportToDownloads({
    required String filePath,
    required String format,
  }) async {
    if (!Platform.isAndroid) return null;
    final source = File(filePath);
    if (!await source.exists()) {
      throw const FileSystemException('File sumber tidak ditemukan');
    }
    final extension = format == 'mp3' ? 'mp3' : 'mp4';
    final name = p.basenameWithoutExtension(filePath);
    final result = await FileSaver.instance.saveToDownloads(
      name: name,
      filePath: filePath,
      fileExtension: extension,
      mimeType: format == 'mp3' ? MimeType.mp3 : MimeType.mp4Video,
      subfolder: exportFolderName,
    );
    if (result == null || result.isEmpty) return null;
    return 'Download/$exportFolderName/$name.$extension';
  }

  @override
  Future<bool> exists(String path) => File(path).exists();

  @override
  Future<int> fileSize(String path) async {
    final file = File(path);
    if (!await file.exists()) return 0;
    return file.length();
  }

  @override
  Future<void> deleteFile(String path) async {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }
}
