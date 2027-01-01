import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unduhin/app.dart';
import 'package:unduhin/models/media_info.dart';
import 'package:unduhin/models/media_platform.dart';
import 'package:unduhin/services/api_client.dart';
import 'package:unduhin/services/history_store.dart';
import 'package:unduhin/state/app_navigator.dart';
import 'package:unduhin/state/download_controller.dart';
import 'package:unduhin/state/settings_controller.dart';

import 'support/fakes.dart';

const _mediaInfo = MediaInfo(
  id: 'abc',
  title: 'Lagu Contoh',
  uploader: 'Kreator Contoh',
  durationSeconds: 125,
  webpageUrl: 'https://youtu.be/abc',
  platform: MediaPlatform.youtube,
  qualities: [1080, 720, 360],
);

late FakeApiClient api;
late FakeStorage storage;
late FakeDownloadService downloader;
late SettingsController settings;
late DownloadController controller;
late AppNavigator navigator;

Future<void> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 4800);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  settings = SettingsController(prefs);
  api = FakeApiClient();
  storage = FakeStorage();
  downloader = FakeDownloadService(storage);
  controller = DownloadController(
    api: api,
    downloader: downloader,
    storage: storage,
    history: HistoryStore(),
    settings: settings,
  );
  await controller.init();
  navigator = AppNavigator();

  await tester.pumpWidget(
    UnduhinApp(
      settings: settings,
      controller: controller,
      navigator: navigator,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('halaman utama menampilkan input link dan status server',
      (tester) async {
    await pumpApp(tester);

    expect(find.text('Unduhin'), findsOneWidget);
    expect(find.text('Mau unduh apa hari ini?'), findsOneWidget);
    expect(find.text('Cek Media'), findsOneWidget);
    expect(find.text('YouTube'), findsOneWidget);
    expect(find.text('TikTok'), findsOneWidget);
    expect(find.text('Instagram'), findsOneWidget);
    expect(find.text('Cara pakai'), findsOneWidget);
    expect(find.text('Terhubung'), findsOneWidget);
    expect(api.healthCalls, 1);
  });

  testWidgets('menampilkan banner bila server tidak tersambung',
      (tester) async {
    await pumpApp(tester);
    // Pump ulang dengan server yang error.
    api.healthError = const ApiException('Koneksi ditolak');
    await controller.checkServer();
    await tester.pump();

    expect(find.text('Server belum tersambung'), findsOneWidget);
    expect(find.text('Offline'), findsOneWidget);

    await tester.tap(find.text('Atur'));
    await tester.pumpAndSettle();
    expect(find.text('Alamat server'), findsOneWidget);
  });

  testWidgets('cek media menampilkan error lalu bisa dicoba lagi',
      (tester) async {
    await pumpApp(tester);
    api.infoError = const ApiException('Video tidak tersedia.');

    await tester.enterText(
      find.byType(TextField).first,
      'https://www.youtube.com/watch?v=abc',
    );
    await tester.pump();
    await tester.tap(find.text('Cek Media'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Tidak bisa memeriksa media'), findsOneWidget);
    expect(find.text('Video tidak tersedia.'), findsOneWidget);

    api.infoError = null;
    api.infoResult = _mediaInfo;
    await tester.tap(find.text('Coba lagi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Lagu Contoh'), findsOneWidget);
    expect(find.text('Kreator Contoh'), findsOneWidget);
    expect(find.text('1080p'), findsOneWidget);
    expect(find.text('Unduh MP4 • Terbaik'), findsOneWidget);
  });

  testWidgets('link tidak didukung ditolak tanpa memanggil server',
      (tester) async {
    await pumpApp(tester);

    await tester.enterText(find.byType(TextField).first, 'https://vimeo.com/1');
    await tester.pump();
    await tester.tap(find.text('Cek Media'));
    await tester.pump();

    expect(find.textContaining('Link tidak didukung'), findsOneWidget);
    expect(api.infoCalls, 0);
  });

  testWidgets('alur lengkap: cek, pilih MP3, unduh, dan selesai',
      (tester) async {
    await pumpApp(tester);
    api.infoResult = _mediaInfo;

    await tester.enterText(
      find.byType(TextField).first,
      'Cek video ini https://www.youtube.com/watch?v=abc',
    );
    await tester.pump();
    await tester.tap(find.text('Cek Media'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Lagu Contoh'), findsOneWidget);
    expect(find.text('2:05'), findsOneWidget);
    expect(find.text('MP3'), findsOneWidget);
    expect(find.text('MP4'), findsOneWidget);

    // Pindah ke format MP3 dan pilih 128 kbps.
    await tester.tap(find.text('MP3'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Kualitas audio'), findsOneWidget);
    expect(find.text('Unduh MP3 • 320 kbps'), findsOneWidget);

    await tester.tap(find.text('128 kbps'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Unduh MP3 • 128 kbps'), findsOneWidget);

    await tester.tap(find.text('Unduh MP3 • 128 kbps'));
    await tester.pump();

    expect(downloader.downloadCalls, 1);
    expect(downloader.lastFormat, 'mp3');
    expect(downloader.lastBitrate, 128);
    expect(downloader.lastUrl, 'https://www.youtube.com/watch?v=abc');
    expect(navigator.index, 1);

    // Tab riwayat menampilkan unduhan yang sedang berjalan.
    expect(find.text('Sedang berjalan'), findsOneWidget);
    expect(find.text('Menyiapkan file di server…'), findsOneWidget);

    downloader.reportProgress(512, 1024);
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.textContaining('50%'), findsOneWidget);

    storage.files['/fake/parts/part.part'] = 1024;
    downloader.completeDownload(partPath: '/fake/parts/part.part');
    await tester.pump();
    await tester.pumpAndSettle(const Duration(milliseconds: 50));

    expect(find.text('Sedang berjalan'), findsNothing);
    expect(find.text('Selesai'), findsOneWidget);
    expect(find.text('Lagu Contoh'), findsOneWidget);
    expect(find.text('Buka'), findsOneWidget);
    expect(find.text('Bagikan'), findsOneWidget);
    expect(find.text('Download/Unduhin/Lagu Contoh.mp3'), findsOneWidget);
    expect(controller.completedTasks, hasLength(1));
  });

  testWidgets('riwayat kosong menampilkan ajakan mulai', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('Riwayat'));
    await tester.pumpAndSettle();

    expect(find.text('Belum ada unduhan'), findsOneWidget);
    await tester.tap(find.text('Mulai unduh'));
    await tester.pumpAndSettle();
    expect(find.text('Mau unduh apa hari ini?'), findsOneWidget);
  });

  testWidgets('pengaturan menyimpan alamat server dan tes koneksi',
      (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byIcon(Icons.tune_rounded).last);
    await tester.pumpAndSettle();

    expect(find.text('Alamat server'), findsOneWidget);
    final field = find.byType(TextField);
    expect(field, findsOneWidget);

    await tester.enterText(field, '192.168.1.20:8000/');
    await tester.tap(find.text('Simpan & Tes Koneksi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(settings.serverUrl, 'http://192.168.1.20:8000');
    expect(api.healthCalls, greaterThanOrEqualTo(2));
    expect(find.textContaining('Terhubung • yt-dlp'), findsOneWidget);

    // Ganti tema ke gelap.
    await tester.tap(find.text('Gelap'));
    await tester.pumpAndSettle();
    expect(settings.themeMode, ThemeMode.dark);
    final context = tester.element(find.text('Alamat server'));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(find.text('Salin otomatis ke folder Download'), findsOneWidget);
  });
}
