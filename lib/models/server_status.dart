/// Status server unduhan dari endpoint `/api/health`.
class ServerStatus {
  const ServerStatus({
    required this.version,
    required this.ytDlpVersion,
    required this.ffmpegAvailable,
  });

  final String version;
  final String? ytDlpVersion;
  final bool ffmpegAvailable;

  factory ServerStatus.fromJson(Map<String, dynamic> json) {
    return ServerStatus(
      version: '${json['version'] ?? '-'}',
      ytDlpVersion: json['yt_dlp'] as String?,
      ffmpegAvailable: json['ffmpeg'] == true,
    );
  }
}
