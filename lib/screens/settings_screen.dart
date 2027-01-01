import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../state/download_controller.dart';
import '../state/settings_controller.dart';
import '../widgets/app_card.dart';
import '../widgets/gradient_button.dart';

enum _Tone { success, warning, error }

class _TestResult {
  const _TestResult(this.tone, this.message);
  final _Tone tone;
  final String message;
}

/// Tab pengaturan: alamat server, penyimpanan, tema, dan info aplikasi.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _urlController;
  late final Future<String> _directoryFuture;

  bool _testing = false;
  _TestResult? _result;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsController>();
    _urlController = TextEditingController(text: settings.serverUrl);
    _directoryFuture =
        context.read<DownloadController>().downloadsDirectoryPath();
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _testAndSave() async {
    FocusScope.of(context).unfocus();
    final settings = context.read<SettingsController>();
    final controller = context.read<DownloadController>();

    final saved = await settings.setServerUrl(_urlController.text);
    if (!mounted) return;
    if (saved.isEmpty) {
      setState(() {
        _testing = false;
        _result = const _TestResult(
          _Tone.error,
          'Alamat server tidak valid. Contoh yang benar: http://192.168.1.10:8000',
        );
      });
      return;
    }
    if (_urlController.text != saved) {
      _urlController.text = saved;
    }

    setState(() {
      _testing = true;
      _result = null;
    });
    await controller.checkServer();
    if (!mounted) return;

    final status = controller.serverStatus;
    setState(() {
      _testing = false;
      if (status == null) {
        _result = _TestResult(
          _Tone.error,
          controller.serverError ?? 'Tidak dapat terhubung ke server.',
        );
      } else if (status.ffmpegAvailable) {
        _result = _TestResult(
          _Tone.success,
          'Terhubung • yt-dlp ${status.ytDlpVersion ?? '-'} • ffmpeg aktif',
        );
      } else {
        _result = const _TestResult(
          _Tone.warning,
          'Terhubung, tetapi ffmpeg tidak ditemukan di server. Konversi MP3 dan penggabungan video bisa gagal.',
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final muted = AppColors.muted(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          const _SectionLabel('Server unduhan'),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Alamat server',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _urlController,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _testing ? null : _testAndSave(),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    hintText: 'http://192.168.1.10:8000',
                    prefixIcon: Icon(Icons.dns_rounded, size: 20, color: muted),
                    filled: true,
                    fillColor: AppColors.fieldFill(context),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: Theme.of(context)
                            .colorScheme
                            .primary
                            .withValues(alpha: 0.55),
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Emulator Android: http://10.0.2.2:8000\n'
                  'Perangkat fisik: http://IP-KOMPUTER:8000 (Wi-Fi yang sama).',
                  style: TextStyle(fontSize: 11.5, height: 1.5, color: muted),
                ),
                const SizedBox(height: 14),
                GradientButton(
                  label: 'Simpan & Tes Koneksi',
                  icon: Icons.wifi_tethering_rounded,
                  loading: _testing,
                  loadingLabel: 'Menghubungi server…',
                  height: 50,
                  onPressed: _testing ? null : _testAndSave,
                ),
                if (_result != null) ...[
                  const SizedBox(height: 12),
                  _ResultBanner(result: _result!),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
          const _SectionLabel('Penyimpanan'),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (defaultTargetPlatform == TargetPlatform.android) ...[
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: settings.autoExport,
                    onChanged: (value) => settings.setAutoExport(value),
                    title: const Text(
                      'Salin otomatis ke folder Download',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Hasil unduhan disalin ke Download/Unduhin agar mudah '
                        'dibuka aplikasi lain. File di dalam aplikasi tetap '
                        'tersedia untuk dibuka dan dibagikan.',
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.45,
                          color: muted,
                        ),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(),
                  ),
                ],
                Text(
                  'Folder aplikasi',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: muted,
                  ),
                ),
                const SizedBox(height: 5),
                FutureBuilder<String>(
                  future: _directoryFuture,
                  builder: (context, snapshot) {
                    final path = snapshot.data;
                    if (path == null) {
                      return Text(
                        'Memuat lokasi penyimpanan…',
                        style: TextStyle(fontSize: 11.5, color: muted),
                      );
                    }
                    return Text(
                      path,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.45,
                        color: muted,
                      ),
                    );
                  },
                ),
                if (defaultTargetPlatform != TargetPlatform.android) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Di iOS, file tersimpan di folder aplikasi dan terlihat di '
                    'aplikasi Files (On My iPhone → Unduhin).',
                    style: TextStyle(fontSize: 11.5, height: 1.45, color: muted),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
          const _SectionLabel('Tampilan'),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tema aplikasi',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: Text('Sistem'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text('Terang'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        label: Text('Gelap'),
                      ),
                    ],
                    selected: {settings.themeMode},
                    onSelectionChanged: (selection) =>
                        settings.setThemeMode(selection.first),
                    style: ButtonStyle(
                      visualDensity: const VisualDensity(
                        horizontal: -1,
                        vertical: -1,
                      ),
                      textStyle: const WidgetStatePropertyAll(
                        TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const _SectionLabel('Tentang'),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: kPrimaryGradient,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.download_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Unduhin',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Versi 1.0.0 • Pengunduh media pribadi',
                            style: TextStyle(fontSize: 12, color: muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded, size: 16, color: muted),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Gunakan hanya untuk konten yang boleh kamu simpan. '
                        'Hormati hak cipta dan ketentuan layanan masing-masing '
                        'platform.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          color: muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10, top: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.3,
          color: AppColors.muted(context),
        ),
      ),
    );
  }
}

class _ResultBanner extends StatelessWidget {
  const _ResultBanner({required this.result});

  final _TestResult result;

  @override
  Widget build(BuildContext context) {
    final Color color;
    final IconData icon;
    switch (result.tone) {
      case _Tone.success:
        color = AppColors.success(context);
        icon = Icons.check_circle_rounded;
      case _Tone.warning:
        color = AppColors.warning(context);
        icon = Icons.warning_amber_rounded;
      case _Tone.error:
        color = AppColors.danger(context);
        icon = Icons.error_outline_rounded;
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: AppColors.isDark(context) ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              result.message,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.45,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
