import 'media_platform.dart';

enum DownloadStatus { preparing, downloading, saving, completed, failed, canceled }

/// Satu unduhan, baik yang sedang berjalan maupun yang sudah selesai.
class DownloadTask {
  const DownloadTask({
    required this.id,
    required this.title,
    required this.uploader,
    required this.sourceUrl,
    required this.platform,
    required this.format,
    required this.quality,
    required this.qualityLabel,
    required this.createdAt,
    this.thumbnail,
    this.bitrate,
    this.status = DownloadStatus.preparing,
    this.receivedBytes = 0,
    this.totalBytes = 0,
    this.speedBytesPerSec = 0,
    this.fileName,
    this.filePath,
    this.exportedPath,
    this.exportFailed = false,
    this.sizeBytes = 0,
    this.error,
    this.completedAt,
  });

  final String id;
  final String title;
  final String uploader;
  final String sourceUrl;
  final MediaPlatform platform;

  /// `mp3` atau `mp4`.
  final String format;

  /// Parameter kualitas untuk server: `best` atau angka tinggi video.
  final String quality;

  /// Label kualitas yang ditampilkan: `320 kbps`, `720p`, `Terbaik`, dll.
  final String qualityLabel;

  /// Bitrate MP3 (128/192/320), hanya dipakai saat format mp3.
  final int? bitrate;

  final DateTime createdAt;
  final String? thumbnail;

  final DownloadStatus status;
  final int receivedBytes;
  final int totalBytes;
  final double speedBytesPerSec;

  final String? fileName;
  final String? filePath;

  /// Lokasi salinan di folder publik, mis. `Download/Unduhin/`.
  final String? exportedPath;
  final bool exportFailed;

  final int sizeBytes;
  final String? error;
  final DateTime? completedAt;

  bool get isActive =>
      status == DownloadStatus.preparing ||
      status == DownloadStatus.downloading ||
      status == DownloadStatus.saving;
  bool get isCompleted => status == DownloadStatus.completed;
  bool get isFailed => status == DownloadStatus.failed;

  double get progress {
    if (status == DownloadStatus.saving || status == DownloadStatus.completed) {
      return 1;
    }
    if (totalBytes <= 0) return 0;
    return (receivedBytes / totalBytes).clamp(0.0, 1.0);
  }

  DownloadTask copyWith({
    DownloadStatus? status,
    int? receivedBytes,
    int? totalBytes,
    double? speedBytesPerSec,
    String? fileName,
    String? filePath,
    String? exportedPath,
    bool? exportFailed,
    int? sizeBytes,
    String? error,
    DateTime? completedAt,
  }) {
    return DownloadTask(
      id: id,
      title: title,
      uploader: uploader,
      sourceUrl: sourceUrl,
      platform: platform,
      format: format,
      quality: quality,
      qualityLabel: qualityLabel,
      bitrate: bitrate,
      createdAt: createdAt,
      thumbnail: thumbnail,
      status: status ?? this.status,
      receivedBytes: receivedBytes ?? this.receivedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      speedBytesPerSec: speedBytesPerSec ?? this.speedBytesPerSec,
      fileName: fileName ?? this.fileName,
      filePath: filePath ?? this.filePath,
      exportedPath: exportedPath ?? this.exportedPath,
      exportFailed: exportFailed ?? this.exportFailed,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      error: error ?? this.error,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  /// Hanya unduhan yang sudah selesai yang disimpan ke riwayat.
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'uploader': uploader,
        'sourceUrl': sourceUrl,
        'platform': platformKey(platform),
        'format': format,
        'quality': quality,
        'qualityLabel': qualityLabel,
        'bitrate': bitrate,
        'createdAt': createdAt.toIso8601String(),
        'thumbnail': thumbnail,
        'status': status.name,
        'fileName': fileName,
        'filePath': filePath,
        'exportedPath': exportedPath,
        'exportFailed': exportFailed,
        'sizeBytes': sizeBytes,
        'completedAt': completedAt?.toIso8601String(),
      };

  factory DownloadTask.fromJson(Map<String, dynamic> json) {
    return DownloadTask(
      id: '${json['id']}',
      title: '${json['title'] ?? 'Media tanpa judul'}',
      uploader: '${json['uploader'] ?? ''}',
      sourceUrl: '${json['sourceUrl'] ?? ''}',
      platform: platformFromKey(json['platform'] as String?),
      format: json['format'] == 'mp3' ? 'mp3' : 'mp4',
      quality: '${json['quality'] ?? 'best'}',
      qualityLabel: '${json['qualityLabel'] ?? ''}',
      bitrate: (json['bitrate'] as num?)?.toInt(),
      createdAt:
          DateTime.tryParse('${json['createdAt']}') ?? DateTime.now(),
      thumbnail: json['thumbnail'] as String?,
      status: DownloadStatus.completed,
      fileName: json['fileName'] as String?,
      filePath: json['filePath'] as String?,
      exportedPath: json['exportedPath'] as String?,
      exportFailed: json['exportFailed'] == true,
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      completedAt: DateTime.tryParse('${json['completedAt']}'),
    );
  }
}
