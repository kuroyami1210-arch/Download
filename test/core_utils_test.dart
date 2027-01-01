import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unduhin/core/formatters.dart';
import 'package:unduhin/core/url_utils.dart';
import 'package:unduhin/models/download_task.dart';
import 'package:unduhin/models/media_info.dart';
import 'package:unduhin/models/media_platform.dart';
import 'package:unduhin/state/settings_controller.dart';

void main() {
  group('URL media', () {
    test('mengambil link dari teks bagikan TikTok', () {
      const text =
          'Cek video lucu ini! https://vt.tiktok.com/ZSabc123/ #fyp #lucu';
      expect(extractUrlFromText(text), 'https://vt.tiktok.com/ZSabc123/');
    });

    test('membuang tanda baca di akhir link', () {
      expect(
        extractUrlFromText('Lihat ini: https://youtu.be/abc123.'),
        'https://youtu.be/abc123',
      );
      expect(
        extractUrlFromText('(https://www.instagram.com/reel/xyz/)'),
        'https://www.instagram.com/reel/xyz/',
      );
    });

    test('mengembalikan null bila tidak ada link', () {
      expect(extractUrlFromText('tidak ada link di sini'), isNull);
      expect(extractUrlFromText('   '), isNull);
    });

    test('mendeteksi platform dari link', () {
      expect(
        detectPlatformFromUrl('https://www.youtube.com/watch?v=jNQXAC9IVRw'),
        MediaPlatform.youtube,
      );
      expect(detectPlatformFromUrl('https://youtu.be/jNQXAC9IVRw'),
          MediaPlatform.youtube);
      expect(
        detectPlatformFromUrl('https://music.youtube.com/watch?v=abc'),
        MediaPlatform.youtube,
      );
      expect(detectPlatformFromUrl('https://www.tiktok.com/@user/video/123'),
          MediaPlatform.tiktok);
      expect(detectPlatformFromUrl('https://vt.tiktok.com/ZSabc/'),
          MediaPlatform.tiktok);
      expect(
        detectPlatformFromUrl('https://www.instagram.com/reel/abc/'),
        MediaPlatform.instagram,
      );
      expect(
        detectPlatformFromUrl('https://www.instagram.com/p/abc/'),
        MediaPlatform.instagram,
      );
      expect(
        detectPlatformFromUrl('https://vimeo.com/12345'),
        MediaPlatform.unknown,
      );
      expect(detectPlatformFromUrl('bukan link'), MediaPlatform.unknown);
    });

    test('ekstrak link dari teks bagikan YouTube', () {
      const text = 'Tonton ini https://youtu.be/abc?t=10 ya!';
      expect(detectPlatformFromUrl(text), MediaPlatform.youtube);
      expect(extractUrlFromText(text), 'https://youtu.be/abc?t=10');
    });
  });

  group('normalizeBaseUrl', () {
    test('menambahkan http dan membuang garis miring akhir', () {
      expect(normalizeBaseUrl('192.168.1.5:8000/'),
          'http://192.168.1.5:8000');
      expect(normalizeBaseUrl('http://10.0.2.2:8000///'),
          'http://10.0.2.2:8000');
      expect(normalizeBaseUrl('  https://media.example.com/sub/  '),
          'https://media.example.com/sub');
    });

    test('mengembalikan string kosong untuk alamat tidak valid', () {
      expect(normalizeBaseUrl(''), '');
      expect(normalizeBaseUrl('   '), '');
      expect(normalizeBaseUrl('ftp://contoh.com'), '');
      expect(normalizeBaseUrl('http://'), '');
      expect(normalizeBaseUrl(':://'), '');
    });
  });

  group('Formatter', () {
    test('formatDuration', () {
      expect(formatDuration(0), '0:00');
      expect(formatDuration(19), '0:19');
      expect(formatDuration(225), '3:45');
      expect(formatDuration(3723), '1:02:03');
    });

    test('formatBytes dan formatSpeed', () {
      expect(formatBytes(0), '0 B');
      expect(formatBytes(512), '512 B');
      expect(formatBytes(1536), '1,5 KB');
      expect(formatBytes(1572864), '1,5 MB');
      expect(formatBytes(5 * 1024 * 1024), '5,0 MB');
      expect(formatBytes(120 * 1024 * 1024), '120 MB');
      expect(formatSpeed(0), '');
      expect(formatSpeed(1536000), '1,5 MB/s');
    });

    test('formatRelativeTime', () {
      final now = DateTime(2026, 12, 20, 12, 0);
      expect(formatRelativeTime(now.subtract(const Duration(seconds: 10)),
          now: now), 'Baru saja');
      expect(formatRelativeTime(now.subtract(const Duration(minutes: 5)),
          now: now), '5 menit lalu');
      expect(formatRelativeTime(now.subtract(const Duration(hours: 3)),
          now: now), '3 jam lalu');
      expect(formatRelativeTime(now.subtract(const Duration(days: 1)),
          now: now), 'Kemarin');
      expect(formatRelativeTime(now.subtract(const Duration(days: 3)),
          now: now), '3 hari lalu');
      expect(formatRelativeTime(DateTime(2026, 11, 5), now: now),
          '5 Nov 2026');
    });

    test('sanitizeFileName', () {
      expect(sanitizeFileName('Judul: Video / Seru?*'), 'Judul Video Seru');
      expect(sanitizeFileName('  ...  '), 'unduhin');
      expect(sanitizeFileName(''), 'unduhin');
      expect(sanitizeFileName('a' * 150).length, 100);
      expect(sanitizeFileName('Lagu (Remix) [2026]'), 'Lagu (Remix) [2026]');
    });
  });

  group('Model', () {
    test('MediaInfo.fromJson membaca data server', () {
      final info = MediaInfo.fromJson({
        'id': 'abc',
        'title': 'Judul',
        'uploader': 'Kreator',
        'duration': 125,
        'thumbnail': 'https://example.com/t.jpg',
        'webpage_url': 'https://youtu.be/abc',
        'platform': 'youtube',
        'qualities': [1080, '720', 480],
        'formats': ['mp3', 'mp4'],
      });
      expect(info.platform, MediaPlatform.youtube);
      expect(info.durationSeconds, 125);
      expect(info.qualities, [1080, 720, 480]);
      expect(info.thumbnail, 'https://example.com/t.jpg');
    });

    test('DownloadTask roundtrip JSON', () {
      final task = DownloadTask(
        id: '1',
        title: 'Judul',
        uploader: 'Kreator',
        sourceUrl: 'https://youtu.be/abc',
        platform: MediaPlatform.tiktok,
        format: 'mp3',
        quality: 'best',
        qualityLabel: '320 kbps',
        bitrate: 320,
        createdAt: DateTime(2026, 1, 2, 3, 4, 5),
        status: DownloadStatus.completed,
        fileName: 'Judul.mp3',
        filePath: '/data/Unduhin/Judul.mp3',
        exportedPath: 'Download/Unduhin/Judul.mp3',
        sizeBytes: 123456,
        completedAt: DateTime(2026, 1, 2, 3, 5, 5),
      );
      final restored = DownloadTask.fromJson(task.toJson());
      expect(restored.id, '1');
      expect(restored.platform, MediaPlatform.tiktok);
      expect(restored.format, 'mp3');
      expect(restored.qualityLabel, '320 kbps');
      expect(restored.bitrate, 320);
      expect(restored.exportedPath, 'Download/Unduhin/Judul.mp3');
      expect(restored.sizeBytes, 123456);
      expect(restored.isCompleted, isTrue);
      expect(restored.completedAt, DateTime(2026, 1, 2, 3, 5, 5));
    });
  });

  group('SettingsController', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('memakai nilai default lalu menyimpan perubahan', () async {
      final prefs = await SharedPreferences.getInstance();
      final settings = SettingsController(prefs);
      expect(settings.serverUrl, SettingsController.defaultServerUrl);
      expect(settings.autoExport, isTrue);

      var notified = 0;
      settings.addListener(() => notified++);

      final saved = await settings.setServerUrl('192.168.1.9:8000/');
      expect(saved, 'http://192.168.1.9:8000');
      expect(settings.serverUrl, 'http://192.168.1.9:8000');
      expect(notified, 1);

      expect(await settings.setServerUrl('   '), '');
      expect(settings.serverUrl, 'http://192.168.1.9:8000');

      await settings.setAutoExport(false);
      expect(settings.autoExport, isFalse);
      expect(settings.themeMode, ThemeMode.system);
      await settings.setThemeMode(ThemeMode.dark);
      expect(settings.themeMode, ThemeMode.dark);
      expect(notified, 3);

      // Nilai tersimpan dan terbaca oleh instance baru.
      final reloaded = SettingsController(prefs);
      expect(reloaded.serverUrl, 'http://192.168.1.9:8000');
      expect(reloaded.autoExport, isFalse);
      expect(reloaded.themeMode, ThemeMode.dark);
    });
  });
}
