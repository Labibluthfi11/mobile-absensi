import 'package:absensi_app/models/missing_checkout.dart';
import 'package:absensi_app/services/attendance_flow_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('missing checkout response', () {
    test('parses an empty list', () {
      expect(_parseCases(const []), isEmpty);
    });

    test('parses one record using the server id and check-in timestamp', () {
      final cases = _parseCases([
        {
          'id': 42,
          'check_in_at': '2026-11-08T08:00:00+07:00',
          'status_approval': 'approved',
        },
      ]);

      expect(cases, hasLength(1));
      expect(cases.single.id, 42);
      expect(cases.single.checkInAt, '2026-11-08T08:00:00+07:00');
      expect(cases.single.canSubmitCorrection, isTrue);
    });

    test('parses multiple records with pending and rejected corrections', () {
      final cases = _parseCases([
        {
          'id': 1,
          'check_in_at': '2026-11-07T08:00:00+07:00',
          'status_approval': 'pending',
        },
        {
          'id': 2,
          'check_in_at': '2026-11-06T08:00:00+07:00',
          'status_approval': 'approved',
          'checkout_correction': {'status_approval': 'pending'},
        },
        {
          'id': 3,
          'check_in_at': '2026-11-05T08:00:00+07:00',
          'status_approval': 'approved',
          'checkout_correction': {
            'status_approval': 'rejected',
            'catatan_admin': 'Mohon perjelas jam pulang.',
          },
        },
      ]);

      expect(cases, hasLength(3));
      expect(cases[0].isAttendancePending, isTrue);
      expect(cases[0].canSubmitCorrection, isFalse);
      expect(cases[1].isCorrectionPending, isTrue);
      expect(cases[1].canSubmitCorrection, isFalse);
      expect(cases[2].isCorrectionRejected, isTrue);
      expect(cases[2].correctionAdminNote, 'Mohon perjelas jam pulang.');
      expect(cases[2].canSubmitCorrection, isTrue);
    });
  });

  group('attendance flow policy', () {
    test('supports each checkout correction type', () {
      expect(
        CheckoutCorrectionType.values.map((type) => type.value),
        containsAll(['lupa_absen_pulang', 'pulang_lebih_awal']),
      );
    });

    test(
      'validates checkout time, minimum description, and required proof',
      () {
        expect(isValid24HourTime('07:05'), isTrue);
        expect(isValid24HourTime('24:00'), isFalse);
        expect(isValid24HourTime('7:05'), isFalse);
        expect(
          validateCheckoutCorrection(
            time: '7:05',
            description: 'alasan cukup',
            hasProof: true,
          ),
          isNotNull,
        );
        expect(
          validateCheckoutCorrection(
            time: '17:05',
            description: '1234',
            hasProof: true,
          ),
          isNotNull,
        );
        expect(
          validateCheckoutCorrection(
            time: '17:05',
            description: 'alasan',
            hasProof: true,
          ),
          isNull,
        );
        expect(
          validateCheckoutCorrection(
            time: '17:05',
            description: 'alasan',
            hasProof: false,
          ),
          isNotNull,
          reason: 'Missing proof should be rejected.',
        );
      },
    );

    test('includes backend validation details in the visible error', () {
      expect(
        backendFlowErrorMessage(const {
          'message': 'The given data was invalid.',
          'data': {
            'errors': {
              'jam_pulang_rencana': ['Jam pulang tidak valid.'],
            },
          },
        }, fallback: 'Gagal'),
        'The given data was invalid.\nJam pulang tidak valid.',
      );
    });
  });
}

List<MissingCheckout> _parseCases(List<Map<String, dynamic>> data) =>
    data.map(MissingCheckout.fromJson).toList();
