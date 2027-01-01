import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../models/media_platform.dart';
import '../ui/platform_visuals.dart';

/// Pill kecil berisi ikon dan nama platform.
class PlatformBadge extends StatelessWidget {
  const PlatformBadge({
    super.key,
    required this.platform,
    this.dimmed = false,
    this.highlighted = false,
    this.compact = false,
  });

  final MediaPlatform platform;
  final bool dimmed;
  final bool highlighted;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final color = platform.colorOn(brightness);
    final scheme = Theme.of(context).colorScheme;
    final background = highlighted
        ? color.withValues(alpha: 0.16)
        : AppColors.fieldFill(context);
    final border = highlighted
        ? color.withValues(alpha: 0.55)
        : Colors.transparent;
    final textColor =
        dimmed ? AppColors.muted(context) : (highlighted ? color : scheme.onSurface);

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: dimmed ? 0.45 : 1,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 12,
          vertical: compact ? 6 : 8,
        ),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(100),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(platform.icon, size: compact ? 15 : 17, color: textColor),
            SizedBox(width: compact ? 5 : 6),
            Text(
              platform.label,
              style: TextStyle(
                fontSize: compact ? 12 : 12.5,
                fontWeight: highlighted ? FontWeight.w700 : FontWeight.w600,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Badge format (MP3/MP4) berbentuk kotak membulat.
class FormatBadge extends StatelessWidget {
  const FormatBadge({super.key, required this.format, this.size = 46});

  final String format;
  final double size;

  @override
  Widget build(BuildContext context) {
    final gradient = format.formatGradient;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: [
          BoxShadow(
            color: gradient.colors.first.withValues(alpha: 0.28),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Icon(
        format.formatIcon,
        color: Colors.white,
        size: size * 0.5,
      ),
    );
  }
}
