/// Platform sumber media yang didukung.
enum MediaPlatform { youtube, tiktok, instagram, unknown }

/// Mendeteksi platform dari sebuah link (atau teks yang berisi link).
MediaPlatform detectPlatformFromUrl(String raw) {
  final uri = Uri.tryParse(extractUrlFromText(raw) ?? raw.trim());
  final host = (uri?.host ?? '').toLowerCase();
  if (host.isEmpty) return MediaPlatform.unknown;
  if (_matches(host, 'youtube.com') ||
      _matches(host, 'youtu.be') ||
      _matches(host, 'youtube-nocookie.com')) {
    return MediaPlatform.youtube;
  }
  if (_matches(host, 'tiktok.com')) return MediaPlatform.tiktok;
  if (_matches(host, 'instagram.com') || _matches(host, 'instagr.am')) {
    return MediaPlatform.instagram;
  }
  return MediaPlatform.unknown;
}

/// Mengubah kunci platform dari server menjadi [MediaPlatform].
MediaPlatform platformFromKey(String? key) {
  switch ((key ?? '').toLowerCase()) {
    case 'youtube':
      return MediaPlatform.youtube;
    case 'tiktok':
      return MediaPlatform.tiktok;
    case 'instagram':
      return MediaPlatform.instagram;
    default:
      return MediaPlatform.unknown;
  }
}

String platformKey(MediaPlatform platform) => platform.name;

bool _matches(String host, String domain) =>
    host == domain || host.endsWith('.$domain');

/// Mengambil link pertama dari teks yang ditempel pengguna.
///
/// Teks dari tombol "Bagikan" TikTok/Instagram biasanya berisi kalimat
/// ditambah link, jadi kita ekstrak bagian URL-nya saja.
String? extractUrlFromText(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  final match = RegExp(r'https?://[^\s<>"]+', caseSensitive: false)
      .firstMatch(text);
  if (match == null) return null;
  var url = match.group(0)!;
  // Buang tanda baca yang sering menempel di akhir kalimat.
  while (url.isNotEmpty && '.,;:!?)]}'.contains(url[url.length - 1])) {
    url = url.substring(0, url.length - 1);
  }
  return url.isEmpty ? null : url;
}

/// Apakah link berasal dari platform yang didukung aplikasi.
bool isSupportedUrl(String raw) =>
    detectPlatformFromUrl(raw) != MediaPlatform.unknown;
