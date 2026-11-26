import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import '../models/app_update_manifest.dart';

class UpdateService {
  static const String _updateUrl =
      'https://absensi.anselmudaberkarya.my.id/update.json';
  static const MethodChannel _installerChannel = MethodChannel(
    'com.example.absensi_app/apk_installer',
  );

  static Future<void> checkForUpdate(BuildContext context) async {
    try {
      final response = await http
          .get(Uri.parse(_updateUrl))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        throw http.ClientException(
          'Update manifest returned HTTP ${response.statusCode}.',
          Uri.parse(_updateUrl),
        );
      }

      final decoded = json.decode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Update manifest must be a JSON object.');
      }
      final manifest = AppUpdateManifest.fromJson(decoded);
      final packageInfo = await PackageInfo.fromPlatform();

      if (!context.mounted) return;
      if (manifest.isNewerThan(
        currentVersion: packageInfo.version,
        currentBuildNumber: packageInfo.buildNumber,
      )) {
        _showUpdateDialog(
          context,
          manifest.version,
          manifest.downloadUrl.toString(),
          manifest.releaseNotes,
        );
      }
    } catch (e) {
      debugPrint('Error checking for update: $e');
    }
  }

  static void _showUpdateDialog(
    BuildContext context,
    String version,
    String url,
    String? releaseNotes,
  ) {
    final pageContext = context;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: _UpdatePromptDialog(
          version: version,
          releaseNotes: releaseNotes,
          onLater: () => Navigator.pop(dialogContext),
          onUpdate: () {
            Navigator.pop(dialogContext);
            if (pageContext.mounted) _startUpdate(pageContext, url);
          },
        ),
      ),
    );
  }

  static void _startUpdate(BuildContext context, String url) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => _UpdateDialogContent(url: url),
    );
  }
}

class _UpdatePromptDialog extends StatelessWidget {
  const _UpdatePromptDialog({
    required this.version,
    required this.releaseNotes,
    required this.onLater,
    required this.onUpdate,
  });

  final String version;
  final String? releaseNotes;
  final VoidCallback onLater;
  final VoidCallback onUpdate;

  @override
  Widget build(BuildContext context) {
    final notes = releaseNotes?.trim();
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Material(
        color: Colors.white,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 25),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF6366F1), Color(0xFF3730A3)],
                ),
              ),
              child: Column(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                    ),
                    child: const Icon(
                      Icons.system_update_alt_rounded,
                      color: Colors.white,
                      size: 36,
                    ),
                  ),
                  const SizedBox(height: 17),
                  const Text(
                    'PEMBARUAN TERSEDIA',
                    style: TextStyle(
                      color: Color(0xFFDCE0FF),
                      fontSize: 11,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'Saatnya versi baru',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Absensi v$version',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    notes != null && notes.isNotEmpty
                        ? notes
                        : 'Dapatkan fitur terbaru dan peningkatan performa agar aktivitas absensimu makin nyaman.',
                    textAlign: TextAlign.center,
                    maxLines: 6,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF596174),
                      fontSize: 13,
                      height: 1.55,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: onUpdate,
                      icon: const Icon(Icons.download_rounded, size: 20),
                      label: const Text(
                        'Update sekarang',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF4F46E5),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  TextButton(
                    onPressed: onLater,
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF737B8C),
                      minimumSize: const Size.fromHeight(44),
                    ),
                    child: const Text(
                      'Nanti saja',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UpdateDialogContent extends StatefulWidget {
  final String url;
  const _UpdateDialogContent({required this.url});

  @override
  State<_UpdateDialogContent> createState() => _UpdateDialogContentState();
}

class _UpdateDialogContentState extends State<_UpdateDialogContent> {
  double _progress = 0;
  String _status = "Menghubungkan...";
  String? _errorDetail;
  bool _isError = false;
  bool _canRetry = false;
  bool _needsInstallPermission = false;
  String? _downloadedApkPath;
  CancelToken? _cancelToken;

  @override
  void initState() {
    super.initState();
    _downloadAndInstall();
  }

  @override
  void dispose() {
    _cancelToken?.cancel('Update dialog closed.');
    super.dispose();
  }

  Future<void> _downloadAndInstall() async {
    _cancelToken?.cancel('Retrying APK download.');
    final cancelToken = CancelToken();
    _cancelToken = cancelToken;
    setState(() {
      _progress = 0;
      _status = 'Menghubungkan ke server APK...';
      _isError = false;
      _canRetry = false;
      _needsInstallPermission = false;
      _downloadedApkPath = null;
      _errorDetail = null;
    });

    try {
      final directory = await getTemporaryDirectory();
      final apkPath =
          '${directory.path}${Platform.pathSeparator}absensi-update.apk';
      final file = File(apkPath);
      if (await file.exists()) await file.delete();

      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 45),
          receiveTimeout: const Duration(minutes: 15),
          sendTimeout: const Duration(seconds: 45),
          followRedirects: true,
          validateStatus: (status) =>
              status != null && status >= 200 && status < 300,
        ),
      );
      final response = await dio.download(
        widget.url,
        apkPath,
        cancelToken: cancelToken,
        deleteOnError: true,
        onReceiveProgress: (received, total) {
          if (!mounted || cancelToken.isCancelled) return;
          setState(() {
            if (total > 0) {
              _progress = received * 100 / total;
              _status = 'Sedang mengunduh pembaruan aplikasi.';
            } else {
              _status =
                  'Mengunduh pembaruan · ${(received / (1024 * 1024)).toStringAsFixed(1)} MB diterima.';
            }
          });
        },
      );
      if (response.statusCode != 200) {
        throw HttpException(
          'Server APK merespons HTTP ${response.statusCode}.',
          uri: Uri.parse(widget.url),
        );
      }

      if (await file.length() < 4) {
        throw const FormatException('File APK yang diunduh terlalu kecil.');
      }
      final header = await file
          .openRead(0, 4)
          .fold<List<int>>(<int>[], (bytes, chunk) => bytes..addAll(chunk));
      if (header.length < 4 ||
          header[0] != 0x50 ||
          header[1] != 0x4b ||
          header[2] != 0x03 ||
          header[3] != 0x04) {
        throw const FormatException(
          'Server tidak mengirim file APK/ZIP yang valid.',
        );
      }

      if (!mounted) return;
      setState(() {
        _downloadedApkPath = apkPath;
        _status = 'Unduhan selesai. Membuka installer Android...';
        _progress = 100;
      });
      await _openAndroidInstaller(apkPath);
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) return;
      final statusCode = error.response?.statusCode;
      final detail = statusCode != null
          ? 'Server APK merespons HTTP $statusCode.'
          : switch (error.type) {
              DioExceptionType.connectionTimeout =>
                'Koneksi ke server melewati batas 45 detik.',
              DioExceptionType.sendTimeout =>
                'Permintaan ke server melewati batas waktu.',
              DioExceptionType.receiveTimeout =>
                'Unduhan tidak menerima data selama 15 menit. Periksa jaringan HP dan coba lagi.',
              DioExceptionType.connectionError =>
                'Tidak dapat tersambung ke server: ${error.message ?? 'koneksi gagal'}.',
              _ => error.message ?? error.toString(),
            };
      _showDownloadError(detail);
    } catch (error) {
      _showDownloadError(error.toString());
    }
  }

  Future<void> _openAndroidInstaller(String apkPath) async {
    try {
      final installerOpened = await UpdateService._installerChannel
          .invokeMethod<bool>('installApk', {'path': apkPath});
      if (!mounted) return;
      if (installerOpened == true) {
        Navigator.of(context).pop();
        return;
      }
      setState(() {
        _isError = true;
        _needsInstallPermission = true;
        _canRetry = true;
        _status = 'APK berhasil diunduh dan siap dipasang.';
        _errorDetail = null;
      });
    } on PlatformException catch (error) {
      _showDownloadError(
        'APK sudah terunduh, tetapi installer Android gagal dibuka '
        '(${error.code}): ${error.message ?? 'tanpa detail'}',
      );
    }
  }

  void _showDownloadError(String detail) {
    debugPrint('[APK Update] $detail');
    if (!mounted) return;
    setState(() {
      _status = 'Unduhan pembaruan gagal.';
      _errorDetail = detail;
      _isError = true;
      _canRetry = true;
      _needsInstallPermission = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = _needsInstallPermission
        ? 'Izin pemasangan diperlukan'
        : _isError
        ? 'Pembaruan belum berhasil'
        : 'Memperbarui Absensi';
    final icon = _needsInstallPermission
        ? Icons.phonelink_setup_rounded
        : _isError
        ? Icons.cloud_off_rounded
        : Icons.downloading_rounded;
    final accent = _isError ? const Color(0xFFEA580C) : const Color(0xFF4F46E5);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Material(
            color: Colors.white,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(22, 21, 22, 21),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF6366F1), Color(0xFF3730A3)],
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Icon(icon, color: Colors.white, size: 27),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'UPDATE APLIKASI',
                              style: TextStyle(
                                color: Color(0xFFDCE0FF),
                                fontSize: 10,
                                letterSpacing: 1.3,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                height: 1.25,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _status,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFF394150),
                          fontSize: 14,
                          height: 1.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (!_isError) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Progress unduhan',
                              style: TextStyle(
                                color: Color(0xFF747C8D),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (_progress > 0)
                              Text(
                                '${_progress.toInt()}%',
                                style: const TextStyle(
                                  color: Color(0xFF4338CA),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 9),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: LinearProgressIndicator(
                            value: _progress > 0 ? _progress / 100 : null,
                            minHeight: 9,
                            backgroundColor: const Color(0xFFE7E9F5),
                            color: const Color(0xFF4F46E5),
                          ),
                        ),
                        const SizedBox(height: 11),
                        const Text(
                          'Jangan tutup aplikasi sampai unduhan selesai.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFF9299A8),
                            fontSize: 11,
                          ),
                        ),
                      ] else ...[
                        Container(
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.07),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.14),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                _needsInstallPermission
                                    ? Icons.info_outline_rounded
                                    : Icons.error_outline_rounded,
                                color: accent,
                                size: 19,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  _needsInstallPermission
                                      ? 'Aktifkan izin instalasi aplikasi dari sumber ini di Pengaturan Android, lalu lanjutkan pemasangan.'
                                      : 'Periksa koneksi internet, lalu coba unduh kembali.',
                                  style: TextStyle(
                                    color: accent,
                                    fontSize: 12,
                                    height: 1.45,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_errorDetail != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(
                              _errorDetail!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFF9299A8),
                                fontSize: 10,
                                height: 1.4,
                              ),
                            ),
                          ),
                      ],
                      if (_canRetry) ...[
                        const SizedBox(height: 18),
                        SizedBox(
                          height: 49,
                          child: FilledButton.icon(
                            onPressed: _needsInstallPermission
                                ? () {
                                    final apkPath = _downloadedApkPath;
                                    if (apkPath != null) {
                                      _openAndroidInstaller(apkPath);
                                    }
                                  }
                                : _downloadAndInstall,
                            icon: Icon(
                              _needsInstallPermission
                                  ? Icons.install_mobile_rounded
                                  : Icons.refresh_rounded,
                              size: 19,
                            ),
                            label: Text(
                              _needsInstallPermission
                                  ? 'Lanjutkan pemasangan'
                                  : 'Coba unduh lagi',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF4F46E5),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                              elevation: 0,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 7),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF737B8C),
                          minimumSize: const Size.fromHeight(42),
                        ),
                        child: Text(
                          _isError ? 'Tutup' : 'Batalkan unduhan',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
