import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import '../../core/app_colors.dart';
import 'custom_camera_screen.dart';
import 'package:universal_io/io.dart';
import 'dart:async';
import 'dart:math' as math;
import '../../providers/absensi_provider.dart';
import '../../models/absensi_model.dart';
import 'package:intl/intl.dart';
import '../../services/security_service.dart';
import '../../services/attendance_submission_error.dart';
import '../../services/attendance_flow_policy.dart';

// ======================================================================
// MODERN LOADING
// ======================================================================
class _ModernLoading extends StatefulWidget {
  final Color color;
  const _ModernLoading({this.color = Colors.white});
  @override
  State<_ModernLoading> createState() => _ModernLoadingState();
}

class _ModernLoadingState extends State<_ModernLoading>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(3, (i) {
            final t = (_ctrl.value * 2 * math.pi) + (i * math.pi / 2);
            final offset = math.sin(t) * 4;
            final alpha = (math.sin(t) + 1) / 2 * 0.6 + 0.4;
            return Transform.translate(
              offset: Offset(0, offset),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Opacity(
                  opacity: alpha,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: widget.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

class AbsensiPulangScreen extends StatefulWidget {
  final bool? lembur;
  const AbsensiPulangScreen({super.key, this.lembur});

  @override
  State<AbsensiPulangScreen> createState() => _AbsensiPulangScreenState();
}

class _AbsensiPulangScreenState extends State<AbsensiPulangScreen> {
  File? _capturedImageFile;
  bool _isPhotoTaken = false;
  Position? _currentPosition;

  late String _timeString;
  late String _dateString;
  late Timer _timer;

  String _locationStatus = 'Memuat lokasi...';

  // Early Checkout (Sakit) state - REMOVED
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    Intl.defaultLocale = 'id_ID';
    _timeString = DateFormat('HH:mm:ss').format(DateTime.now());
    _dateString = DateFormat('EEEE, dd MMMM yyyy').format(DateTime.now());
    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (Timer t) => _updateTime(),
    );
    _checkLocation();
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  void _updateTime() {
    if (mounted)
      setState(
        () => _timeString = DateFormat('HH:mm:ss').format(DateTime.now()),
      );
  }

  Future<void> _checkLocation() async {
    setState(() {
      _locationStatus = 'Memuat lokasi...';
      _currentPosition = null;
    });

    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted)
        _showSnackBar('Layanan lokasi belum menyala bos.', isSuccess: false);
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (mounted) _showSnackBar('Akses lokasi ditolak.', isSuccess: false);
        return;
      }
    }
    if (permission == LocationPermission.deniedForever) {
      if (mounted)
        _showSnackBar('Akses lokasi diblokir permanen.', isSuccess: false);
      return;
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );
      if (mounted) {
        setState(() {
          _currentPosition = position;
          _locationStatus = 'Lokasi Jitu 😎';
        });
      }
    } catch (e) {
      if (mounted)
        setState(() => _locationStatus = 'Error Lokasi: ${e.toString()}');
    }
  }

  void _showSnackBar(String message, {required bool isSuccess}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isSuccess ? Icons.check_circle_rounded : Icons.error_rounded,
              color: Colors.white,
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: isSuccess
            ? AppColors.kSuccessColor
            : AppColors.kErrorColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.all(20),
        elevation: 8,
      ),
    );
  }

  Future<void> _takePhoto() async {
    final absensiProvider = Provider.of<AbsensiProvider>(
      context,
      listen: false,
    );
    if (absensiProvider.isLoading) return;

    final File? result = await Navigator.push<File>(
      context,
      MaterialPageRoute(
        builder: (_) => const CustomCameraScreen(requireFaceDetection: true),
      ),
    );
    if (result != null && mounted) {
      await _checkLocation();
      setState(() {
        _capturedImageFile = result;
        _isPhotoTaken = true;
      });
      _showSnackBar('Cakep! Foto diterima.', isSuccess: true);
    }
  }

  void _retakePicture() {
    setState(() {
      _capturedImageFile = null;
      _isPhotoTaken = false;
    });
    _takePhoto();
  }

  void _showFacePhotoRejected() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(
          'Wajah belum terlihat jelas pada foto utama. Silakan ambil ulang foto.',
        ),
        action: SnackBarAction(label: 'Ambil ulang', onPressed: _retakePicture),
      ),
    );
  }

  Future<void> _submitAbsen() async {
    final absensiProvider = Provider.of<AbsensiProvider>(
      context,
      listen: false,
    );

    if (absensiProvider.isLoading) return;
    if (!canSubmitCheckout(absensiProvider.currentDayAbsensi)) {
      _showSnackBar('Absen pulang sudah tercatat.', isSuccess: false);
      return;
    }

    // Premium Haptic Feedback
    HapticFeedback.mediumImpact();

    // Start loading IMMEDIATELY
    absensiProvider.setIsLoading(true);

    if (_capturedImageFile == null || _currentPosition == null) {
      absensiProvider.setIsLoading(false);
      _showSnackBar(
        'Foto selfie dan lokasi wajib dapet dulu.',
        isSuccess: false,
      );
      return;
    }

    // 🔥 SECURITY CHECK: Deteksi Mock Location / Fake GPS
    bool isMock = await SecurityService.isMockLocation();
    if (isMock || (_currentPosition != null && _currentPosition!.isMocked)) {
      absensiProvider.setIsLoading(false);
      _showSnackBar(
        'Hayo loh! Matiin Fake GPS nya dulu bos, jangan curang!',
        isSuccess: false,
      );
      return;
    }

    try {
      absensiProvider.setErrorMessage(null);
      await Future.delayed(const Duration(milliseconds: 600));

      final result = await absensiProvider.absenPulang(
        foto: _capturedImageFile!,
        lat: _currentPosition!.latitude,
        lng: _currentPosition!.longitude,
        tipe: null,
        keterangan: null,
        fileBukti: null,
      );

      if (result['success'] == true && mounted) {
        final responseData = result['data'];
        final approvalStatus = responseData is Absensi
            ? responseData.statusApproval
            : responseData is Map
            ? responseData['status_approval']?.toString()
            : null;
        _showSuccessDialog(
          isPending: approvalStatus?.toLowerCase().trim() == 'pending',
          message: checkoutSuccessMessage(
            statusApproval: approvalStatus,
            responseMessage: result['message']?.toString(),
          ),
        );
      } else {
        // Cek apakah ini error jaringan "bapuk"
        if (result['isNetworkError'] == true && mounted) {
          _showBapukDialog(result['message']);
        } else if (mounted) {
          int? statusCode = result['statusCode'];
          final responseData = result['data'];
          final errorType = responseData is Map
              ? responseData['error_type']?.toString()
              : null;

          absensiProvider.setErrorMessage(
            result['message'] ?? 'Absensi Pulang Gagal.',
          );

          if (isAttendanceFacePhotoValidationError(result['data'])) {
            _showFacePhotoRejected();
          } else if (statusCode == 503) {
            _showSnackBar(
              result['message'] ??
                  'Pemeriksaan wajah sedang tidak tersedia. Silakan coba lagi beberapa saat.',
              isSuccess: false,
            );
          } else if (statusCode == 400 && errorType == 'unfinished_izin') {
            _showSnackBar(
              'Harap lampirkan bukti foto Izin Keluar terlebih dahulu untuk menyelesaikan sesi izin.',
              isSuccess: false,
            );
          } else {
            String errorMsg = result['message']?.toLowerCase() ?? '';
            if (errorMsg.contains('jam') ||
                errorMsg.contains('waktu') ||
                errorMsg.contains('belum')) {
              _showRejectionDialog(
                result['message'] ?? 'Belum waktunya pulang bos.',
              );
            } else {
              _showSnackBar(
                result['message'] ?? 'Gagal rek.',
                isSuccess: false,
              );
            }
          }
        }
      }
    } catch (e) {
      absensiProvider.setErrorMessage(
        'Terjadi error saat submit: ${e.toString()}',
      );
      _showSnackBar('Ada yang rusak nih bos: $e', isSuccess: false);
    } finally {
      absensiProvider.setIsLoading(false);
    }
  }

  void _showBapukDialog(String? message) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(32),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.signal_wifi_connected_no_internet_4_rounded,
                    color: Colors.red.shade500,
                    size: 60,
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Waduh, Koneksi Putus!',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1F2937),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  message ?? 'Internet lu bapuk banget boy asli.',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    color: Colors.grey,
                    fontSize: 14,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 30),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.kErrorColor,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'Coba Lagi Nanti',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showSuccessDialog({required bool isPending, required String message}) {
    bool showButton = false;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            // Delay appearance of button
            Future.delayed(const Duration(seconds: 3), () {
              if (context.mounted && !showButton) {
                setDialogState(() => showButton = true);
              }
            });

            return Dialog(
              backgroundColor: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 20,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.pink.shade50,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.volunteer_activism_rounded,
                        color: Colors.pink.shade400,
                        size: 60,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      isPending ? 'Absen Pulang Tercatat' : 'Kerja Bagus Hari Ini! ✨',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1F2937),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      message,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        color: Colors.grey.shade700,
                        fontSize: 14,
                        height: 1.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (!isPending) ...[
                      const SizedBox(height: 12),
                      Text(
                        'kalian kalo ga ada tempat cerita bisa berbagi cerita ke kami, kami siap menjadi pendengar yang baik.',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          color: Colors.grey.shade500,
                          fontSize: 13,
                          fontStyle: FontStyle.italic,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                    const SizedBox(height: 32),
                    AnimatedOpacity(
                      duration: const Duration(milliseconds: 500),
                      opacity: showButton ? 1.0 : 0.0,
                      child: Visibility(
                        visible: showButton,
                        child: SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.of(context).pop();
                              Navigator.of(context).pop();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.kPrimaryColor,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              elevation: 0,
                            ),
                            child: const Text(
                              'Istirahat Dulu Ya..',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (!showButton)
                      const Text(
                        'Sabar ya, lagi nyiapin pelukan virtual...',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showRejectionDialog(String message) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(32),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.access_time_filled_rounded,
                    color: Colors.orange.shade500,
                    size: 50,
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Belum Waktunya Pulang!',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1F2937),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  message,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    color: Colors.grey,
                    fontSize: 13,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey.shade100,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      'Siap Bos!',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Colors.grey.shade800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final absensiProvider = Provider.of<AbsensiProvider>(context);
    final bool locationReady =
        _locationStatus.contains('Jitu') && _currentPosition != null;
    final Color headerColor = AppColors.kErrorColor;

    final bool canSubmit = _isPhotoTaken && locationReady;
    final bool isButtonDisabled = absensiProvider.isLoading || !canSubmit;

    return PopScope(
      canPop: !absensiProvider.isLoading,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sedang mengunggah absensi, harap tunggu...'),
          ),
        );
      },
      child: Scaffold(
        backgroundColor: AppColors.kBackgroundColor,
        appBar: AppBar(
          title: const Text(
            'Absensi Pulang',
            style: TextStyle(
              fontFamily: 'Poppins',
              color: Color(0xFF1F2937),
              fontWeight: FontWeight.w700,
              fontSize: 18,
            ),
          ),
          backgroundColor: Colors.white,
          iconTheme: const IconThemeData(color: Color(0xFF1F2937)),
          elevation: 0,
          centerTitle: true,
        ),
        body: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 32,
                  horizontal: 24,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [headerColor, headerColor.withOpacity(0.7)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: [
                    BoxShadow(
                      color: headerColor.withOpacity(0.4),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Text(
                      _dateString,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        color: Colors.white70,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _timeString,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Roboto',
                        fontSize: 50,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 2,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: Colors.grey.shade100, width: 2),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Verifikasi Wajah (Selfie)',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1F2937),
                      ),
                    ),
                    const SizedBox(height: 16),

                    Container(
                      height: MediaQuery.of(context).size.width * 0.7,
                      decoration: BoxDecoration(
                        color: _isPhotoTaken
                            ? Colors.transparent
                            : Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: _isPhotoTaken
                              ? Colors.transparent
                              : Colors.grey.shade200,
                          width: 2,
                        ),
                      ),
                      child: _capturedImageFile != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: Image.file(
                                _capturedImageFile!,
                                fit: BoxFit.cover,
                              ),
                            )
                          : Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.face_retouching_natural_rounded,
                                    size: 64,
                                    color: Colors.grey.shade300,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Tap tombol di bawah untuk\nmembuka kamera selfie.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 13,
                                      color: Colors.grey.shade500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                    const SizedBox(height: 24),

                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: locationReady
                                ? Colors.green.shade50
                                : Colors.red.shade50,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            locationReady
                                ? Icons.my_location_rounded
                                : Icons.location_off_rounded,
                            color: locationReady
                                ? Colors.green.shade500
                                : Colors.red.shade500,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                locationReady
                                    ? 'Lokasi Akurat'
                                    : 'Mencari Lokasi...',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: locationReady
                                      ? Colors.green.shade700
                                      : Colors.red.shade700,
                                ),
                              ),
                              if (!locationReady)
                                Text(
                                  _locationStatus,
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 11,
                                    color: Colors.grey.shade500,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                            ],
                          ),
                        ),
                        if (!locationReady && !absensiProvider.isLoading)
                          IconButton(
                            onPressed: _checkLocation,
                            icon: Icon(
                              Icons.refresh_rounded,
                              color: Colors.blue.shade600,
                            ),
                          )
                        else if (!locationReady)
                          const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    Container(
                      height: 56,
                      child: ElevatedButton(
                        onPressed: absensiProvider.isLoading || !locationReady
                            ? null
                            : (_isPhotoTaken ? _retakePicture : _takePhoto),
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              absensiProvider.isLoading || !locationReady
                              ? Colors.grey.shade300
                              : AppColors.kPrimaryColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 0,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _isPhotoTaken
                                  ? Icons.replay_circle_filled_rounded
                                  : Icons.camera_alt_rounded,
                              color: absensiProvider.isLoading || !locationReady
                                  ? Colors.grey.shade500
                                  : Colors.white,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              _isPhotoTaken
                                  ? 'ULANGI SELFIE'
                                  : 'BUKA KAMERA SELFIE',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color:
                                    absensiProvider.isLoading || !locationReady
                                    ? Colors.grey.shade500
                                    : Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),
              Container(
                height: 56,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: isButtonDisabled
                      ? []
                      : [
                          BoxShadow(
                            color: AppColors.kSuccessColor.withOpacity(0.4),
                            blurRadius: 15,
                            offset: const Offset(0, 5),
                          ),
                        ],
                ),
                child: ElevatedButton(
                  onPressed: isButtonDisabled ? null : _submitAbsen,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.kSuccessColor,
                    disabledBackgroundColor: Colors.grey.shade300,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                  child: absensiProvider.isLoading
                      ? const _ModernLoading(color: Colors.white)
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.airplane_ticket_rounded,
                              color: isButtonDisabled
                                  ? Colors.grey.shade500
                                  : Colors.white,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'KIRIM ABSENSI SEKARANG',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: isButtonDisabled
                                    ? Colors.grey.shade500
                                    : Colors.white,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
