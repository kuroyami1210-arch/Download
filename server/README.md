# Unduhin Server

Backend FastAPI untuk aplikasi Unduhin. Mengambil metadata dan mengunduh/ mengonversi media
dari YouTube, TikTok, dan Instagram memakai `yt-dlp` + `ffmpeg`.

## Menjalankan

```powershell
# Windows PowerShell (dari folder server/)
python -m venv .venv
.\.venv\Scripts\pip install -r requirements.txt
.\.venv\Scripts\uvicorn app:app --host 0.0.0.0 --port 8000
```

```bash
# macOS / Linux (dari folder server/)
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
.venv/bin/uvicorn app:app --host 0.0.0.0 --port 8000
```

Gunakan `--host 0.0.0.0` agar bisa diakses dari HP di jaringan lokal. Uji dengan:
`http://127.0.0.1:8000/api/health`.

## Endpoint

| Endpoint | Keterangan |
| --- | --- |
| `GET /api/health` | Status server, versi yt-dlp, ketersediaan ffmpeg |
| `GET /api/info?url=...` | Metadata: `id`, `title`, `uploader`, `duration`, `thumbnail`, `webpage_url`, `platform`, `qualities`, `formats` |
| `GET /api/download?url=...&format=mp3\|mp4&quality=best\|<tinggi>&bitrate=128\|192\|320` | Streaming file hasil unduhan (MP3 atau MP4) |

Error dikembalikan sebagai JSON `{"error": "pesan dalam bahasa Indonesia"}` dengan status 4xx/5xx.

Hanya domain berikut yang diterima: `youtube.com`, `youtu.be`, `music.youtube.com`,
`m.youtube.com`, `tiktok.com`, `instagram.com`, `instagr.am`.

## Variabel lingkungan (opsional)

- `FFMPEG_BINARY` — path lengkap ke binary `ffmpeg` jika ingin memakai ffmpeg sistem.
  Urutan pencarian: `FFMPEG_BINARY` → `ffmpeg` di PATH → binary bawaan `imageio-ffmpeg`.
- `YTDLP_COOKIES_FILE` — path ke file cookies format Netscape (`cookies.txt`) untuk konten
  yang memerlukan login. Tanpa cookies, YouTube biasanya masih bisa untuk video publik;
  TikTok/Instagram sering meminta login.

### Membuat cookies (bila perlu)

1. Pasang ekstensi browser "Get cookies.txt LOCALLY" (atau sejenisnya), buka platform di
   browser sambil login, lalu ekspor cookies ke `cookies.txt`.
2. Set path absolutnya, misalnya di PowerShell:

   ```powershell
   $env:YTDLP_COOKIES_FILE = "C:\Users\Nama\cookies.txt"
   .\.venv\Scripts\uvicorn app:app --host 0.0.0.0 --port 8000
   ```

Jaga file cookies tetap rahasia — jangan di-commit ke git.

## Catatan

- Permintaan bersifat sinkron: setiap unduhan menjalankan proses `yt-dlp` dan file sementara
  dibersihkan setelah respons selesai dikirim. Jika koneksi terputus di tengah unduhan,
  proses bisa tetap berjalan sampai selesai.
- Perbarui yt-dlp bila platform mengubah sistemnya: `.\.venv\Scripts\pip install -U yt-dlp`.
- Server tidak memiliki autentikasi; hanya jalankan di jaringan lokal/komputer sendiri.
- Gunakan hanya untuk konten yang boleh disimpan. Hormati hak cipta dan ketentuan layanan
  masing-masing platform.
