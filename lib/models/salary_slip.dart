class SalarySlip {
  const SalarySlip({
    required this.id,
    required this.periodStart,
    required this.periodEnd,
    required this.employmentType,
    required this.attendanceDays,
    required this.overtimeMinutes,
    required this.dailyBreakdown,
    this.baseSalary,
    this.overtimePay,
    this.latePenalty,
    this.adjustmentSalary,
    this.netSalary,
    this.issuedAt,
  });

  final int id;
  final DateTime periodStart;
  final DateTime periodEnd;
  final String employmentType;
  final int attendanceDays;
  final int overtimeMinutes;
  final double? baseSalary;
  final double? overtimePay;
  final double? latePenalty;
  final double? adjustmentSalary;
  final double? netSalary;
  final List<SalarySlipDailyBreakdown> dailyBreakdown;
  final DateTime? issuedAt;

  factory SalarySlip.fromJson(Map<String, dynamic> json) {
    final rawBreakdown = json['daily_breakdown'];
    if (rawBreakdown is! List) {
      throw const FormatException(
        'Rincian harian slip gaji tidak valid.',
      );
    }

    return SalarySlip(
      id: _requiredInteger(json['id'], 'id'),
      periodStart: _requiredDate(json['period_start'], 'period_start'),
      periodEnd: _requiredDate(json['period_end'], 'period_end'),
      employmentType: _requiredString(json['employment_type'], 'employment_type'),
      attendanceDays: _requiredInteger(json['attendance_days'], 'attendance_days'),
      overtimeMinutes: _requiredInteger(
        json['overtime_minutes'],
        'overtime_minutes',
      ),
      baseSalary: _optionalAmount(json['base_salary'], 'base_salary'),
      overtimePay: _optionalAmount(json['overtime_pay'], 'overtime_pay'),
      latePenalty: _optionalAmount(json['late_penalty'], 'late_penalty'),
      adjustmentSalary: _optionalAmount(
        json['adjustment_salary'],
        'adjustment_salary',
      ),
      netSalary: _optionalAmount(json['net_salary'], 'net_salary'),
      dailyBreakdown: rawBreakdown.map((item) {
        if (item is! Map) {
          throw const FormatException(
            'Item rincian harian slip gaji harus berupa objek.',
          );
        }
        return SalarySlipDailyBreakdown.fromJson(
          Map<String, dynamic>.from(item),
        );
      }).toList(),
      issuedAt: _optionalDate(json['issued_at'], 'issued_at'),
    );
  }
}

class SalarySlipDailyBreakdown {
  const SalarySlipDailyBreakdown({
    this.date,
    this.status,
    this.baseSalary,
    this.latePenalty,
    this.overtimePay,
    this.adjustmentSalary,
    this.finalSalary,
  });

  final String? date;
  final String? status;
  final double? baseSalary;
  final double? latePenalty;
  final double? overtimePay;
  final double? adjustmentSalary;
  final double? finalSalary;

  factory SalarySlipDailyBreakdown.fromJson(Map<String, dynamic> json) {
    return SalarySlipDailyBreakdown(
      date: json['date']?.toString(),
      status: json['status']?.toString(),
      baseSalary: _optionalAmount(json['base_salary'], 'base_salary'),
      latePenalty: _optionalAmount(json['late_penalty'], 'late_penalty'),
      overtimePay: _optionalAmount(json['overtime_pay'], 'overtime_pay'),
      adjustmentSalary: _optionalAmount(
        json['adjustment_salary'],
        'adjustment_salary',
      ),
      finalSalary: _optionalAmount(json['final_salary'], 'final_salary'),
    );
  }
}

int _requiredInteger(Object? value, String field) {
  if (value is int) return value;
  if (value is num && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  if (value is String) {
    final parsed = num.tryParse(value.trim());
    if (parsed != null &&
        parsed.isFinite &&
        parsed == parsed.roundToDouble()) {
      return parsed.toInt();
    }
  }
  throw FormatException('Field $field pada slip gaji tidak valid.');
}

String _requiredString(Object? value, String field) {
  if (value is String && value.trim().isNotEmpty) return value;
  throw FormatException('Field $field pada slip gaji tidak valid.');
}

double? _optionalAmount(Object? value, String field) {
  if (value == null) return null;
  if (value is num && value.isFinite) return value.toDouble();
  if (value is String) {
    final parsed = double.tryParse(value.trim());
    if (parsed != null && parsed.isFinite) return parsed;
  }
  throw FormatException('Nominal $field pada slip gaji tidak valid.');
}

DateTime _requiredDate(Object? value, String field) {
  final parsed = _optionalDate(value, field);
  if (parsed != null) return parsed;
  throw FormatException('Tanggal $field pada slip gaji tidak valid.');
}

DateTime? _optionalDate(Object? value, String field) {
  if (value == null) return null;
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed;
  }
  throw FormatException('Tanggal $field pada slip gaji tidak valid.');
}
