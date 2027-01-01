"""Unduhin backend - pengunduh media pribadi (YouTube, TikTok, Instagram).

Menjalankan:
    uvicorn app:app --host 0.0.0.0 --port 8000

Endpoint:
    GET /api/health
    GET /api/info?url=...
    GET /api/download?url=...&format=mp3|mp4&quality=best|1080|720|...&bitrate=128|192|320
"""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from urllib.parse import urlparse

from fastapi import FastAPI, Query
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, JSONResponse
from starlette.background import BackgroundTask

APP_VERSION = "1.0.0"
USER_AGENT = (
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
    "(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
)
DOWNLOAD_TIMEOUT_SECONDS = 900

ALLOWED_DOMAINS = (
    "youtube.com",
    "youtu.be",
    "music.youtube.com",
    "m.youtube.com",
    "tiktok.com",
    "instagram.com",
    "instagr.am",
)

# Kualitas video yang ditawarkan ke pengguna (urutan dari terbesar).
STANDARD_HEIGHTS = (2160, 1440, 1080, 720, 480, 360, 240)
AUDIO_BITRATES = (128, 192, 320)

app = FastAPI(title="Unduhin Backend", version=APP_VERSION)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)


# --------------------------------------------------------------------------- #
# Helper
# --------------------------------------------------------------------------- #


def _find_ffmpeg() -> str | None:
    """Cari binary ffmpeg: env -> PATH -> imageio-ffmpeg (bundled)."""
    env_path = os.environ.get("FFMPEG_BINARY")
    if env_path and Path(env_path).exists():
        return env_path

    system_path = shutil.which("ffmpeg")
    if system_path:
        return system_path

    try:
        import imageio_ffmpeg

        return imageio_ffmpeg.get_ffmpeg_exe()
    except Exception:
        return None


def _ffmpeg_dir(ffmpeg_path: str | None) -> str | None:
    if not ffmpeg_path:
        return None
    return str(Path(ffmpeg_path).parent)


def _ytdlp_base_cmd() -> list[str]:
    """Perintah dasar yt-dlp (pakai modul Python agar tidak perlu entry point)."""
    cmd = [sys.executable, "-m", "yt_dlp"]
    cookies = os.environ.get("YTDLP_COOKIES_FILE")
    if cookies and Path(cookies).exists():
        cmd += ["--cookies", cookies]
    ffmpeg = _find_ffmpeg()
    if ffmpeg:
        cmd += ["--ffmpeg-location", ffmpeg]
    return cmd


def _normalize_url(raw: str) -> str:
    value = (raw or "").strip()
    match = re.search(r"https?://[^\s<>\"']+", value)
    if not match:
        raise ValueError("Link tidak valid. Tempel link YouTube, TikTok, atau Instagram.")
    return match.group(0)


def _validate_url(raw: str) -> str:
    url = _normalize_url(raw)
    parsed = urlparse(url)
    host = (parsed.hostname or "").lower()
    if parsed.scheme not in ("http", "https"):
        raise ValueError("Link harus menggunakan http atau https.")
    if not any(host == d or host.endswith("." + d) for d in ALLOWED_DOMAINS):
        raise ValueError("Hanya mendukung link YouTube, TikTok, dan Instagram.")
    return url


def _detect_platform(info: dict, url: str) -> str:
    extractor = str(info.get("extractor_key") or info.get("extractor") or "").lower()
    webpage = str(info.get("webpage_url") or url).lower()
    host = (urlparse(webpage).hostname or "").lower()
    haystack = f"{extractor} {host}"
    if "youtu" in haystack:
        return "youtube"
    if "tiktok" in haystack:
        return "tiktok"
    if "instagram" in haystack or "instagr" in haystack:
        return "instagram"
    return "other"


def _pick_thumbnail(info: dict) -> str | None:
    thumb = info.get("thumbnail")
    if thumb:
        return str(thumb)
    for item in reversed(info.get("thumbnails") or []):
        if item.get("url"):
            return str(item["url"])
    return None


def _pick_title(info: dict) -> str:
    title = (info.get("title") or info.get("fulltitle") or "").strip()
    if not title and info.get("description"):
        title = str(info["description"]).strip().splitlines()[0][:120]
    return title or "Media tanpa judul"


def _available_heights(info: dict) -> list[int]:
    formats = info.get("formats") or []
    video_formats = [
        f for f in formats if f.get("vcodec") not in (None, "none") and f.get("height")
    ]
    heights = {int(f["height"]) for f in video_formats if int(f["height"]) > 0}
    if len(video_formats) <= 1 or not heights:
        # Konten satu file (mis. TikTok/Instagram): hanya "Terbaik" yang relevan.
        return []

    standard = [h for h in STANDARD_HEIGHTS if h in heights]
    if standard:
        return standard
    return sorted(heights, reverse=True)[:3]


def _sanitize_filename(name: str) -> str:
    clean = re.sub(r'[\\/:*?"<>|\r\n\t]+', " ", name)
    clean = re.sub(r"\s+", " ", clean).strip(" .")
    return (clean[:120] or "unduhin")


def _friendly_error(stderr: str) -> str:
    text = (stderr or "").lower()
    if "sign in to confirm" in text or "not a bot" in text:
        return (
            "YouTube meminta verifikasi login. Coba lagi beberapa saat, "
            "atau gunakan cookies (lihat README server)."
        )
    if "login required" in text or "login_required" in text or "cookies" in text:
        return "Konten ini memerlukan login. Gunakan cookies (lihat README server)."
    if "private video" in text or "video is private" in text:
        return "Video bersifat privat dan tidak bisa diunduh."
    if "video unavailable" in text or "not available" in text:
        return "Video tidak tersedia atau sudah dihapus."
    if "unsupported url" in text:
        return "Link tidak didukung. Pastikan link dari YouTube, TikTok, atau Instagram."
    if "rate-limit" in text or "rate limit" in text or "too many requests" in text:
        return "Terlalu banyak permintaan ke platform. Coba lagi beberapa saat."
    if "requested format is not available" in text:
        return "Kualitas yang dipilih tidak tersedia. Coba kualitas lain."
    if "timed out" in text or "timeout" in text:
        return "Koneksi ke platform terlalu lama. Coba lagi."
    if "unable to download webpage" in text or "failed to resolve" in text:
        return "Tidak dapat terhubung ke platform. Periksa koneksi internet server."
    return "Gagal memproses media. Pastikan link publik dan coba lagi."


def _extract_info(url: str) -> dict:
    """Ambil metadata media memakai yt-dlp (Python API)."""
    import yt_dlp

    opts: dict = {
        "quiet": True,
        "no_warnings": True,
        "skip_download": True,
        "noplaylist": True,
        "socket_timeout": 25,
        "retries": 2,
        "http_headers": {"User-Agent": USER_AGENT},
    }
    cookies = os.environ.get("YTDLP_COOKIES_FILE")
    if cookies and Path(cookies).exists():
        opts["cookiefile"] = cookies

    with yt_dlp.YoutubeDL(opts) as ydl:
        info = ydl.extract_info(url, download=False)

    if info.get("_type") == "playlist":
        entries = [e for e in (info.get("entries") or []) if e]
        if not entries:
            raise ValueError("Tidak ada media yang bisa diambil dari link tersebut.")
        info = entries[0]

    return info


def _run_download(url: str, target: Path, extra_args: list[str]) -> None:
    cmd = _ytdlp_base_cmd() + [
        "--no-playlist",
        "--no-warnings",
        "--newline",
        "--retries",
        "3",
        "--socket-timeout",
        "30",
        "--user-agent",
        USER_AGENT,
        "-o",
        str(target / "media.%(ext)s"),
        *extra_args,
        url,
    ]
    env = dict(os.environ)
    env.setdefault("PYTHONIOENCODING", "utf-8")
    result = subprocess.run(
        cmd,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=DOWNLOAD_TIMEOUT_SECONDS,
        env=env,
    )
    if result.returncode != 0:
        raise RuntimeError(result.stderr or result.stdout or "yt-dlp gagal")


def _find_output(target: Path, expected_ext: str) -> Path | None:
    candidates = sorted(target.glob(f"media.{expected_ext}"))
    if candidates:
        return candidates[0]
    files = [p for p in target.glob("media.*") if p.is_file()]
    return files[0] if files else None


# --------------------------------------------------------------------------- #
# Endpoint
# --------------------------------------------------------------------------- #


def _error(message: str, status: int = 400) -> JSONResponse:
    return JSONResponse(status_code=status, content={"error": message})


@app.get("/")
def root() -> dict:
    return {"name": "Unduhin Backend", "version": APP_VERSION, "docs": "/api/health"}


@app.get("/api/health")
def health() -> dict:
    try:
        import yt_dlp

        yt_dlp_version = yt_dlp.version.__version__
    except Exception:
        yt_dlp_version = None
    ffmpeg = _find_ffmpeg()
    return {
        "status": "ok",
        "version": APP_VERSION,
        "yt_dlp": yt_dlp_version,
        "ffmpeg": bool(ffmpeg),
    }


@app.get("/api/info")
def info(url: str = Query(..., description="Link media")) -> JSONResponse:
    try:
        clean_url = _validate_url(url)
    except ValueError as exc:
        return _error(str(exc))

    try:
        data = _extract_info(clean_url)
    except Exception as exc:  # noqa: BLE001 - pesan error dari yt-dlp
        detail = str(exc)
        message = _friendly_error(detail)
        # Teruskan pesan yang memang dibuat sendiri oleh _extract_info.
        if detail.startswith("Tidak ada media"):
            message = detail
        return _error(message, status=502)

    return JSONResponse(
        {
            "id": str(data.get("id") or ""),
            "title": _pick_title(data),
            "uploader": data.get("uploader")
            or data.get("channel")
            or data.get("creator")
            or "",
            "duration": int(data.get("duration") or 0),
            "thumbnail": _pick_thumbnail(data),
            "webpage_url": data.get("webpage_url") or clean_url,
            "platform": _detect_platform(data, clean_url),
            "qualities": _available_heights(data),
            "formats": ["mp3", "mp4"],
        }
    )


@app.get("/api/download", response_model=None)
def download(
    url: str = Query(..., description="Link media"),
    format: str = Query("mp4", pattern="^(mp3|mp4)$"),
    quality: str = Query("best", description="best atau angka tinggi video, mis. 720"),
    bitrate: int = Query(320, description="Bitrate MP3: 128, 192, atau 320"),
) -> FileResponse | JSONResponse:
    try:
        clean_url = _validate_url(url)
    except ValueError as exc:
        return _error(str(exc))

    if format == "mp3":
        if bitrate not in AUDIO_BITRATES:
            bitrate = 320
        extra_args = [
            "-x",
            "--audio-format",
            "mp3",
            "--audio-quality",
            f"{bitrate}K",
        ]
        expected_ext = "mp3"
    else:
        height: int | None = None
        if quality != "best":
            try:
                height = int(quality)
            except ValueError:
                height = None
            if height is not None and (height < 144 or height > 4320):
                height = None
        if height:
            fmt = (
                f"bv*[ext=mp4][height<={height}]+ba[ext=m4a]/"
                f"bv*[height<={height}]+ba/b[height<={height}]/b"
            )
        else:
            fmt = "bv*[ext=mp4]+ba[ext=m4a]/bv*+ba/b"
        extra_args = [
            "-f",
            fmt,
            "--merge-output-format",
            "mp4",
            "--remux-video",
            "mp4",
        ]
        expected_ext = "mp4"

    target = Path(tempfile.mkdtemp(prefix="unduhin_"))
    try:
        _run_download(clean_url, target, extra_args)
        output = _find_output(target, expected_ext)
        if output is None or output.stat().st_size == 0:
            raise RuntimeError("File hasil unduhan tidak ditemukan")

        # Nama file final diatur oleh aplikasi (berdasarkan judul media).
        filename = f"unduhin.{expected_ext}"
        media_type = "audio/mpeg" if expected_ext == "mp3" else "video/mp4"

        def _cleanup() -> None:
            shutil.rmtree(target, ignore_errors=True)

        return FileResponse(
            path=str(output),
            media_type=media_type,
            filename=filename,
            background=BackgroundTask(_cleanup),
        )
    except subprocess.TimeoutExpired:
        shutil.rmtree(target, ignore_errors=True)
        return _error("Proses unduh terlalu lama. Coba lagi.", status=504)
    except Exception as exc:  # noqa: BLE001
        shutil.rmtree(target, ignore_errors=True)
        return _error(_friendly_error(str(exc)), status=502)


if __name__ == "__main__":
    import uvicorn

    uvicorn.run(app, host="0.0.0.0", port=8000)
