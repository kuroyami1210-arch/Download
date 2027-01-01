import 'package:flutter/services.dart' show Clipboard;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/media_info.dart';
import '../models/media_platform.dart';
import '../services/api_client.dart';
import '../state/app_navigator.dart';
import '../state/download_controller.dart';
import '../ui/platform_visuals.dart';
import '../widgets/app_card.dart';
import '../widgets/gradient_button.dart';
import '../widgets/platform_badge.dart';

/// Tab utama: tempel link, cek media, pilih format, lalu unduh.
class DownloadScreen extends StatefulWidget {
  const DownloadScreen({super.key});

  @override
  State<DownloadScreen> createState() => _DownloadScreenState();
}

class _DownloadScreenState extends State<DownloadScreen> {
  final _urlController = TextEditingController();
  final _focusNode = FocusNode();

  bool _loadingInfo = false;
  MediaInfo? _info;
  String? _loadedUrl;
  String? _error;

  String _format = 'mp4';
  String _quality = 'best';
  int _bitrate = 320;

  @override
  void initState() {
    super.initState();
    _urlController.addListener(_onUrlChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<DownloadController>().checkServer();
    });
  }

  @override
  void dispose() {
    _urlController.removeListener(_onUrlChanged);
    _urlController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onUrlChanged() {
    if (!mounted) return;
    final current =
        extractUrlFromText(_urlController.text) ?? _urlController.text.trim();
    setState(() {
      if (_error != null) _error = null;
      if (_info != null && current != _loadedUrl) {
        _info = null;
        _loadedUrl = null;
      }
    });
  }

  void _showMessage(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = data?.text ?? '';
    if (text.trim().isEmpty) {
      _showMessage('Clipboard kosong. Salin link terlebih dahulu.');
      return;
    }
    final url = extractUrlFromText(text) ?? text.trim();
    _urlController.value = TextEditingValue(
      text: url,
      selection: TextSelection.collapsed(offset: url.length),
    );
  }

  void _clear() {
    _urlController.clear();
  }

  Future<void> _check() async {
    FocusScope.of(context).unfocus();
    final raw = _urlController.text;
    final url = extractUrlFromText(raw);

    if (url == null) {
      setState(() {
        _info = null;
        _error =
            'Link belum ditempel. Salin link dari YouTube, TikTok, atau Instagram lalu tempel di sini.';
      });
      return;
    }
    if (detectPlatformFromUrl(url) == MediaPlatform.unknown) {
      setState(() {
        _info = null;
        _error =
            'Link tidak didukung. Hanya YouTube, TikTok, dan Instagram yang tersedia.';
      });
      return;
    }
    if (_urlController.text != url) {
      _urlController.value = TextEditingValue(
        text: url,
        selection: TextSelection.collapsed(offset: url.length),
      );
    }

    setState(() {
      _loadingInfo = true;
      _error = null;
      _info = null;
      _loadedUrl = null;
    });

    final controller = context.read<DownloadController>();
    try {
      final info = await controller.fetchInfo(url);
      if (!mounted) return;
      setState(() {
        _loadingInfo = false;
        _info = info;
        _loadedUrl = url;
        _format = 'mp4';
        _quality = 'best';
        _bitrate = 320;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingInfo = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingInfo = false;
        _error = 'Terjadi kesalahan saat memeriksa media. Coba lagi.';
      });
    }
  }

  void _startDownload() {
    final info = _info;
    if (info == null) return;
    final isMp3 = _format == 'mp3';
    final quality = isMp3 ? 'best' : _quality;
    final qualityLabel = isMp3
        ? '$_bitrate kbps'
        : (_quality == 'best' ? 'Terbaik' : '${_quality}p');

    context.read<DownloadController>().startDownload(
          info: info,
          sourceUrl: _loadedUrl ?? info.webpageUrl,
          format: _format,
          quality: quality,
          qualityLabel: qualityLabel,
          bitrate: isMp3 ? _bitrate : null,
        );
    context.read<AppNavigator>().goTo(1);
  }

  String get _activeQualityLabel {
    if (_format == 'mp3') return '$_bitrate kbps';
    return _quality == 'best' ? 'Terbaik' : '${_quality}p';
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<DownloadController>();
    final detected = detectPlatformFromUrl(_urlController.text);
    final hasText = _urlController.text.trim().isNotEmpty;
    final info = _info;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 120),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            _Header(
              controller: controller,
              onTapStatus: () => context.read<AppNavigator>().goTo(2),
            ),
            if (controller.serverError != null &&
                !controller.serverChecking) ...[
              const SizedBox(height: 14),
              _ServerBanner(
                onSetup: () => context.read<AppNavigator>().goTo(2),
              ),
            ],
            const SizedBox(height: 22),
            const Text(
              'Mau unduh apa hari ini?',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                height: 1.15,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tempel link YouTube, TikTok, atau Instagram. Pilih format MP3 atau MP4, lalu unduh.',
              style: TextStyle(
                fontSize: 14,
                height: 1.45,
                color: AppColors.muted(context),
              ),
            ),
            const SizedBox(height: 18),
            _buildUrlCard(context, detected, hasText),
            if (_error != null) ...[
              const SizedBox(height: 14),
              _ErrorCard(
                message: _error!,
                onRetry: _loadingInfo ? null : _check,
              ),
            ],
            if (_loadingInfo) ...[
              const SizedBox(height: 14),
              const _LoadingCard(),
            ],
            if (info != null) ...[
              const SizedBox(height: 16),
              _buildInfoCard(context, info),
            ],
            if (info == null && !_loadingInfo && _error == null) ...[
              const SizedBox(height: 18),
              const _HowToCard(),
            ],
            const SizedBox(height: 18),
            Center(
              child: Text(
                'Khusus penggunaan pribadi • Hormati hak cipta',
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.muted(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUrlCard(
    BuildContext context,
    MediaPlatform detected,
    bool hasText,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Link media',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.muted(context),
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _paste,
                icon: const Icon(Icons.content_paste_rounded, size: 16),
                label: const Text('Tempel'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          TextField(
            controller: _urlController,
            focusNode: _focusNode,
            minLines: 2,
            maxLines: 4,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.done,
            autocorrect: false,
            enableSuggestions: false,
            onSubmitted: (_) => _check(),
            style: const TextStyle(
              fontSize: 14.5,
              height: 1.4,
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              hintText: 'Tempel link di sini…',
              hintStyle: TextStyle(
                color: AppColors.muted(context).withValues(alpha: 0.65),
                fontWeight: FontWeight.w400,
              ),
              filled: true,
              fillColor: AppColors.fieldFill(context),
              prefixIcon: Icon(
                Icons.link_rounded,
                size: 20,
                color: AppColors.muted(context),
              ),
              suffixIcon: hasText
                  ? IconButton(
                      tooltip: 'Hapus link',
                      onPressed: _clear,
                      icon: Icon(
                        Icons.close_rounded,
                        size: 19,
                        color: AppColors.muted(context),
                      ),
                    )
                  : null,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: scheme.primary.withValues(alpha: 0.55),
                  width: 1.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final platform in const [
                MediaPlatform.youtube,
                MediaPlatform.tiktok,
                MediaPlatform.instagram,
              ])
                PlatformBadge(
                  platform: platform,
                  highlighted: detected == platform,
                  dimmed: detected != MediaPlatform.unknown &&
                      detected != platform,
                ),
            ],
          ),
          const SizedBox(height: 16),
          GradientButton(
            label: 'Cek Media',
            loadingLabel: 'Memeriksa media…',
            icon: Icons.search_rounded,
            loading: _loadingInfo,
            onPressed: _loadingInfo ? null : _check,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(BuildContext context, MediaInfo info) {
    final isMp3 = _format == 'mp3';

    final mp4Options = <_QualityOption>[
      const _QualityOption(value: 'best', label: 'Terbaik'),
      for (final height in info.qualities)
        _QualityOption(value: '$height', label: '${height}p'),
    ];
    const mp3Options = [
      _QualityOption(value: '128', label: '128 kbps'),
      _QualityOption(value: '192', label: '192 kbps'),
      _QualityOption(value: '320', label: '320 kbps'),
    ];

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _MediaThumbnail(info: info),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  info.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
                if (info.uploader.trim().isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Icon(
                        Icons.person_rounded,
                        size: 15,
                        color: AppColors.muted(context),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          info.uploader,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.muted(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  'Format',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.muted(context),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: AppColors.fieldFill(context),
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Row(
                    children: [
                      _formatTab(
                        context,
                        format: 'mp3',
                        subtitle: 'Audio',
                        icon: Icons.music_note_rounded,
                      ),
                      const SizedBox(width: 5),
                      _formatTab(
                        context,
                        format: 'mp4',
                        subtitle: 'Video',
                        icon: Icons.movie_rounded,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isMp3 ? 'Kualitas audio' : 'Kualitas video',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.muted(context),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (isMp3)
                      for (final option in mp3Options)
                        _QualityChip(
                          label: option.label,
                          selected: '$_bitrate' == option.value,
                          onTap: () => setState(
                            () => _bitrate = int.parse(option.value),
                          ),
                        )
                    else
                      for (final option in mp4Options)
                        _QualityChip(
                          label: option.label,
                          selected: _quality == option.value,
                          onTap: () =>
                              setState(() => _quality = option.value),
                        ),
                  ],
                ),
                if (isMp3) ...[
                  const SizedBox(height: 8),
                  Text(
                    '320 kbps memberi kualitas terbaik dengan ukuran file lebih besar.',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.35,
                      color: AppColors.muted(context),
                    ),
                  ),
                ] else if (info.platform == MediaPlatform.youtube) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Pilih "Terbaik" untuk resolusi maksimal yang tersedia di sumber.',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.35,
                      color: AppColors.muted(context),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                GradientButton(
                  label: 'Unduh ${_format.toUpperCase()} • $_activeQualityLabel',
                  icon: Icons.download_rounded,
                  gradient: _format.formatGradient,
                  onPressed: _startDownload,
                ),
                const SizedBox(height: 4),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _formatTab(
    BuildContext context, {
    required String format,
    required String subtitle,
    required IconData icon,
  }) {
    final selected = _format == format;
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _format = format),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
          decoration: BoxDecoration(
            gradient: selected ? format.formatGradient : null,
            borderRadius: BorderRadius.circular(13),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: format.formatGradient.colors.first
                          .withValues(alpha: 0.28),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 20,
                color: selected ? Colors.white : AppColors.muted(context),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    format.toUpperCase(),
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: selected ? Colors.white : scheme.onSurface,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? Colors.white.withValues(alpha: 0.85)
                          : AppColors.muted(context),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QualityOption {
  const _QualityOption({required this.value, required this.label});
  final String value;
  final String label;
}

class _QualityChip extends StatelessWidget {
  const _QualityChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: selected ? scheme.onPrimary : scheme.onSurface,
      ),
      selectedColor: scheme.primary,
      backgroundColor: AppColors.fieldFill(context),
      side: BorderSide(
        color: selected ? Colors.transparent : AppColors.cardBorder(context),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: const VisualDensity(horizontal: -1, vertical: -1),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.controller, required this.onTapStatus});

  final DownloadController controller;
  final VoidCallback onTapStatus;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: kPrimaryGradient,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: kBrandSeed.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: const Icon(
            Icons.download_rounded,
            color: Colors.white,
            size: 26,
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Unduhin',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  height: 1.1,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Pengunduh media pribadi',
                style: TextStyle(fontSize: 11.5),
              ),
            ],
          ),
        ),
        _ServerStatusPill(controller: controller, onTap: onTapStatus),
      ],
    );
  }
}

class _ServerStatusPill extends StatelessWidget {
  const _ServerStatusPill({required this.controller, required this.onTap});

  final DownloadController controller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color color;
    final String label;
    if (controller.serverChecking) {
      color = AppColors.muted(context);
      label = 'Memeriksa';
    } else if (controller.serverStatus != null) {
      color = AppColors.success(context);
      label = 'Terhubung';
    } else if (controller.serverError != null) {
      color = AppColors.danger(context);
      label = 'Offline';
    } else {
      color = AppColors.muted(context);
      label = 'Status';
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(100),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.card(context),
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: AppColors.cardBorder(context)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (controller.serverChecking)
                SizedBox(
                  width: 8,
                  height: 8,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.6,
                    color: AppColors.muted(context),
                  ),
                )
              else
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: controller.serverStatus != null && !controller.serverChecking
                      ? AppColors.success(context)
                      : (controller.serverError != null && !controller.serverChecking
                          ? AppColors.danger(context)
                          : AppColors.muted(context)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServerBanner extends StatelessWidget {
  const _ServerBanner({required this.onSetup});

  final VoidCallback onSetup;

  @override
  Widget build(BuildContext context) {
    final danger = AppColors.danger(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: danger.withValues(alpha: AppColors.isDark(context) ? 0.14 : 0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: danger.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off_rounded, size: 20, color: danger),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Server belum tersambung',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  'Pastikan server berjalan, lalu atur alamatnya.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.muted(context),
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onSetup,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              textStyle: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Atur'),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final danger = AppColors.danger(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: danger.withValues(alpha: AppColors.isDark(context) ? 0.14 : 0.07),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: danger.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.error_outline_rounded, size: 20, color: danger),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Tidak bisa memeriksa media',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
              ),
              if (onRetry != null)
                TextButton(
                  onPressed: onRetry,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('Coba lagi'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: AppColors.muted(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Memeriksa media…',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  'Mengambil informasi video dari server',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.muted(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MediaThumbnail extends StatelessWidget {
  const _MediaThumbnail({required this.info});

  final MediaInfo info;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fallback = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary.withValues(alpha: 0.85),
            info.platform == MediaPlatform.instagram
                ? const Color(0xFFC13584)
                : const Color(0xFF8E5BFF),
          ],
        ),
      ),
      child: Center(
        child: Icon(
          info.platform.icon,
          size: 54,
          color: Colors.white.withValues(alpha: 0.92),
        ),
      ),
    );

    final url = info.thumbnail;
    Widget image = fallback;
    if (url != null && (url.startsWith('http://') || url.startsWith('https://'))) {
      image = Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Stack(
            fit: StackFit.expand,
            children: [
              fallback,
              Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
              ),
            ],
          );
        },
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            image,
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 72,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.55),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 10,
              top: 10,
              child: _GlassPill(
                icon: info.platform.icon,
                label: info.platform.label,
              ),
            ),
            if (info.durationSeconds > 0)
              Positioned(
                right: 10,
                bottom: 10,
                child: _GlassPill(
                  icon: Icons.schedule_rounded,
                  label: formatDuration(info.durationSeconds),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _HowToCard extends StatelessWidget {
  const _HowToCard();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Cara pakai',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          _step(
            context,
            1,
            'Salin link',
            'Tekan Bagikan → Salin link di YouTube, TikTok, atau Instagram.',
          ),
          const SizedBox(height: 12),
          _step(
            context,
            2,
            'Cek & pilih format',
            'Tempel link di atas, lalu pilih MP3 atau MP4 dan kualitasnya.',
          ),
          const SizedBox(height: 12),
          _step(
            context,
            3,
            'Unduh & buka',
            'Pantau progres, lalu buka atau bagikan file dari tab Riwayat.',
          ),
        ],
      ),
    );
  }

  Widget _step(BuildContext context, int number, String title, String body) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: scheme.primary.withValues(alpha: 0.14),
            shape: BoxShape.circle,
          ),
          child: Text(
            '$number',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: scheme.primary,
            ),
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                body,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: AppColors.muted(context),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
