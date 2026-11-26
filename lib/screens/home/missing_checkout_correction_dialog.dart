import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:universal_io/io.dart';

import '../../core/app_colors.dart';
import '../../models/missing_checkout.dart';
import '../../providers/absensi_provider.dart';
import '../../services/attendance_flow_policy.dart';

Future<bool?> showMissingCheckoutCorrection(
  BuildContext context,
  MissingCheckout checkout,
) => showDialog<bool>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _MissingCheckoutCorrectionDialog(checkout: checkout),
);

class _MissingCheckoutCorrectionDialog extends StatefulWidget {
  const _MissingCheckoutCorrectionDialog({required this.checkout});

  final MissingCheckout checkout;

  @override
  State<_MissingCheckoutCorrectionDialog> createState() =>
      _MissingCheckoutCorrectionDialogState();
}

class _MissingCheckoutCorrectionDialogState
    extends State<_MissingCheckoutCorrectionDialog> {
  final _descriptionController = TextEditingController();
  CheckoutCorrectionType? _selectedType;
  TimeOfDay? _checkoutTime;
  File? _proof;
  bool _isSubmitting = false;
  String? _errorMessage;

  DateTime? get _attendanceDate =>
      DateTime.tryParse(widget.checkout.checkInAt)?.toLocal();

  String get _formattedTime => _checkoutTime == null
      ? 'Pilih jam pulang sebenarnya'
      : '${_checkoutTime!.hour.toString().padLeft(2, '0')}:'
            '${_checkoutTime!.minute.toString().padLeft(2, '0')}';

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _checkoutTime ?? TimeOfDay.now(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(
              context,
            ).colorScheme.copyWith(primary: AppColors.kPrimaryColor),
          ),
          child: child!,
        ),
      ),
    );
    if (selected != null && mounted) {
      setState(() {
        _checkoutTime = selected;
        _errorMessage = null;
      });
    }
  }

  Future<void> _pickProof() async {
    final selected = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (selected != null && mounted) {
      setState(() => _proof = File(selected.path));
    }
  }

  Future<void> _submit() async {
    final type = _selectedType;
    if (type == null) return;
    final time = _checkoutTime == null ? '' : _formattedTime;
    final validation = validateCheckoutCorrection(
      time: time,
      description: _descriptionController.text,
      hasProof: _proof != null,
    );
    if (validation != null) {
      setState(() => _errorMessage = validation);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    final result = await context
        .read<AbsensiProvider>()
        .submitCheckoutCorrection(
          absensiId: widget.checkout.id,
          jenisKoreksi: type,
          jamPulang: time,
          keterangan: _descriptionController.text,
          fileBukti: _proof!,
        );
    if (!mounted) return;
    if (result['success'] == true) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _isSubmitting = false;
        _errorMessage = backendFlowErrorMessage(
          result,
          fallback: 'Koreksi belum dapat dikirim. Silakan coba lagi.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateText = _attendanceDate == null
        ? widget.checkout.checkInAt
        : DateFormat('EEEE, dd MMMM yyyy', 'id_ID').format(_attendanceDate!);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480, maxHeight: 700),
          child: Material(
            color: AppColors.kBackgroundColor,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildHeader(dateText),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: _selectedType == null
                          ? _buildTypeSelection()
                          : _buildCorrectionForm(),
                    ),
                  ),
                ),
                _buildFooter(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(String dateText) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 20, 16, 20),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.kPrimaryColor, AppColors.kPrimaryDarker],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.16),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.more_time_rounded,
              color: Colors.white,
              size: 25,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Catatan pulang terlewat',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Poppins',
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  dateText,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.82),
                    fontSize: 12,
                    fontFamily: 'Poppins',
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _isSubmitting ? null : () => Navigator.pop(context),
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close_rounded, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeSelection() {
    final dateText = _attendanceDate == null
        ? widget.checkout.checkInAt
        : DateFormat('dd MMMM yyyy', 'id_ID').format(_attendanceDate!);
    return Column(
      key: const ValueKey('correction-types'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Absensi tanggal $dateText belum ada catatan pulang. Pilih yang sesuai.',
          style: TextStyle(
            color: AppColors.kTextPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w700,
            height: 1.45,
            fontFamily: 'Poppins',
          ),
        ),
        const SizedBox(height: 5),
        const Text(
          'Informasi tanggal diambil dari absensi dan tidak dapat diubah.',
          style: TextStyle(
            color: AppColors.kTextSecondary,
            fontSize: 12,
            height: 1.5,
            fontFamily: 'Poppins',
          ),
        ),
        if (widget.checkout.isCorrectionRejected) ...[
          const SizedBox(height: 16),
          _buildRejectedNotice(),
        ],
        const SizedBox(height: 18),
        _buildChoiceCard(
          type: CheckoutCorrectionType.forgotCheckout,
          icon: Icons.history_toggle_off_rounded,
          description: 'Saya lupa mencatat waktu pulang di aplikasi.',
        ),
        const SizedBox(height: 12),
        _buildChoiceCard(
          type: CheckoutCorrectionType.leftEarly,
          icon: Icons.directions_walk_rounded,
          description: 'Saya memang pulang lebih awal dari jadwal.',
        ),
      ],
    );
  }

  Widget _buildChoiceCard({
    required CheckoutCorrectionType type,
    required IconData icon,
    required String description,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: () => setState(() {
          _selectedType = type;
          _errorMessage = null;
        }),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.kPrimaryColor.withOpacity(0.12),
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.kPrimaryDarker.withOpacity(0.04),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.kPrimaryColor.withOpacity(0.09),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: AppColors.kPrimaryColor, size: 23),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      type.label,
                      style: const TextStyle(
                        color: AppColors.kTextPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Poppins',
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      description,
                      style: const TextStyle(
                        color: AppColors.kTextSecondary,
                        fontSize: 11,
                        height: 1.4,
                        fontFamily: 'Poppins',
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 15,
                color: AppColors.kPrimaryColor,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCorrectionForm() {
    final type = _selectedType!;
    return Column(
      key: const ValueKey('correction-form'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => setState(() {
            _selectedType = null;
            _errorMessage = null;
          }),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(
                Icons.arrow_back_rounded,
                size: 17,
                color: AppColors.kPrimaryColor,
              ),
              SizedBox(width: 6),
              Text(
                'Ubah pilihan',
                style: TextStyle(
                  color: AppColors.kPrimaryColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Poppins',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.kPrimaryColor.withOpacity(0.07),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: AppColors.kPrimaryColor,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                type.label,
                style: const TextStyle(
                  color: AppColors.kPrimaryDarker,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  fontFamily: 'Poppins',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const _FieldLabel('Jam pulang sebenarnya'),
        const SizedBox(height: 7),
        InkWell(
          onTap: _isSubmitting ? null : _pickTime,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.kPrimaryColor.withOpacity(0.16),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.access_time_rounded,
                  color: AppColors.kPrimaryColor,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _formattedTime,
                    style: TextStyle(
                      color: _checkoutTime == null
                          ? AppColors.kTextSecondary
                          : AppColors.kTextPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Poppins',
                    ),
                  ),
                ),
                const Icon(
                  Icons.expand_more_rounded,
                  color: AppColors.kTextSecondary,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const _FieldLabel('Keterangan'),
        const SizedBox(height: 7),
        TextField(
          controller: _descriptionController,
          enabled: !_isSubmitting,
          maxLines: 3,
          maxLength: 300,
          style: const TextStyle(
            color: AppColors.kTextPrimary,
            fontFamily: 'Poppins',
            fontSize: 13,
          ),
          decoration: InputDecoration(
            hintText: 'Jelaskan kondisi pulang kamu...',
            hintStyle: const TextStyle(
              color: AppColors.kTextSecondary,
              fontSize: 12,
              fontFamily: 'Poppins',
            ),
            filled: true,
            fillColor: Colors.white,
            counterStyle: const TextStyle(fontSize: 10),
            contentPadding: const EdgeInsets.all(14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: AppColors.kPrimaryColor.withOpacity(0.14),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: AppColors.kPrimaryColor.withOpacity(0.14),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: AppColors.kPrimaryColor,
                width: 1.4,
              ),
            ),
          ),
        ),
        const SizedBox(height: 7),
        const _FieldLabel('Bukti pendukung', optional: true),
        const SizedBox(height: 7),
        _buildProofPicker(),
        if (_errorMessage != null) ...[
          const SizedBox(height: 14),
          _buildErrorNotice(_errorMessage!),
        ],
      ],
    );
  }

  Widget _buildProofPicker() {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: _isSubmitting ? null : _pickProof,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _proof == null
                  ? AppColors.kPrimaryColor.withOpacity(0.16)
                  : AppColors.kSuccessColor.withOpacity(0.3),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color:
                      (_proof == null
                              ? AppColors.kPrimaryColor
                              : AppColors.kSuccessColor)
                          .withOpacity(0.1),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  _proof == null
                      ? Icons.add_photo_alternate_outlined
                      : Icons.check_rounded,
                  color: _proof == null
                      ? AppColors.kPrimaryColor
                      : AppColors.kSuccessColor,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _proof == null ? 'Tambah foto bukti' : 'Bukti terpilih',
                      style: const TextStyle(
                        color: AppColors.kTextPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Poppins',
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _proof == null
                          ? 'Wajib · JPG, PNG'
                          : _proof!.path.split(Platform.pathSeparator).last,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.kTextSecondary,
                        fontSize: 10,
                        fontFamily: 'Poppins',
                      ),
                    ),
                  ],
                ),
              ),
              if (_proof != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: _isSubmitting
                      ? null
                      : () => setState(() => _proof = null),
                  icon: const Icon(
                    Icons.close_rounded,
                    color: AppColors.kTextSecondary,
                    size: 18,
                  ),
                )
              else
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.kTextSecondary,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRejectedNotice() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.kErrorColor.withOpacity(0.07),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.kErrorColor.withOpacity(0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: AppColors.kErrorColor,
            size: 18,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pengajuan sebelumnya ditolak',
                  style: TextStyle(
                    color: AppColors.kErrorColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Poppins',
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  widget.checkout.correctionAdminNote?.trim().isNotEmpty == true
                      ? widget.checkout.correctionAdminNote!
                      : 'Silakan perbaiki informasi lalu ajukan kembali.',
                  style: const TextStyle(
                    color: AppColors.kTextMuted,
                    fontSize: 11,
                    height: 1.4,
                    fontFamily: 'Poppins',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorNotice(String message) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.kErrorColor.withOpacity(0.07),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.kErrorColor.withOpacity(0.2)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.error_outline_rounded,
          color: AppColors.kErrorColor,
          size: 18,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(
              color: AppColors.kErrorColor,
              fontSize: 11,
              height: 1.4,
              fontFamily: 'Poppins',
            ),
          ),
        ),
      ],
    ),
  );

  Widget _buildFooter() {
    final isChoosing = _selectedType == null;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: AppColors.kPrimaryDarker.withOpacity(0.05),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          if (!isChoosing) ...[
            Expanded(
              child: OutlinedButton(
                onPressed: _isSubmitting
                    ? null
                    : () => setState(() {
                        _selectedType = null;
                        _errorMessage = null;
                      }),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.kTextMuted,
                  side: BorderSide(color: Colors.grey.shade300),
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                child: const Text(
                  'Kembali',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(flex: 2, child: _buildSubmitButton()),
          ] else
            Expanded(
              child: OutlinedButton(
                onPressed: _isSubmitting ? null : () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.kTextMuted,
                  side: BorderSide(color: Colors.grey.shade300),
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                child: const Text(
                  'Nanti saja',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSubmitButton() => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(15),
      gradient: const LinearGradient(
        colors: [AppColors.kPrimaryColor, AppColors.kPrimaryDarker],
      ),
      boxShadow: [
        BoxShadow(
          color: AppColors.kPrimaryColor.withOpacity(0.22),
          blurRadius: 12,
          offset: const Offset(0, 5),
        ),
      ],
    ),
    child: ElevatedButton(
      onPressed: _isSubmitting ? null : _submit,
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.transparent,
        disabledBackgroundColor: Colors.grey.shade300,
        shadowColor: Colors.transparent,
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      child: _isSubmitting
          ? const SizedBox(
              height: 19,
              width: 19,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2,
              ),
            )
          : const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.send_rounded, color: Colors.white, size: 17),
                SizedBox(width: 7),
                Text(
                  'Kirim koreksi',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    fontFamily: 'Poppins',
                  ),
                ),
              ],
            ),
    ),
  );
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label, {this.optional = false});

  final String label;
  final bool optional;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(
        label,
        style: const TextStyle(
          color: AppColors.kTextPrimary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          fontFamily: 'Poppins',
        ),
      ),
      if (optional) ...[
        const SizedBox(width: 5),
        const Text(
          '(opsional)',
          style: TextStyle(
            color: AppColors.kTextSecondary,
            fontSize: 10,
            fontFamily: 'Poppins',
          ),
        ),
      ],
    ],
  );
}
