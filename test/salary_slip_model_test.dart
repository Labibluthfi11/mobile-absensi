import 'package:absensi_app/models/salary_slip.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses slip amounts from numeric and string values', () {
    final slip = SalarySlip.fromJson({
      'id': '31',
      'period_start': '2026-10-01',
      'period_end': '2026-10-31',
      'employment_type': 'freelance',
      'attendance_days': '20',
      'overtime_minutes': 90,
      'base_salary': 1000000,
      'overtime_pay': '250000.50',
      'late_penalty': '1000',
      'adjustment_salary': -500,
      'net_salary': '1248500.5',
      'daily_breakdown': [
        {
          'date': '2026-10-01',
          'status': 'hadir',
          'base_salary': '50000',
          'late_penalty': 1000,
          'overtime_pay': '12500',
          'adjustment_salary': '0',
          'final_salary': 61500,
        },
      ],
      'issued_at': '2026-11-01T10:00:00+07:00',
    });

    expect(slip.id, 31);
    expect(slip.periodStart, DateTime(2026, 10, 1));
    expect(slip.periodEnd, DateTime(2026, 10, 31));
    expect(slip.employmentType, 'freelance');
    expect(slip.attendanceDays, 20);
    expect(slip.overtimeMinutes, 90);
    expect(slip.baseSalary, 1000000);
    expect(slip.overtimePay, 250000.5);
    expect(slip.latePenalty, 1000);
    expect(slip.adjustmentSalary, -500);
    expect(slip.netSalary, 1248500.5);
    expect(slip.issuedAt, DateTime.parse('2026-11-01T10:00:00+07:00'));

    final day = slip.dailyBreakdown.single;
    expect(day.date, '2026-10-01');
    expect(day.status, 'hadir');
    expect(day.baseSalary, 50000);
    expect(day.latePenalty, 1000);
    expect(day.overtimePay, 12500);
    expect(day.adjustmentSalary, 0);
    expect(day.finalSalary, 61500);
  });

  test('accepts nullable amounts but rejects malformed non-null amounts', () {
    final slip = SalarySlip.fromJson({
      'id': 32,
      'period_start': '2026-10-01',
      'period_end': '2026-10-31',
      'employment_type': 'borongan',
      'attendance_days': 0,
      'overtime_minutes': 0,
      'base_salary': null,
      'overtime_pay': null,
      'late_penalty': null,
      'adjustment_salary': null,
      'net_salary': null,
      'daily_breakdown': [],
      'issued_at': null,
    });
    expect(slip.baseSalary, isNull);
    expect(slip.dailyBreakdown, isEmpty);

    expect(
      () => SalarySlip.fromJson({
        'id': 33,
        'period_start': '2026-10-01',
        'period_end': '2026-10-31',
        'employment_type': 'freelance',
        'attendance_days': 1,
        'overtime_minutes': 0,
        'base_salary': 'not-a-number',
        'daily_breakdown': [],
      }),
      throwsFormatException,
    );
  });
}
