import 'package:absensi_app/models/absensi_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Absensi payroll snapshot parsing', () {
    test('parses shift and pay scheme snapshot fields', () {
      final absensi = Absensi.fromJson({
        'id': 12,
        'user_id': 3,
        'status': 'hadir',
        'work_shift_id': '4',
        'pay_scheme_id': 2,
        'payroll_snapshot': {
          'shift': {
            'name': 'Shift Malam',
            'starts_at': '20:00',
            'ends_at': '05:00',
            'break_starts_at': '00:00',
            'break_ends_at': '00:30',
            'crosses_midnight': true,
          },
          'pay_scheme': {
            'name': 'Upah Harian',
            'daily_salary': '175000.00',
            'standard_work_minutes': 480,
            'late_rounding_minutes': 15,
            'overtime_rounding_minutes': 30,
          },
        },
      });

      expect(absensi.workShiftId, 4);
      expect(absensi.paySchemeId, 2);
      expect(absensi.payrollSnapshot?.shift?.name, 'Shift Malam');
      expect(absensi.payrollSnapshot?.shift?.startsAt, '20:00');
      expect(absensi.payrollSnapshot?.shift?.endsAt, '05:00');
      expect(absensi.payrollSnapshot?.shift?.breakStartsAt, '00:00');
      expect(absensi.payrollSnapshot?.shift?.breakEndsAt, '00:30');
      expect(absensi.payrollSnapshot?.shift?.crossesMidnight, isTrue);
      expect(absensi.payrollSnapshot?.payScheme?.name, 'Upah Harian');
      expect(absensi.payrollSnapshot?.payScheme?.dailySalary, 175000);
      expect(absensi.payrollSnapshot?.payScheme?.standardWorkMinutes, 480);
      expect(absensi.payrollSnapshot?.payScheme?.lateRoundingMinutes, 15);
      expect(absensi.payrollSnapshot?.payScheme?.overtimeRoundingMinutes, 30);
    });

    test('keeps old attendance compatible when payroll data is absent', () {
      final absensi = Absensi.fromJson({
        'id': 13,
        'user_id': 3,
        'status': 'hadir',
        'base_salary': '150000',
        'late_penalty': '5000',
        'final_salary': '145000',
      });

      expect(absensi.workShiftId, isNull);
      expect(absensi.paySchemeId, isNull);
      expect(absensi.payrollSnapshot, isNull);
      expect(absensi.baseSalary, 150000);
      expect(absensi.latePenalty, 5000);
      expect(absensi.finalSalary, 145000);
    });

    test('parses separate overtime salary fields', () {
      final absensi = Absensi.fromJson({
        'id': 15,
        'user_id': 3,
        'status': 'hadir',
        'overtime_salary': '30000',
        'formatted_overtime_salary': 'Rp 30.000',
      });

      expect(absensi.overtimeSalary, 30000);
      expect(absensi.formattedOvertimeSalary, 'Rp 30.000');
    });

    test('ignores malformed optional payroll fields safely', () {
      final absensi = Absensi.fromJson({
        'id': 14,
        'user_id': 3,
        'status': 'hadir',
        'work_shift_id': 'unknown',
        'pay_scheme_id': null,
        'payroll_snapshot': {
          'shift': 'invalid',
          'pay_scheme': {
            'daily_salary': 'not-a-number',
            'standard_work_minutes': 'invalid',
          },
        },
      });

      expect(absensi.workShiftId, isNull);
      expect(absensi.paySchemeId, isNull);
      expect(absensi.payrollSnapshot?.shift, isNull);
      expect(absensi.payrollSnapshot?.payScheme?.dailySalary, isNull);
      expect(absensi.payrollSnapshot?.payScheme?.standardWorkMinutes, isNull);
    });
  });
}
