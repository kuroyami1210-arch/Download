# Unduhin

Aplikasi Flutter (Android & iOS) untuk mengunduh video YouTube, TikTok, dan Instagram
menjadi **MP3** (128/192/320 kbps) atau **MP4** (Terbaik / 2160p / 1440p / 1080p / 720p / 480p / 360p / 240p sesuai sumber).

Aplikasi ini adalah klien mobile; proses pengambilan dan konversi media dikerjakan oleh
server FastAPI kecil di folder [`server/`](server/) yang berjalan di komputer kamu
(memakai `yt-dlp` + `ffmpeg`). Untuk penggunaan pribadi.

## Fitur

- Tempel link (atau tempel teks bagikan yang berisi link) → deteksi otomatis YouTube / TikTok / Instagram.
- Pratinjau media: thumbnail, judul, pembuat, dan durasi.
- Pilih format **MP3** atau **MP4** beserta kualitasnya, lalu unduh dengan progres, kecepatan, dan tombol batal.
- Riwayat unduhan (aktif, gagal dengan tombol coba lagi, selesai).
- File tersimpan di folder aplikasi, bisa dibuka & dibagikan. Di Android, hasil otomatis disalin ke `Download/Unduhin`.
- Pengaturan: alamat server + tes koneksi, tema (Sistem / Terang / Gelap), salin otomatis ke Download.
- UI berbahasa Indonesia.

## Struktur proyek

```
lib/
  main.dart, app.dart          # inisialisasi & root widget
  core/                        # tema, formatter, utilitas URL
  models/                      # MediaInfo, DownloadTask, MediaPlatform, ServerStatus
  services/                    # ApiClient, DownloadService, StorageService, HistoryStore
  state/                       # SettingsController, DownloadController, AppNavigator
  screens/                     # DownloadScreen, LibraryScreen, SettingsScreen, HomeShell
  widgets/                     # AppCard, GradientButton, PlatformBadge, FormatBadge
  ui/                          # ikon & warna platform/format
server/
  app.py                       # backend FastAPI (yt-dlp + ffmpeg)
  requirements.txt
  README.md                    # panduan server lebih lengkap
test/                          # unit test, test layanan, dan widget test
```

## 1. Menjalankan server

Prasyarat: Python 3.10+ dan koneksi internet. `ffmpeg` tidak wajib karena server memakai
binary bawaan paket `imageio-ffmpeg` bila `ffmpeg` tidak ada di PATH.

**Windows (PowerShell):**

```powershell
cd server
python -m venv .venv
.\.venv\Scripts\pip install -r requirements.txt
.\.venv\Scripts\uvicorn app:app --host 0.0.0.0 --port 8000
```

**macOS / Linux:**

```bash
cd server
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
.venv/bin/uvicorn app:app --host 0.0.0.0 --port 8000
```

Cek server di browser/terminal: `http://127.0.0.1:8000/api/health` →
`{"status":"ok","version":"1.0.0","yt_dlp":"...","ffmpeg":true}`.

> Server sengaja tidak punya autentikasi. Jalankan hanya di jaringan lokal/komputer sendiri
> dan jangan buka port 8000 ke internet publik. Jika Windows Firewall bertanya, izinkan akses
> untuk jaringan privat agar HP bisa terhubung.

Detail lain (variabel lingkungan `YTDLP_COOKIES_FILE` dan `FFMPEG_BINARY`, cookies untuk
konten yang butuh login, dsb.) ada di [`server/README.md`](server/README.md).

## 2. Menjalankan aplikasi

Prasyarat: Flutter 3.50+ (Dart 3.14+), Android SDK/emulator untuk Android, atau Xcode untuk iOS.

```powershell
flutter pub get
flutter run
```

Lalu buka tab **Pengaturan** di aplikasi dan isi **Alamat server**:

| Perangkat | Alamat server |
| --- | --- |
| Emulator Android | `http://10.0.2.2:8000` (nilai bawaan) |
| Simulator iOS | `http://127.0.0.1:8000` |
| HP fisik (Android/iOS) | `http://IP-LAN-KOMPUTER:8000`, mis. `http://192.168.1.10:8000` — HP dan komputer harus di Wi-Fi yang sama |

Tekan **Simpan & Tes Koneksi**. Pastikan server dijalankan dengan `--host 0.0.0.0` agar bisa
diakses dari perangkat lain. Cari IP komputer dengan `ipconfig` (Windows) atau
`ifconfig` / `ip addr` (macOS/Linux).

## Catatan penyimpanan

- Setiap hasil unduhan disimpan di folder dokumen aplikasi (`Unduhin/`) dan bisa langsung
  dibuka/dibagikan dari tab **Riwayat**.
- **Android:** jika opsi *Salin otomatis ke folder Download* aktif (bawaan), file juga disalin
  ke `Download/Unduhin` lewat MediaStore (Android 10 ke atas tidak butuh izin tambahan).
  Pada Android versi lama atau bila penyalinan gagal, unduhan tetap selesai dan tersimpan di
  folder aplikasi; kamu bisa mencoba **Salin ke Download** dari menu ⋮ di kartu unduhan.
- **iOS:** file ada di folder aplikasi dan terlihat di aplikasi Files (On My iPhone → Unduhin)
  karena `UIFileSharingEnabled` aktif. Penyalinan otomatis ke folder Download hanya untuk Android.
- File tidak disimpan ke galeri foto.

## Pengujian

```powershell
flutter analyze
flutter test
```

Test mencakup parser link/platform, formatter, model, `SettingsController`,
`DownloadController` (dengan storage/API/downloader palsu), `DownloadService` (terhadap server
HTTP lokal, termasuk progres, error, dan pembatalan), serta widget test alur utama aplikasi.

## Batasan & pemecahan masalah

- **Server belum tersambung / Offline**: pastikan uvicorn berjalan, alamat dan port benar,
  firewall mengizinkan port 8000, dan HP berada di jaringan yang sama. Di iOS, izinkan akses
  jaringan lokal saat diminta.
- **YouTube meminta verifikasi / login**: coba lagi beberapa saat atau gunakan cookies
  (lihat `server/README.md`).
- **Kualitas tertentu tidak tersedia**: pilih kualitas lain atau "Terbaik"; daftar kualitas
  mengikuti format yang tersedia di sumber.
- **Konten privat / butuh login (TikTok/Instagram)**: perlu cookies akun.
- Koneksi HTTP biasa (bukan HTTPS) diizinkan di Android (`usesCleartextTraffic`) dan iOS
  (`NSAllowsArbitraryLoads`) khusus untuk server lokal ini.

## Disclaimer

Aplikasi ini dibuat untuk penggunaan pribadi, misalnya menyimpan konten milik sendiri atau
konten yang memang boleh diunduh. Hormati hak cipta dan Ketentuan
Layanan YouTube, TikTok, serta Instagram. Kamu bertanggung jawab penuh atas penggunaan aplikasi ini.
