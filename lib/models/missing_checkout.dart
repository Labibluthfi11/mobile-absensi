enum CheckoutCorrectionType {
  forgotCheckout('lupa_absen_pulang', 'Lupa absen pulang'),
  leftEarly('pulang_lebih_awal', 'Memang pulang lebih awal');

  const CheckoutCorrectionType(this.value, this.label);

  final String value;
  final String label;
}

class MissingCheckout {
  const MissingCheckout({
    required this.id,
    required this.checkInAt,
    required this.statusApproval,
    this.correctionStatus,
    this.correctionAdminNote,
  });

  final int id;
  final String checkInAt;
  final String? statusApproval;
  final String? correctionStatus;
  final String? correctionAdminNote;

  bool get isAttendancePending =>
      _isStatus(statusApproval, const {'pending', 'menunggu', 'in_review'});

  bool get isAttendanceApproved =>
      _isStatus(statusApproval, const {'approved', 'disetujui'});

  bool get isCorrectionPending =>
      _isStatus(correctionStatus, const {'pending', 'menunggu', 'in_review'});

  bool get isCorrectionRejected =>
      _isStatus(correctionStatus, const {'rejected', 'ditolak'});

  bool get canSubmitCorrection =>
      isAttendanceApproved &&
      (correctionStatus == null ||
          correctionStatus!.trim().isEmpty ||
          isCorrectionRejected);

  MissingCheckout copyWith({
    String? correctionStatus,
    String? correctionAdminNote,
  }) => MissingCheckout(
    id: id,
    checkInAt: checkInAt,
    statusApproval: statusApproval,
    correctionStatus: correctionStatus ?? this.correctionStatus,
    correctionAdminNote: correctionAdminNote ?? this.correctionAdminNote,
  );

  static bool _isStatus(String? value, Set<String> statuses) =>
      statuses.contains(value?.toLowerCase().trim());

  factory MissingCheckout.fromJson(Map<String, dynamic> json) {
    final id = int.tryParse(json['id']?.toString() ?? '');
    final checkInAt = json['check_in_at']?.toString();
    if (id == null || id <= 0 || checkInAt == null || checkInAt.isEmpty) {
      throw const FormatException(
        'Kasus checkout harus memiliki id dan check_in_at dari server.',
      );
    }

    final nestedCorrection =
        json['checkout_correction'] ??
        json['checkout_correction_request'] ??
        json['latest_checkout_correction'] ??
        json['correction'];
    final correction = nestedCorrection is Map
        ? Map<String, dynamic>.from(nestedCorrection)
        : null;
    final hasCorrection =
        nestedCorrection != null ||
        json['has_checkout_correction'] == true ||
        json['checkout_correction_exists'] == true;
    final correctionStatus =
        correction?['status_approval']?.toString() ??
        correction?['status']?.toString() ??
        json['checkout_correction_status']?.toString() ??
        json['correction_status']?.toString() ??
        json['status_koreksi']?.toString() ??
        (hasCorrection ? 'pending' : null);

    return MissingCheckout(
      id: id,
      checkInAt: checkInAt,
      statusApproval: json['status_approval']?.toString(),
      correctionStatus: correctionStatus,
      correctionAdminNote:
          correction?['catatan_admin']?.toString() ??
          json['checkout_correction_catatan_admin']?.toString() ??
          json['correction_catatan_admin']?.toString() ??
          (correctionStatus != null ? json['catatan_admin']?.toString() : null),
    );
  }
}
