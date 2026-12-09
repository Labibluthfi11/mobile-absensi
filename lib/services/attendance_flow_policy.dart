import '../models/absensi_model.dart';

DateTime? attendanceDateInJakarta(String? checkInAt) {
  if (checkInAt == null || checkInAt.trim().isEmpty) return null;

  final parsed = DateTime.tryParse(checkInAt);
  if (parsed == null) return null;

  final hasTimezone = RegExp(
    r'(?:[zZ]|[+-]\d{2}(?::?\d{2})?)$',
  ).hasMatch(checkInAt);
  final jakartaTime = hasTimezone
      ? parsed.toUtc().add(const Duration(hours: 7))
      : parsed;
  return DateTime.utc(jakartaTime.year, jakartaTime.month, jakartaTime.day);
}

bool isWeekendAttendance(String? checkInAt) {
  final date = attendanceDateInJakarta(checkInAt);
  return date != null &&
      (date.weekday == DateTime.saturday || date.weekday == DateTime.sunday);
}

bool hasAlreadyCheckedOut(Absensi? absensi) =>
    absensi?.checkOutAt?.trim().isNotEmpty == true;

bool canSubmitCheckout(Absensi? absensi) => !hasAlreadyCheckedOut(absensi);

String checkoutSuccessMessage({
  required String? statusApproval,
  String? responseMessage,
}) {
  final message = responseMessage?.trim();
  final hasResponseMessage = message != null && message.isNotEmpty;
  if (statusApproval?.toLowerCase().trim() == 'pending') {
    return [
      if (hasResponseMessage) message,
      'Absen pulang sudah tercatat dan menunggu persetujuan atasan.',
    ].join('\n');
  }
  return hasResponseMessage ? message : 'Absen pulang berhasil dicatat.';
}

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
