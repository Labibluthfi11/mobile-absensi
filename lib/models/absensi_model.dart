import 'dart:convert';
import 'package:absensi_app/core/constants/api_constants.dart';

class AttendanceShiftSnapshot {
  const AttendanceShiftSnapshot({
    this.name,
    this.startsAt,
    this.endsAt,
    this.breakStartsAt,
    this.breakEndsAt,
    this.crossesMidnight,
  });

  final String? name;
  final String? startsAt;
  final String? endsAt;
  final String? breakStartsAt;
  final String? breakEndsAt;
  final bool? crossesMidnight;

  factory AttendanceShiftSnapshot.fromJson(Map<String, dynamic> json) {
    final crossesMidnight = json['crosses_midnight'];
    return AttendanceShiftSnapshot(
      name: json['name']?.toString(),
      startsAt: json['starts_at']?.toString(),
      endsAt: json['ends_at']?.toString(),
      breakStartsAt: json['break_starts_at']?.toString(),
      breakEndsAt: json['break_ends_at']?.toString(),
      crossesMidnight: crossesMidnight is bool
          ? crossesMidnight
          : crossesMidnight == 1 || crossesMidnight == '1'
          ? true
          : crossesMidnight == 0 || crossesMidnight == '0'
          ? false
          : null,
    );
  }
}

class AttendancePaySchemeSnapshot {
  const AttendancePaySchemeSnapshot({
    this.name,
    this.dailySalary,
    this.standardWorkMinutes,
    this.lateRoundingMinutes,
    this.overtimeRoundingMinutes,
  });

  final String? name;
  final double? dailySalary;
  final int? standardWorkMinutes;
  final int? lateRoundingMinutes;
  final int? overtimeRoundingMinutes;

  factory AttendancePaySchemeSnapshot.fromJson(Map<String, dynamic> json) {
    return AttendancePaySchemeSnapshot(
      name: json['name']?.toString(),
      dailySalary: double.tryParse(json['daily_salary']?.toString() ?? ''),
      standardWorkMinutes:
          int.tryParse(json['standard_work_minutes']?.toString() ?? ''),
      lateRoundingMinutes:
          int.tryParse(json['late_rounding_minutes']?.toString() ?? ''),
      overtimeRoundingMinutes:
          int.tryParse(json['overtime_rounding_minutes']?.toString() ?? ''),
    );
  }
}

class AttendancePayrollSnapshot {
  const AttendancePayrollSnapshot({this.shift, this.payScheme});

  final AttendanceShiftSnapshot? shift;
  final AttendancePaySchemeSnapshot? payScheme;

  factory AttendancePayrollSnapshot.fromJson(Map<String, dynamic> json) {
    final shift = json['shift'];
    final payScheme = json['pay_scheme'];
    return AttendancePayrollSnapshot(
      shift: shift is Map
          ? AttendanceShiftSnapshot.fromJson(Map<String, dynamic>.from(shift))
          : null,
      payScheme: payScheme is Map
          ? AttendancePaySchemeSnapshot.fromJson(
              Map<String, dynamic>.from(payScheme),
            )
          : null,
    );
  }
}

class Absensi {
  // Helper to fix URLs
  static String? _fixUrl(String? url) {
    if (url == null || url.isEmpty || url.startsWith('http')) return url;

    // BASE_URL in constants includes '/api/v1/', we need to strip it to get the domain root
    // Example BASE_URL: 'https://absensi.anselmudaberkarya.my.id/api/v1/'
    // Target domain root: 'https://absensi.anselmudaberkarya.my.id/'
    final baseUrl = ApiConstants.BASE_URL.replaceAll('/api/v1/', '/');

    return '$baseUrl${url.startsWith('/') ? url.substring(1) : url}';
  }

  final int id;
  final int userId;
  final String status;
  final String? checkInAt;
  final String? checkOutAt;
  final String? lokasiMasuk;
  final String? lokasiPulang;
  final String? fotoMasuk;
  final String? fotoPulang;
  final String? tipe;
  final String? createdAt;
  final String? updatedAt;
  final int? workShiftId;
  final int? paySchemeId;
  final AttendancePayrollSnapshot? payrollSnapshot;

  final String? fileBukti;
  final bool? hasApprovalRequest;
  final Map<String, dynamic>? approval;
  final String? statusApproval;
  final String? catatanAdmin;
  final String? keterangan;
  final String? submissionType;
  final String? jamPulangRencana;

  final String? lemburStart;
  final String? lemburEnd;
  final bool? lemburRest;
  final String? lemburKeterangan;

  final String? fotoMasukUrl;
  final String? fotoPulangUrl;
  final String? fileBuktiUrl;

  final int? currentApprovalLevel;
  final Map<String, dynamic>? workflowStatus;
  final String? rejectedBy;

  // Keterlambatan
  final int? lateMinutes;
  final String? lateDurationText;

  // 🆕 Field Gaji
  final int? roundedLateMinutes;
  final double? baseSalary;
  final double? overtimeSalary;
  final double? latePenalty;
  final double? finalSalary;
  final String? formattedBaseSalary;
  final String? formattedOvertimeSalary;
  final String? formattedLatePenalty;
  final String? formattedFinalSalary;

  Absensi({
    required this.id,
    required this.userId,
    required this.status,
    this.checkInAt,
    this.checkOutAt,
    this.lokasiMasuk,
    this.lokasiPulang,
    this.fotoMasuk,
    this.fotoPulang,
    this.tipe,
    this.createdAt,
    this.updatedAt,
    this.workShiftId,
    this.paySchemeId,
    this.payrollSnapshot,
    this.fileBukti,
    this.hasApprovalRequest,
    this.approval,
    this.statusApproval,
    this.catatanAdmin,
    this.keterangan,
    this.submissionType,
    this.jamPulangRencana,
    this.lemburStart,
    this.lemburEnd,
    this.lemburRest,
    this.lemburKeterangan,
    this.fotoMasukUrl,
    this.fotoPulangUrl,
    this.fileBuktiUrl,
    this.currentApprovalLevel,
    this.workflowStatus,
    this.rejectedBy,
    this.lateMinutes,
    this.lateDurationText,
    this.roundedLateMinutes,
    this.baseSalary,
    this.overtimeSalary,
    this.latePenalty,
    this.finalSalary,
    this.formattedBaseSalary,
    this.formattedOvertimeSalary,
    this.formattedLatePenalty,
    this.formattedFinalSalary,
  });

  Absensi copyWith({
    int? id,
    int? userId,
    String? status,
    String? statusApproval,
    Map<String, dynamic>? workflowStatus,
    String? rejectedBy,
    String? checkInAt,
    String? checkOutAt,
    String? lokasiMasuk,
    String? lokasiPulang,
    String? fotoMasuk,
    String? fotoPulang,
    String? tipe,
    String? createdAt,
    String? updatedAt,
    int? workShiftId,
    int? paySchemeId,
    AttendancePayrollSnapshot? payrollSnapshot,
    String? fileBukti,
    bool? hasApprovalRequest,
    Map<String, dynamic>? approval,
    String? catatanAdmin,
    String? keterangan,
    String? submissionType,
    String? jamPulangRencana,
    String? lemburStart,
    String? lemburEnd,
    bool? lemburRest,
    String? lemburKeterangan,
    String? fotoMasukUrl,
    String? fotoPulangUrl,
    String? fileBuktiUrl,
    int? currentApprovalLevel,
    int? lateMinutes,
    String? lateDurationText,
    int? roundedLateMinutes,
    double? baseSalary,
    double? overtimeSalary,
    double? latePenalty,
    double? finalSalary,
    String? formattedBaseSalary,
    String? formattedOvertimeSalary,
    String? formattedLatePenalty,
    String? formattedFinalSalary,
  }) {
    return Absensi(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      status: status ?? this.status,
      checkInAt: checkInAt ?? this.checkInAt,
      checkOutAt: checkOutAt ?? this.checkOutAt,
      lokasiMasuk: lokasiMasuk ?? this.lokasiMasuk,
      lokasiPulang: lokasiPulang ?? this.lokasiPulang,
      fotoMasuk: fotoMasuk ?? this.fotoMasuk,
      fotoPulang: fotoPulang ?? this.fotoPulang,
      tipe: tipe ?? this.tipe,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      workShiftId: workShiftId ?? this.workShiftId,
      paySchemeId: paySchemeId ?? this.paySchemeId,
      payrollSnapshot: payrollSnapshot ?? this.payrollSnapshot,
      fileBukti: fileBukti ?? this.fileBukti,
      hasApprovalRequest: hasApprovalRequest ?? this.hasApprovalRequest,
      approval: approval ?? this.approval,
      statusApproval: statusApproval ?? this.statusApproval,
      catatanAdmin: catatanAdmin ?? this.catatanAdmin,
      keterangan: keterangan ?? this.keterangan,
      submissionType: submissionType ?? this.submissionType,
      jamPulangRencana: jamPulangRencana ?? this.jamPulangRencana,
      lemburStart: lemburStart ?? this.lemburStart,
      lemburEnd: lemburEnd ?? this.lemburEnd,
      lemburRest: lemburRest ?? this.lemburRest,
      lemburKeterangan: lemburKeterangan ?? this.lemburKeterangan,
      fotoMasukUrl: fotoMasukUrl ?? this.fotoMasukUrl,
      fotoPulangUrl: fotoPulangUrl ?? this.fotoPulangUrl,
      fileBuktiUrl: fileBuktiUrl ?? this.fileBuktiUrl,
      currentApprovalLevel: currentApprovalLevel ?? this.currentApprovalLevel,
      workflowStatus: workflowStatus ?? this.workflowStatus,
      rejectedBy: rejectedBy ?? this.rejectedBy,
      lateMinutes: lateMinutes ?? this.lateMinutes,
      lateDurationText: lateDurationText ?? this.lateDurationText,
      roundedLateMinutes: roundedLateMinutes ?? this.roundedLateMinutes,
      baseSalary: baseSalary ?? this.baseSalary,
      overtimeSalary: overtimeSalary ?? this.overtimeSalary,
      latePenalty: latePenalty ?? this.latePenalty,
      finalSalary: finalSalary ?? this.finalSalary,
      formattedBaseSalary: formattedBaseSalary ?? this.formattedBaseSalary,
      formattedOvertimeSalary:
          formattedOvertimeSalary ?? this.formattedOvertimeSalary,
      formattedLatePenalty: formattedLatePenalty ?? this.formattedLatePenalty,
      formattedFinalSalary: formattedFinalSalary ?? this.formattedFinalSalary,
    );
  }

  factory Absensi.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic>? parseMap(dynamic value) {
      if (value is Map<String, dynamic>) return value;
      if (value is Map) return Map<String, dynamic>.from(value);
      return null;
    }

    Map<String, dynamic>? parseApproval(dynamic value) {
      if (value is Map<String, dynamic>) return value;
      if (value is Map) return Map<String, dynamic>.from(value);
      return null;
    }

    Map<String, dynamic>? parseWorkflow(dynamic v) {
      if (v == null) return null;
      if (v is Map<String, dynamic>) return v;
      if (v is String && v.isNotEmpty) {
        try {
          return Map<String, dynamic>.from(jsonDecode(v));
        } catch (_) {
          return null;
        }
      }
      return null;
    }

    final approval = parseApproval(json['approval']);
    final payrollSnapshotJson = parseMap(json['payroll_snapshot']);
    final workflowStatus =
        parseWorkflow(json['workflow_status']) ??
        parseWorkflow(approval?['workflow']);
    final hasApprovalRequest = json['has_approval_request'] is bool
        ? json['has_approval_request'] as bool
        : json['has_approval_request'] == 1 ||
              json['has_approval_request'] == '1'
        ? true
        : json['has_approval_request'] == 0 ||
              json['has_approval_request'] == '0'
        ? false
        : null;

    return Absensi(
      id: int.tryParse(json['id'].toString()) ?? 0,
      userId: int.tryParse(json['user_id'].toString()) ?? 0,
      status: json['status']?.toString() ?? '',
      checkInAt: json['check_in_at']?.toString(),
      checkOutAt: json['check_out_at']?.toString(),
      lokasiMasuk: json['lokasi_masuk']?.toString(),
      lokasiPulang: json['lokasi_pulang']?.toString(),
      fotoMasuk: json['foto_masuk']?.toString(),
      fotoPulang: json['foto_pulang']?.toString(),
      tipe: json['tipe']?.toString(),
      createdAt: json['created_at']?.toString(),
      updatedAt: json['updated_at']?.toString(),
      workShiftId: int.tryParse(json['work_shift_id']?.toString() ?? ''),
      paySchemeId: int.tryParse(json['pay_scheme_id']?.toString() ?? ''),
      payrollSnapshot: payrollSnapshotJson == null
          ? null
          : AttendancePayrollSnapshot.fromJson(payrollSnapshotJson),
      fileBukti: json['file_bukti']?.toString(),
      hasApprovalRequest: hasApprovalRequest,
      approval: approval,
      statusApproval:
          approval?['status']?.toString() ??
          json['status_approval']?.toString(),
      catatanAdmin:
          approval?['admin_note']?.toString() ??
          json['catatan_admin']?.toString(),
      submissionType:
          approval?['request_type']?.toString() ??
          json['submission_type']?.toString(),
      jamPulangRencana: json['jam_pulang_rencana']?.toString(),
      keterangan:
          json['keterangan']?.toString() ??
          json['catatan']?.toString() ??
          json['keterangan_izin_sakit']?.toString(),
      lemburStart: json['lembur_start']?.toString(),
      lemburEnd: json['lembur_end']?.toString(),
      lemburRest: json['lembur_rest'] == "1" || json['lembur_rest'] == true,
      lemburKeterangan: json['lembur_keterangan']?.toString(),
      fotoMasukUrl: _fixUrl(json['foto_masuk_url']?.toString()),
      fotoPulangUrl: _fixUrl(json['foto_pulang_url']?.toString()),
      fileBuktiUrl: _fixUrl(json['file_bukti_url']?.toString()),
      currentApprovalLevel: json['current_approval_level'] != null
          ? int.tryParse(json['current_approval_level'].toString())
          : null,
      workflowStatus: workflowStatus,
      rejectedBy: json['rejected_by']?.toString(),
      lateMinutes: json['late_minutes'] != null
          ? int.tryParse(json['late_minutes'].toString()) ?? 0
          : null,
      lateDurationText: json['late_duration_text']?.toString(),
      // 🆕 Parse field gaji
      roundedLateMinutes: json['rounded_late_minutes'] != null
          ? int.tryParse(json['rounded_late_minutes'].toString())
          : null,
      baseSalary: json['base_salary'] != null
          ? double.tryParse(json['base_salary'].toString())
          : null,
      overtimeSalary: json['overtime_salary'] != null
          ? double.tryParse(json['overtime_salary'].toString())
          : null,
      latePenalty: json['late_penalty'] != null
          ? double.tryParse(json['late_penalty'].toString())
          : null,
      finalSalary: json['final_salary'] != null
          ? double.tryParse(json['final_salary'].toString())
          : null,
      formattedBaseSalary: json['formatted_base_salary']?.toString(),
      formattedOvertimeSalary: json['formatted_overtime_salary']?.toString(),
      formattedLatePenalty: json['formatted_late_penalty']?.toString(),
      formattedFinalSalary: json['formatted_final_salary']?.toString(),
    );
  }

  String get pendingBy {
    if (workflowStatus == null) return "-";
    try {
      final pending = workflowStatus!.entries.firstWhere(
        (e) => e.value == "pending",
        orElse: () => const MapEntry("Semua Approver", "done"),
      );
      return pending.key;
    } catch (_) {
      return "-";
    }
  }

  bool get isRejected => statusApproval == "rejected";

  String get approvedBy {
    if (workflowStatus == null) return "-";
    final approved = workflowStatus!.entries.where(
      (e) => e.value == "approved",
    );
    if (approved.isNotEmpty) {
      return approved.last.key;
    }
    return "-";
  }

  bool get isLate => (lateMinutes ?? 0) > 0 && status.toLowerCase() == 'hadir';
}
