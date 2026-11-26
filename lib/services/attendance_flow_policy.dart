import '../models/absensi_model.dart';

bool isValid24HourTime(String value) =>
    RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(value);

String? validateCheckoutCorrection({
  required String time,
  required String description,
  required bool hasProof,
}) {
  if (!isValid24HourTime(time)) return 'Pilih jam pulang dengan format HH:mm.';
  if (description.trim().length < 5) {
    return 'Keterangan minimal 5 karakter.';
  }
  if (!hasProof) return 'Foto bukti wajib diunggah.';
  return null;
}

String backendFlowErrorMessage(
  Map<String, dynamic> result, {
  required String fallback,
}) {
  final message = result['message']?.toString();
  final response = result['data'];
  final errors = response is Map ? response['errors'] : null;
  final details = <String>[];
  if (errors is Map) {
    for (final entry in errors.entries) {
      final values = entry.value is Iterable
          ? (entry.value as Iterable).map((value) => value.toString())
          : [entry.value.toString()];
      details.addAll(
        values.map((value) => value.trim()).where((v) => v.isNotEmpty),
      );
    }
  }
  final parts = <String>[
    if (message != null && message.trim().isNotEmpty) message.trim(),
    ...details.where((detail) => detail != message?.trim()),
  ];
  return parts.isEmpty ? fallback : parts.join('\n');
}

bool canResubmitHalfDay(Absensi absensi) =>
    absensi.submissionType?.toLowerCase().trim() == 'izin_pulang_cepat' &&
    absensi.statusApproval?.toLowerCase().trim() == 'rejected';

bool canSubmitHalfDay({required bool hasCheckedInToday}) => hasCheckedInToday;
