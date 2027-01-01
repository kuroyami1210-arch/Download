import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/download_task.dart';
import '../state/app_navigator.dart';
import '../state/download_controller.dart';
import '../ui/platform_visuals.dart';
import '../widgets/app_card.dart';
import '../widgets/platform_badge.dart';

/// Tab riwayat: unduhan aktif, gagal, dan selesai.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  Future<void> _confirmClearHistory(BuildContext context) async {
    final controller = context.read<DownloadController>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bersihkan riwayat?'),
        content: const Text(
          'Semua entri unduhan yang selesai akan dihapus dari riwayat. '
          'File di perangkat tidak ikut terhapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Bersihkan'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await controller.clearCompleted();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<DownloadController>();
    final navigator = context.read<AppNavigator>();
    final active = controller.activeTasks;
    final failed = controller.failedTasks;
    final completed = controller.completedTasks;
    final isEmpty = active.isEmpty && failed.isEmpty && completed.isEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat'),
        actions: [
          if (completed.isNotEmpty)
            TextButton(
              onPressed: () => _confirmClearHistory(context),
              style: TextButton.styleFrom(
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: const Text('Bersihkan'),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: isEmpty
          ? _EmptyLibrary(onStart: () => navigator.goTo(0))
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
              children: [
                if (active.isNotEmpty) ...[
                  _SectionHeader(title: 'Sedang berjalan', count: active.length),
                  for (final task in active) ...[
                    _ActiveTile(key: ValueKey('active-${task.id}'), task: task),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 8),
                ],
                if (failed.isNotEmpty) ...[
                  _SectionHeader(title: 'Gagal', count: failed.length),
                  for (final task in failed) ...[
                    _FailedTile(key: ValueKey('failed-${task.id}'), task: task),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 8),
                ],
                if (completed.isNotEmpty) ...[
                  _SectionHeader(title: 'Selesai', count: completed.length),
                  for (final task in completed) ...[
                    _CompletedTile(
                      key: ValueKey('done-${task.id}'),
                      task: task,
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ],
            ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 8),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(100),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: scheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 0, 32, 80),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    scheme.primary.withValues(alpha: 0.18),
                    scheme.primary.withValues(alpha: 0.05),
                  ],
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.download_for_offline_rounded,
                size: 44,
                color: scheme.primary,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Belum ada unduhan',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'Unduhan yang sedang berjalan dan yang sudah selesai akan muncul di sini.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: AppColors.muted(context),
              ),
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: onStart,
              icon: const Icon(Icons.add_link_rounded, size: 19),
              label: const Text('Mulai unduh'),
              style: FilledButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActiveTile extends StatelessWidget {
  const _ActiveTile({super.key, required this.task});

  final DownloadTask task;

  String get _statusLine {
    switch (task.status) {
      case DownloadStatus.preparing:
        return 'Menyiapkan file di server…';
      case DownloadStatus.downloading:
        if (task.totalBytes > 0) {
          final percent = (task.progress * 100).round();
          return '$percent% • ${formatBytes(task.receivedBytes)} / ${formatBytes(task.totalBytes)}';
        }
        return '${formatBytes(task.receivedBytes)} diunduh…';
      case DownloadStatus.saving:
        return 'Menyimpan file…';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.read<DownloadController>();
    final scheme = Theme.of(context).colorScheme;
    final isDownloading = task.status == DownloadStatus.downloading;
    final speed = formatSpeed(task.speedBytesPerSec);

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FormatBadge(format: task.format, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _statusLine,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Batalkan',
                onPressed:
                    task.status == DownloadStatus.saving
                        ? null
                        : () => controller.cancel(task.id),
                icon: Icon(
                  Icons.close_rounded,
                  size: 20,
                  color: AppColors.muted(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: isDownloading && task.totalBytes > 0
                  ? task.progress
                  : null,
              minHeight: 6,
              backgroundColor: scheme.primary.withValues(alpha: 0.12),
            ),
          ),
          if (isDownloading) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  '${task.format.formatLabel} • ${task.qualityLabel}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.muted(context),
                  ),
                ),
                const Spacer(),
                if (speed.isNotEmpty)
                  Text(
                    speed,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.muted(context),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _FailedTile extends StatelessWidget {
  const _FailedTile({super.key, required this.task});

  final DownloadTask task;

  @override
  Widget build(BuildContext context) {
    final controller = context.read<DownloadController>();
    final danger = AppColors.danger(context);

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: danger.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(Icons.error_outline_rounded, color: danger, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${task.format.formatLabel} • ${task.qualityLabel}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            task.error ?? 'Unduhan gagal. Coba lagi.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: AppColors.isDark(context)
                  ? const Color(0xFFFF9B9B)
                  : const Color(0xFFB42318),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => controller.removeTask(task.id),
                child: const Text('Hapus'),
              ),
              const SizedBox(width: 6),
              FilledButton.tonalIcon(
                onPressed: () => controller.retry(task.id),
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: const Text('Coba lagi'),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _TileAction { export, remove }

class _CompletedTile extends StatefulWidget {
  const _CompletedTile({super.key, required this.task});

  final DownloadTask task;

  @override
  State<_CompletedTile> createState() => _CompletedTileState();
}

class _CompletedTileState extends State<_CompletedTile> {
  late Future<bool> _existsFuture;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _existsFuture = context.read<DownloadController>().fileExists(
          widget.task.filePath,
        );
  }

  @override
  void didUpdateWidget(covariant _CompletedTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.task.filePath != widget.task.filePath) {
      _existsFuture = context.read<DownloadController>().fileExists(
            widget.task.filePath,
          );
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _open() async {
    final path = widget.task.filePath;
    if (path == null) return;
    final result = await OpenFilex.open(path);
    if (!mounted || result.type == ResultType.done) return;
    final message = switch (result.type) {
      ResultType.noAppToOpen => 'Tidak ada aplikasi untuk membuka file ini.',
      ResultType.fileNotFound => 'File tidak ditemukan di perangkat.',
      ResultType.permissionDenied => 'Izin untuk membuka file ditolak.',
      _ => 'Gagal membuka file: ${result.message}',
    };
    _showMessage(message);
  }

  Future<void> _share() async {
    final task = widget.task;
    final path = task.filePath;
    if (path == null) return;
    final box = context.findRenderObject() as RenderBox?;
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(
              path,
              mimeType: task.format == 'mp3' ? 'audio/mpeg' : 'video/mp4',
            ),
          ],
          title: task.title,
          sharePositionOrigin:
              box == null ? null : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (_) {
      _showMessage('Gagal membagikan file.');
    }
  }

  Future<void> _export() async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok =
        await context.read<DownloadController>().exportTask(widget.task.id);
    if (!mounted) return;
    setState(() => _busy = false);
    _showMessage(
      ok
          ? 'Disalin ke folder Download/Unduhin.'
          : 'Gagal menyalin ke folder Download.',
    );
  }

  Future<void> _confirmRemove() async {
    final controller = context.read<DownloadController>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus dari riwayat?'),
        content: const Text(
          'File di folder aplikasi akan dihapus. Salinan di folder Download '
          'publik tidak ikut terhapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await controller.removeTask(widget.task.id);
    }
  }

  void _onAction(_TileAction action) {
    switch (action) {
      case _TileAction.export:
        _export();
      case _TileAction.remove:
        _confirmRemove();
    }
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final canExport = defaultTargetPlatform == TargetPlatform.android &&
        task.exportedPath == null;
    final muted = AppColors.muted(context);
    final success = AppColors.success(context);

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FormatBadge(format: task.format, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${task.format.formatLabel} • ${task.qualityLabel} • '
                      '${formatBytes(task.sizeBytes)} • '
                      '${formatRelativeTime(task.completedAt ?? task.createdAt)}',
                      style: TextStyle(fontSize: 11.5, color: muted),
                    ),
                    if (task.exportedPath != null) ...[
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Icon(Icons.folder_rounded, size: 13, color: success),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              task.exportedPath!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: success,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ] else if (task.exportFailed) ...[
                      const SizedBox(height: 5),
                      Text(
                        'Gagal menyalin ke folder Download',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.warning(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              PopupMenuButton<_TileAction>(
                tooltip: 'Opsi lainnya',
                icon: Icon(Icons.more_horiz_rounded, color: muted),
                padding: EdgeInsets.zero,
                onSelected: _onAction,
                itemBuilder: (context) => [
                  if (canExport)
                    const PopupMenuItem(
                      value: _TileAction.export,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: Icon(Icons.download_rounded),
                        title: Text('Salin ke Download'),
                      ),
                    ),
                  const PopupMenuItem(
                    value: _TileAction.remove,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Icon(Icons.delete_outline_rounded),
                      title: Text('Hapus dari riwayat'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          FutureBuilder<bool>(
            future: _existsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const SizedBox(
                  height: 42,
                  child: Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                );
              }
              final exists = snapshot.data ?? false;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: exists ? _open : null,
                          icon: const Icon(Icons.play_arrow_rounded, size: 19),
                          label: const Text('Buka'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(42),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: exists ? _share : null,
                          icon: const Icon(Icons.share_rounded, size: 17),
                          label: const Text('Bagikan'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(42),
                            side: BorderSide(
                              color: AppColors.cardBorder(context),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (!exists) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.info_outline_rounded, size: 14, color: muted),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            'File tidak ditemukan di perangkat ini.',
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (_busy) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Menyalin ke folder Download…',
                          style: TextStyle(fontSize: 11.5, color: muted),
                        ),
                      ],
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
