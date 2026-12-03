import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_update_service.dart';

Future<void> showAppUpdateDialog(
  BuildContext context, {
  required AppUpdateService updateService,
  required AppReleaseInfo release,
  required String currentVersion,
}) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _AppUpdateDialog(
      updateService: updateService,
      release: release,
      currentVersion: currentVersion,
    ),
  );
}

class _AppUpdateDialog extends StatefulWidget {
  const _AppUpdateDialog({
    required this.updateService,
    required this.release,
    required this.currentVersion,
  });

  final AppUpdateService updateService;
  final AppReleaseInfo release;
  final String currentVersion;

  @override
  State<_AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<_AppUpdateDialog> {
  bool _isDownloading = false;
  bool _needsInstallPermission = false;
  String? _downloadedPath;
  String? _expectedSha256;
  int _receivedBytes = 0;
  int _totalBytes = 0;
  String? _errorMessage;

  String _formatMb(int bytes) {
    if (bytes <= 0) return '';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _downloadAndInstall() async {
    if (_downloadedPath != null) {
      await _triggerInstall(_downloadedPath!);
      return;
    }

    setState(() {
      _isDownloading = true;
      _needsInstallPermission = false;
      _errorMessage = null;
      _receivedBytes = 0;
      _totalBytes = widget.release.assetSizeBytes;
    });

    try {
      final expectedSha256 =
          await widget.updateService.fetchExpectedSha256(widget.release);
      final path = await widget.updateService.downloadApk(
        widget.release,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _receivedBytes = received;
            _totalBytes = total;
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _downloadedPath = path;
        _expectedSha256 = expectedSha256;
      });
      await _triggerInstall(path);
    } on AppUpdateException catch (e) {
      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _errorMessage = 'Gagal mengunduh update. Periksa koneksi Anda dan coba lagi.';
      });
    }
  }

  Future<void> _triggerInstall(String path) async {
    try {
      final status = await widget.updateService.installApk(
        path,
        expectedSha256: _expectedSha256,
      );
      if (!mounted) return;
      if (status == ApkInstallStatus.needsPermission) {
        setState(() {
          _needsInstallPermission = true;
        });
      } else {
        Navigator.of(context).pop();
      }
    } on AppUpdateException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final progress = _totalBytes > 0
        ? (_receivedBytes / _totalBytes).clamp(0.0, 1.0)
        : null;
    final percentText =
        progress != null ? '${(progress * 100).round()}%' : 'Mengunduh...';
    final sizeLabel = _formatMb(widget.release.assetSizeBytes);

    return AlertDialog(
      title: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: p.primarySoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.system_update_rounded,
              color: p.primaryStrong,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Pembaruan Tersedia',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: p.surfaceSubtle,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: p.border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'v${widget.currentVersion} → v${widget.release.versionLabel}',
                  style: AppTheme.tabularNumber.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: p.primaryStrong,
                  ),
                ),
                if (sizeLabel.isNotEmpty)
                  Text(
                    sizeLabel,
                    style: TextStyle(fontSize: 12, color: p.textMuted),
                  ),
              ],
            ),
          ),
          if (widget.release.releaseNotes.isNotEmpty) ...[
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 160),
              child: SingleChildScrollView(
                child: Text(
                  widget.release.releaseNotes,
                  style: TextStyle(
                    fontSize: 13,
                    color: p.textMuted,
                    height: 1.45,
                  ),
                ),
              ),
            ),
          ],
          if (_isDownloading) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: p.surfaceSubtle,
                valueColor: AlwaysStoppedAnimation<Color>(p.primary),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _totalBytes > 0
                  ? '$percentText · ${_formatMb(_receivedBytes)} / ${_formatMb(_totalBytes)}'
                  : percentText,
              style: AppTheme.tabularNumber.copyWith(
                fontSize: 12,
                color: p.textMuted,
              ),
            ),
          ],
          if (_needsInstallPermission) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: p.warningSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: p.warning.withValues(alpha: 0.4)),
              ),
              child: Text(
                'Aktifkan izin "Izinkan dari sumber ini" untuk kiteCatat di Pengaturan, lalu ketuk Pasang Ulang.',
                style: TextStyle(fontSize: 12, color: p.text),
              ),
            ),
          ],
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              style: TextStyle(fontSize: 12, color: p.expenseStrong),
            ),
          ],
        ],
      ),
      actions: [
        if (!_isDownloading)
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Nanti'),
          ),
        ElevatedButton(
          onPressed: _isDownloading ? null : _downloadAndInstall,
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(120, 42),
            padding: const EdgeInsets.symmetric(horizontal: 16),
          ),
          child: Text(
            _downloadedPath != null ? 'Pasang Ulang' : 'Unduh & Pasang',
          ),
        ),
      ],
    );
  }
}
