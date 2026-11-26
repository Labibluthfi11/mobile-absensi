import 'package:absensi_app/core/app_colors.dart';
import 'package:absensi_app/providers/absensi_provider.dart';
import 'package:absensi_app/services/past_overtime_policy.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:universal_io/io.dart';

class PastOvertimeRequestScreen extends StatefulWidget {
  const PastOvertimeRequestScreen({super.key});

  @override
  State<PastOvertimeRequestScreen> createState() =>
      _PastOvertimeRequestScreenState();
}

class _PastOvertimeRequestScreenState extends State<PastOvertimeRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  final _goalsController = TextEditingController();
  final _imagePicker = ImagePicker();
  DateTime? _date;
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  File? _proof;
  bool _hasBreak = false;
  bool _isSubmitting = false;
  final Map<String, String> _fieldErrors = {};

  @override
  void dispose() {
    _descriptionController.dispose();
    _goalsController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = PastOvertimePolicy.dateOnly(DateTime.now());
    final yesterday = today.subtract(const Duration(days: 1));
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? yesterday,
      firstDate: DateTime(today.year, today.month, today.day - 14),
      lastDate: yesterday,
      helpText: 'Pilih tanggal lembur',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.kLemburColor,
            onPrimary: Colors.white,
            surface: Colors.white,
            onSurface: Color(0xFF1F2937),
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _date = PastOvertimePolicy.dateOnly(picked);
        _fieldErrors.remove('tanggal');
      });
    }
  }

  Future<void> _pickTime({required bool start}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: start
          ? (_startTime ?? const TimeOfDay(hour: 17, minute: 0))
          : (_endTime ?? const TimeOfDay(hour: 19, minute: 0)),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        if (start) {
          _startTime = picked;
          _fieldErrors.remove('jam_mulai');
        } else {
          _endTime = picked;
          _fieldErrors.remove('jam_selesai');
        }
      });
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        imageQuality: 88,
      );
      if (picked == null || !mounted) return;

      final file = File(picked.path);
      final extension = picked.path.split('.').last.toLowerCase();
      if (!const {'jpg', 'jpeg', 'png'}.contains(extension)) {
        _showMessage('Pilih foto berformat JPG, JPEG, atau PNG.');
        return;
      }
      if (await file.length() > 2 * 1024 * 1024) {
        _showMessage('Ukuran foto bukti maksimal 2 MB.');
        return;
      }
      if (!mounted) return;
      setState(() {
        _proof = file;
        _fieldErrors.remove('foto_bukti');
      });
    } catch (error) {
      if (mounted) _showMessage('Gagal mengambil foto bukti: $error');
    }
  }

  Future<void> _showPhotoOptions() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Ambil foto'),
              onTap: () {
                Navigator.pop(context);
                _pickPhoto(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih dari galeri'),
              onTap: () {
                Navigator.pop(context);
                _pickPhoto(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final errors = <String, String>{};
    if (_date == null ||
        !PastOvertimePolicy.isAllowedDate(_date!, now: DateTime.now())) {
      errors['tanggal'] = 'Pilih tanggal dari kemarin sampai 14 hari lalu.';
    }
    if (_startTime == null) errors['jam_mulai'] = 'Pilih jam mulai lembur.';
    if (_endTime == null) errors['jam_selesai'] = 'Pilih jam selesai lembur.';
    if (_proof == null) errors['foto_bukti'] = 'Foto bukti wajib diunggah.';
    if (errors.isNotEmpty) {
      setState(() => _fieldErrors.addAll(errors));
      _showMessage(errors.values.first);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _fieldErrors.clear();
    });
    try {
      final result = await context.read<AbsensiProvider>().submitLemburLampau(
        tanggal: DateFormat('yyyy-MM-dd').format(_date!),
        jamMulai: _formatTime(_startTime!),
        jamSelesai: _formatTime(_endTime!),
        istirahat: _hasBreak,
        keterangan: _descriptionController.text.trim(),
        goals: _goalsController.text.trim(),
        fotoBukti: _proof!,
      );
      if (!mounted) return;
      if (result['success'] == true && result['statusCode'] == 201) {
        await _showSuccessDialog(result['message']?.toString());
        if (mounted) Navigator.of(context).pop(true);
        return;
      }

      final errors = _readFieldErrors(result['data']);
      if (result['statusCode'] == 422 && errors.isNotEmpty) {
        setState(() => _fieldErrors.addAll(errors));
      }
      _showMessage(
        result['message']?.toString() ?? 'Pengajuan lembur lampau gagal.',
      );
    } catch (error) {
      if (mounted) _showMessage('Gagal mengirim pengajuan: $error');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Map<String, String> _readFieldErrors(Object? data) {
    if (data is! Map || data['errors'] is! Map) return {};
    final errors = <String, String>{};
    (data['errors'] as Map).forEach((key, value) {
      if (value is Iterable && value.isNotEmpty) {
        errors[key.toString()] = value.first.toString();
      } else if (value != null) {
        errors[key.toString()] = value.toString();
      }
    });
    return errors;
  }

  String _formatTime(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  String _formatDate(DateTime date) =>
      DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(date);

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.kErrorColor,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          margin: const EdgeInsets.all(16),
        ),
      );
  }

  Future<void> _showSuccessDialog(String? message) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(26),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(25),
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: Color(0xFF059669),
                  size: 44,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Pengajuan terkirim!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1F2937),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message?.isNotEmpty == true
                    ? message!
                    : 'Pengajuan lembur lampau menunggu persetujuan.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  height: 1.5,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.kLemburColor,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text('Kembali ke riwayat'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isValid =
        _date != null &&
        _startTime != null &&
        _endTime != null &&
        _proof != null &&
        _descriptionController.text.trim().length >= 5 &&
        _descriptionController.text.trim().length <= 500;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        title: const Text(
          'Lembur Lampau',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.w700,
            color: Color(0xFF1F2937),
          ),
        ),
        centerTitle: true,
        backgroundColor: const Color(0xFFF5F6FA),
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Color(0xFF1F2937)),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            _buildHero(),
            const SizedBox(height: 20),
            _buildSectionCard(
              title: 'Waktu lembur',
              subtitle: 'Lengkapi tanggal dan rentang waktu kerja.',
              icon: Icons.schedule_rounded,
              children: [
                _buildPickerTile(
                  icon: Icons.calendar_month_rounded,
                  label: 'Tanggal lembur',
                  value: _date == null ? 'Pilih tanggal' : _formatDate(_date!),
                  error: _fieldErrors['tanggal'],
                  onTap: _isSubmitting ? null : _pickDate,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildPickerTile(
                        icon: Icons.play_arrow_rounded,
                        label: 'Mulai',
                        value: _startTime == null
                            ? 'Pilih jam'
                            : _formatTime(_startTime!),
                        error: _fieldErrors['jam_mulai'],
                        onTap: _isSubmitting
                            ? null
                            : () => _pickTime(start: true),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildPickerTile(
                        icon: Icons.stop_rounded,
                        label: 'Selesai',
                        value: _endTime == null
                            ? 'Pilih jam'
                            : _formatTime(_endTime!),
                        error: _fieldErrors['jam_selesai'],
                        onTap: _isSubmitting
                            ? null
                            : () => _pickTime(start: false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  value: _hasBreak,
                  activeThumbColor: AppColors.kLemburColor,
                  onChanged: _isSubmitting
                      ? null
                      : (value) => setState(() => _hasBreak = value),
                  title: const Text(
                    'Mengambil waktu istirahat',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text(
                    'Pilih jika ada istirahat selama lembur.',
                    style: TextStyle(fontSize: 11),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildSectionCard(
              title: 'Detail pekerjaan',
              subtitle: 'Ceritakan pekerjaan dan hasil yang dicapai.',
              icon: Icons.notes_rounded,
              children: [
                TextFormField(
                  controller: _descriptionController,
                  minLines: 3,
                  maxLines: 5,
                  maxLength: 500,
                  enabled: !_isSubmitting,
                  onChanged: (_) => setState(() {
                    _fieldErrors.remove('keterangan');
                  }),
                  validator: (value) {
                    final length = value?.trim().length ?? 0;
                    if (length < 5 || length > 500) {
                      return 'Keterangan harus 5–500 karakter.';
                    }
                    return null;
                  },
                  decoration: _inputDecoration(
                    'Keterangan pekerjaan',
                    'Jelaskan pekerjaan lembur yang sudah dilakukan',
                  ),
                ),
                if (_fieldErrors['keterangan'] != null)
                  _inlineError(_fieldErrors['keterangan']!),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _goalsController,
                  minLines: 2,
                  maxLines: 4,
                  enabled: !_isSubmitting,
                  onChanged: (_) => setState(() {
                    _fieldErrors.remove('keterangan_goals');
                  }),
                  decoration: _inputDecoration(
                    'Hasil / goals (opsional)',
                    'Apa hasil yang berhasil diselesaikan?',
                  ),
                ),
                if (_fieldErrors['keterangan_goals'] != null)
                  _inlineError(_fieldErrors['keterangan_goals']!),
              ],
            ),
            const SizedBox(height: 16),
            _buildPhotoCard(),
            const SizedBox(height: 22),
            SizedBox(
              height: 56,
              child: FilledButton.icon(
                onPressed: !_isSubmitting && isValid ? _submit : null,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded),
                label: Text(
                  _isSubmitting ? 'Mengirim pengajuan...' : 'Kirim pengajuan',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.kLemburColor,
                  disabledBackgroundColor: const Color(0xFFD1D5DB),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Pengajuan akan masuk ke riwayat dan menunggu persetujuan.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 11,
                color: Color(0xFF6B7280),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHero() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFEA580C), Color(0xFFF59E0B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFEA580C).withValues(alpha: 0.2),
            blurRadius: 20,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(19),
            ),
            child: const Icon(
              Icons.more_time_rounded,
              color: Colors.white,
              size: 31,
            ),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Lembur sudah selesai?',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Ajukan maksimal 14 hari setelah tanggal lembur.',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    color: Colors.white,
                    height: 1.4,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFEEF0F4)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF111827).withValues(alpha: 0.035),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.kLemburColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: AppColors.kLemburColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: Color(0xFF1F2937),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 10,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          ...children,
        ],
      ),
    );
  }

  Widget _buildPickerTile({
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback? onTap,
    String? error,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: error == null
                      ? const Color(0xFFE5E7EB)
                      : AppColors.kErrorColor,
                ),
              ),
              child: Row(
                children: [
                  Icon(icon, color: AppColors.kLemburColor, size: 21),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 10,
                            color: Color(0xFF6B7280),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1F2937),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: Color(0xFF9CA3AF),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (error != null) _inlineError(error),
      ],
    );
  }

  Widget _buildPhotoCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: _fieldErrors.containsKey('foto_bukti')
              ? AppColors.kErrorColor
              : const Color(0xFFEEF0F4),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF111827).withValues(alpha: 0.035),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Foto bukti',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1F2937),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Wajib • JPG, PNG • Maksimal 2 MB',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 10,
              color: Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 14),
          Material(
            color: const Color(0xFFFFF7ED),
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              onTap: _isSubmitting ? null : _showPhotoOptions,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 132),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.kLemburColor.withValues(alpha: 0.25),
                  ),
                ),
                child: _proof == null
                    ? const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_a_photo_outlined,
                            color: AppColors.kLemburColor,
                            size: 32,
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Tambah foto bukti',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              color: AppColors.kLemburColor,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Ambil foto atau pilih dari galeri',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 10,
                              color: Color(0xFF6B7280),
                            ),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(13),
                            child: Image.file(
                              _proof!,
                              width: 82,
                              height: 82,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Foto bukti siap diunggah',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1F2937),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Hapus foto',
                            onPressed: _isSubmitting
                                ? null
                                : () => setState(() => _proof = null),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: AppColors.kErrorColor,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          if (_fieldErrors['foto_bukti'] != null)
            _inlineError(_fieldErrors['foto_bukti']!),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String label, String hint) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        alignLabelWithHint: true,
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        counterStyle: const TextStyle(fontSize: 10),
        labelStyle: const TextStyle(
          fontFamily: 'Poppins',
          fontSize: 12,
          color: Color(0xFF6B7280),
        ),
        hintStyle: const TextStyle(
          fontFamily: 'Poppins',
          fontSize: 11,
          color: Color(0xFF9CA3AF),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: AppColors.kLemburColor,
            width: 1.5,
          ),
        ),
      );

  Widget _inlineError(String message) => Padding(
    padding: const EdgeInsets.only(top: 6, left: 4),
    child: Text(
      message,
      style: const TextStyle(
        fontFamily: 'Poppins',
        fontSize: 10,
        color: AppColors.kErrorColor,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}
