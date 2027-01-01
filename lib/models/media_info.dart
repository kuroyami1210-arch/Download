import 'media_platform.dart';

/// Informasi media hasil pemeriksaan link di server.
class MediaInfo {
  const MediaInfo({
    required this.id,
    required this.title,
    required this.uploader,
    required this.durationSeconds,
    required this.webpageUrl,
    required this.platform,
    required this.qualities,
    this.thumbnail,
  });

  final String id;
  final String title;
  final String uploader;
  final int durationSeconds;
  final String webpageUrl;
  final MediaPlatform platform;
  final String? thumbnail;

  /// Daftar resolusi video (tinggi dalam piksel) yang bisa dipilih.
  ///
  /// Kosong berarti konten hanya punya satu versi (mis. TikTok/Instagram);
  /// aplikasi cukup menampilkan pilihan "Terbaik".
  final List<int> qualities;

  factory MediaInfo.fromJson(Map<String, dynamic> json) {
    final rawQualities = json['qualities'];
    final qualities = <int>[];
    if (rawQualities is List) {
      for (final value in rawQualities) {
        final parsed = value is int ? value : int.tryParse('$value');
        if (parsed != null && parsed > 0) qualities.add(parsed);
      }
    }
    final duration = json['duration'];
    return MediaInfo(
      id: '${json['id'] ?? ''}',
      title: '${json['title'] ?? 'Media tanpa judul'}',
      uploader: '${json['uploader'] ?? ''}',
      durationSeconds: duration is int
          ? duration
          : int.tryParse('${duration ?? ''}') ?? 0,
      webpageUrl: '${json['webpage_url'] ?? ''}',
      platform: platformFromKey(json['platform'] as String?),
      thumbnail: (json['thumbnail'] as String?)?.trim().isEmpty ?? true
          ? null
          : (json['thumbnail'] as String).trim(),
      qualities: qualities,
    );
  }
}
