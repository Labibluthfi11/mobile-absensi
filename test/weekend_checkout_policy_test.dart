import 'package:absensi_app/models/absensi_model.dart';
import 'package:absensi_app/services/attendance_flow_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('weekend checkout policy', () {
    test('uses the check-in date in Asia/Jakarta for weekend detection', () {
      expect(isWeekendAttendance('2026-10-09T18:00:00Z'), isTrue);
      expect(isWeekendAttendance('2026-10-11T00:30:00+09:00'), isTrue);
      expect(isWeekendAttendance('2026-10-12T08:00:00'), isFalse);
    });

    test('does not apply an elapsed-time block to short weekend checkouts', () {
      final checkIn = DateTime.parse('2026-10-10T08:00:00');
      final checkedAt = DateTime.parse('2026-10-10T10:30:00');
      final attendance = Absensi(
        id: 1,
        userId: 7,
        status: 'hadir',
        checkInAt: checkIn.toIso8601String(),
      );

      expect(
        checkedAt.difference(checkIn),
        const Duration(hours: 2, minutes: 30),
      );
      expect(isWeekendAttendance(attendance.checkInAt), isTrue);
      expect(canSubmitCheckout(attendance), isTrue);
    });

    test('blocks duplicate checkout attempts', () {
      final attendance = Absensi(
        id: 1,
        userId: 7,
        status: 'hadir',
        checkInAt: '2026-10-12T08:00:00',
        checkOutAt: '2026-10-12T17:00:00',
      );

      expect(canSubmitCheckout(attendance), isFalse);
    });

    test('shows pending approval and prefers the API message', () {
      expect(
        checkoutSuccessMessage(
          statusApproval: 'pending',
          responseMessage: 'Checkout berhasil dicatat.',
        ),
        'Checkout berhasil dicatat.\n'
        'Absen pulang sudah tercatat dan menunggu persetujuan atasan.',
      );
      expect(
        checkoutSuccessMessage(
          statusApproval: 'approved',
          responseMessage: 'Checkout disetujui.',
        ),
        'Checkout disetujui.',
      );
    });
  });
}
