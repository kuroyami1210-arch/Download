/// Utilitas alamat server.
library;

/// Normalisasi alamat server yang diketik pengguna.
///
/// - Menambahkan `http://` bila skema tidak ditulis.
/// - Membuang spasi dan garis miring di akhir.
/// - Mengembalikan string kosong bila alamat tidak valid.
String normalizeBaseUrl(String input) {
  var value = input.trim();
  if (value.isEmpty) return '';
  if (!RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*://').hasMatch(value)) {
    value = 'http://$value';
  }
  final uri = Uri.tryParse(value);
  if (uri == null || uri.host.isEmpty) return '';
  if (uri.scheme != 'http' && uri.scheme != 'https') return '';
  var path = uri.path;
  while (path.endsWith('/')) {
    path = path.substring(0, path.length - 1);
  }
  final normalized = Uri(
    scheme: uri.scheme,
    userInfo: uri.userInfo.isEmpty ? null : uri.userInfo,
    host: uri.host,
    port: uri.hasPort ? uri.port : null,
    path: path,
  );
  return normalized.toString();
}
