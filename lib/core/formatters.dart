/// Helper format tampilan (bahasa Indonesia, tanpa dependensi tambahan).
library;

const _bulanSingkat = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

/// `19` -> `0:19`, `225` -> `3:45`, `3723` -> `1:02:03`.
String formatDuration(int totalSeconds) {
  if (totalSeconds <= 0) return '0:00';
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  String two(int value) => value.toString().padLeft(2, '0');
  if (hours > 0) return '$hours:${two(minutes)}:${two(seconds)}';
  return '$minutes:${two(seconds)}';
}

/// `1536000` -> `1,5 MB`.
String formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  if (unit == 0) return '${value.round()} B';
  final text = value >= 100
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1).replaceAll('.', ',');
  return '$text ${units[unit]}';
}

/// `1536000` -> `1,5 MB/s`.
String formatSpeed(double bytesPerSecond) {
  if (bytesPerSecond <= 0) return '';
  return '${formatBytes(bytesPerSecond.round())}/s';
}

/// Waktu relatif sederhana: "Baru saja", "5 menit lalu", "12 Des 2026".
String formatRelativeTime(DateTime time, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final diff = current.difference(time);
  if (diff.isNegative || diff.inSeconds < 45) return 'Baru saja';
  if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
  if (diff.inHours < 24) return '${diff.inHours} jam lalu';
  if (diff.inDays == 1) return 'Kemarin';
  if (diff.inDays < 7) return '${diff.inDays} hari lalu';
  return '${time.day} ${_bulanSingkat[time.month - 1]} ${time.year}';
}

/// Membersihkan judul agar aman dipakai sebagai nama file.
String sanitizeFileName(String input, {String fallback = 'unduhin'}) {
  var name = input
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  // Titik dan spasi di awal/akhir bisa bermasalah di beberapa sistem file.
  name = name.replaceAll(RegExp(r'^[.\s]+|[.\s]+$'), '');
  if (name.length > 100) {
    name = name.substring(0, 100).trim();
  }
  return name.isEmpty ? fallback : name;
}
