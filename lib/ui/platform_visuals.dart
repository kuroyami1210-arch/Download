import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../models/media_platform.dart';

/// Ikon, label, dan warna untuk setiap platform.
extension MediaPlatformVisuals on MediaPlatform {
  String get label => switch (this) {
        MediaPlatform.youtube => 'YouTube',
        MediaPlatform.tiktok => 'TikTok',
        MediaPlatform.instagram => 'Instagram',
        MediaPlatform.unknown => 'Media',
      };

  IconData get icon => switch (this) {
        MediaPlatform.youtube => Icons.smart_display_rounded,
        MediaPlatform.tiktok => Icons.music_note_rounded,
        MediaPlatform.instagram => Icons.photo_camera_rounded,
        MediaPlatform.unknown => Icons.public_rounded,
      };

  Color colorOn(Brightness brightness) => switch (this) {
        MediaPlatform.youtube =>
          brightness == Brightness.dark
              ? const Color(0xFFFF5C7A)
              : const Color(0xFFFF0033),
        MediaPlatform.tiktok => brightness == Brightness.dark
            ? const Color(0xFF25F4EE)
            : const Color(0xFF161823),
        MediaPlatform.instagram => brightness == Brightness.dark
            ? const Color(0xFFF062B0)
            : const Color(0xFFC13584),
        MediaPlatform.unknown => brightness == Brightness.dark
            ? const Color(0xFFB8B3D6)
            : const Color(0xFF6B6890),
      };
}

/// Ikon dan label format unduhan.
extension DownloadFormatVisuals on String {
  bool get isMp3 => this == 'mp3';

  String get formatLabel => isMp3 ? 'MP3' : 'MP4';

  IconData get formatIcon =>
      isMp3 ? Icons.music_note_rounded : Icons.movie_rounded;

  LinearGradient get formatGradient => isMp3 ? kAudioGradient : kVideoGradient;
}
