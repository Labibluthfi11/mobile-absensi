import 'dart:async';

import 'package:absensi_app/api/api.service.dart';
import 'package:absensi_app/models/salary_slip.dart';
import 'package:absensi_app/screens/home/salary_slip_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  testWidgets('shows loading then lists period, category, and net salary', (
    tester,
  ) async {
    final response = Completer<Map<String, dynamic>>();
    final api = _FakeSalaryApi(
      listLoader: () => response.future,
      detailLoader: (_) async => {'success': true, 'data': _sampleSlip()},
    );

    await tester.pumpWidget(_app(api, const SalarySlipListScreen()));
    await tester.pump();
    expect(find.text('Memuat slip gaji'), findsOneWidget);

    response.complete({
      'success': true,
      'data': <SalarySlip>[_sampleSlip()],
    });
    await tester.pumpAndSettle();

    expect(find.text('01 Okt 2026 - 31 Okt 2026'), findsOneWidget);
    expect(find.text('Freelance'), findsOneWidget);
    expect(find.text('Rp 1.250.000'), findsOneWidget);
  });

  testWidgets('shows an explicit empty state', (tester) async {
    final api = _FakeSalaryApi(
      listLoader: () async => {'success': true, 'data': <SalarySlip>[]},
      detailLoader: (_) async => {'success': true, 'data': _sampleSlip()},
    );

    await tester.pumpWidget(_app(api, const SalarySlipListScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Belum ada slip gaji'), findsOneWidget);
    expect(find.text('Muat ulang'), findsOneWidget);
  });

  testWidgets('shows list errors and retries without treating them as empty', (
    tester,
  ) async {
    var requests = 0;
    final api = _FakeSalaryApi(
      listLoader: () async {
        requests++;
        if (requests == 1) {
          return {
            'success': false,
            'statusCode': 503,
            'message': 'Server sedang tidak tersedia.',
          };
        }
        return {
          'success': true,
          'data': <SalarySlip>[_sampleSlip()],
        };
      },
      detailLoader: (_) async => {'success': true, 'data': _sampleSlip()},
    );

    await tester.pumpWidget(_app(api, const SalarySlipListScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Slip gaji belum dapat dimuat'), findsOneWidget);
    expect(find.text('Server sedang tidak tersedia.'), findsOneWidget);
    expect(find.text('Belum ada slip gaji'), findsNothing);

    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();

    expect(requests, 2);
    expect(find.text('01 Okt 2026 - 31 Okt 2026'), findsOneWidget);
  });

  testWidgets('opens detail by slip ID and displays payroll breakdown', (
    tester,
  ) async {
    int? requestedId;
    final api = _FakeSalaryApi(
      listLoader: () async => {
        'success': true,
        'data': <SalarySlip>[_sampleSlip()],
      },
      detailLoader: (id) async {
        requestedId = id;
        return {'success': true, 'data': _sampleSlip()};
      },
    );

    await tester.pumpWidget(_app(api, const SalarySlipListScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rp 1.250.000'));
    await tester.pumpAndSettle();

    expect(requestedId, 73);
    expect(find.text('Detail Slip Gaji'), findsOneWidget);
    expect(find.text('Rincian penghasilan'), findsOneWidget);
    expect(find.text('Upah pokok'), findsOneWidget);
    expect(find.text('Upah lembur'), findsOneWidget);
    expect(find.text('Potongan telat'), findsOneWidget);
    expect(find.text('Penyesuaian'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();

    expect(find.text('Rincian harian'), findsOneWidget);
    expect(find.text('Hadir'), findsOneWidget);
    expect(find.text('Gaji bersih harian'), findsOneWidget);
  });

  testWidgets('shows a clear forbidden state on detail and can retry', (
    tester,
  ) async {
    var requests = 0;
    final api = _FakeSalaryApi(
      listLoader: () async => {'success': true, 'data': <SalarySlip>[]},
      detailLoader: (id) async {
        requests++;
        if (requests == 1) {
          return {'success': false, 'statusCode': 403, 'message': 'Forbidden'};
        }
        return {'success': true, 'data': _sampleSlip()};
      },
    );

    await tester.pumpWidget(
      _app(api, const SalarySlipDetailScreen(slipId: 73)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Akses slip gaji ditolak (403)'), findsOneWidget);
    expect(
      find.text('Akun ini belum memiliki akses ke slip gaji.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();

    expect(requests, 2);
    expect(find.text('Rincian penghasilan'), findsOneWidget);
  });
}

Widget _app(ApiService api, Widget home) {
  return Provider<ApiService>.value(
    value: api,
    child: MaterialApp(home: home),
  );
}

SalarySlip _sampleSlip() => SalarySlip(
  id: 73,
  periodStart: DateTime(2026, 10, 1),
  periodEnd: DateTime(2026, 10, 31),
  employmentType: 'freelance',
  attendanceDays: 20,
  overtimeMinutes: 90,
  baseSalary: 1000000,
  overtimePay: 250000,
  latePenalty: 5000,
  adjustmentSalary: 5000,
  netSalary: 1250000,
  dailyBreakdown: const [
    SalarySlipDailyBreakdown(
      date: '2026-10-01',
      status: 'hadir',
      baseSalary: 50000,
      latePenalty: 1000,
      overtimePay: 12500,
      adjustmentSalary: 0,
      finalSalary: 61500,
    ),
  ],
);

class _FakeSalaryApi extends ApiService {
  _FakeSalaryApi({required this.listLoader, required this.detailLoader});

  final Future<Map<String, dynamic>> Function() listLoader;
  final Future<Map<String, dynamic>> Function(int id) detailLoader;

  @override
  Future<Map<String, dynamic>> getSalarySlips() => listLoader();

  @override
  Future<Map<String, dynamic>> getSalarySlip(int id) => detailLoader(id);
}
