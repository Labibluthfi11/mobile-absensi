import 'package:absensi_app/api/api.service.dart';
import 'package:absensi_app/models/absensi_model.dart';
import 'package:absensi_app/providers/absensi_provider.dart';
import 'package:absensi_app/providers/auth_provider.dart';
import 'package:absensi_app/screens/home/attendance_history_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  testWidgets('shows an explicit historical request as pending', (
    tester,
  ) async {
    final absensi = Absensi.fromJson({
      'id': 42,
      'user_id': 7,
      'status': 'hadir',
      'tipe': 'lupa_keduanya',
      'status_approval': 'pending',
      'has_approval_request': true,
      'approval': {
        'request_type': 'pengajuan_lampau',
        'status': 'pending',
        'workflow': {'supervisor': 'pending'},
      },
      'check_in_at': '2026-10-12T08:00:00',
      'check_out_at': '2026-10-12T17:00:00',
    });

    await _pumpHistory(tester, [absensi]);

    expect(find.text('DI PROSES'), findsOneWidget);
    expect(find.text('HADIR'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shows a past overtime request waiting for approval', (
    tester,
  ) async {
    final absensi = Absensi.fromJson({
      'id': 47,
      'user_id': 7,
      'status': 'hadir',
      'tipe': 'lembur',
      'submission_type': 'lembur_lampau',
      'status_approval': 'pending',
      'has_approval_request': true,
      'approval': {
        'request_type': 'lembur_lampau',
        'status': 'pending',
        'workflow': {'supervisor': 'pending'},
      },
      'check_in_at': '2026-10-12T08:00:00',
      'check_out_at': '2026-10-12T17:00:00',
      'lembur_start': '17:00',
      'lembur_end': '19:00',
      'lembur_keterangan': 'Menyelesaikan laporan',
    });

    await _pumpHistory(tester, [absensi]);

    expect(find.text('MENUNGGU APPROVAL'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shows a pending checkout as closed without final salary', (
    tester,
  ) async {
    final absensi = Absensi.fromJson({
      'id': 51,
      'user_id': 7,
      'status': 'hadir',
      'status_approval': 'pending',
      'check_in_at': '2026-10-10T08:00:00',
      'check_out_at': '2026-10-10T10:30:00',
      'final_salary': 150000,
      'formatted_final_salary': 'Rp 150.000',
    });

    await _pumpHistory(tester, [absensi]);

    expect(absensi.checkOutAt, isNotNull);
    expect(find.text('MENUNGGU APPROVAL'), findsOneWidget);
    expect(find.text('Rp 150.000'), findsNothing);
    expect(find.text('Gaji Bersih'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shows historical attendance approved after admin approval', (
    tester,
  ) async {
    final absensi = Absensi.fromJson({
      'id': 42,
      'user_id': 7,
      'status': 'hadir',
      'tipe': 'lupa_keduanya',
      'status_approval': 'approved',
      'has_approval_request': true,
      'approval': {'request_type': 'pengajuan_lampau', 'status': 'approved'},
      'check_in_at': '2026-10-12T08:00:00',
      'check_out_at': '2026-10-12T17:00:00',
    });

    await _pumpHistory(tester, [absensi]);

    expect(find.text('DISETUJUI'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'does not show validation for regular attendance with stale legacy statuses',
    (tester) async {
      final absensi = Absensi.fromJson({
        'id': 42,
        'user_id': 7,
        'status': 'hadir',
        'status_approval': 'pending',
        'has_approval_request': false,
        'approval': null,
        'check_in_at': '2026-10-12T08:00:00',
        'workflow_status': {
          'supervisor': 'pending',
          'manager': 'pending',
          'hrga': 'pending',
        },
      });

      await _pumpHistory(tester, [absensi]);

      expect(find.text('Proses Validasi:'), findsNothing);
      expect(find.text('DI PROSES'), findsNothing);
      expect(find.text('HADIR'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('does not infer an approval request from legacy status alone', (
    tester,
  ) async {
    final absensi = Absensi.fromJson({
      'id': 45,
      'user_id': 7,
      'status': 'hadir',
      'status_approval': 'pending',
      'check_in_at': '2026-10-12T08:00:00',
      'workflow_status': {'supervisor': 'pending'},
    });

    await _pumpHistory(tester, [absensi]);

    expect(find.text('Proses Validasi:'), findsNothing);
    expect(find.text('DI PROSES'), findsNothing);
    expect(find.text('HADIR'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('does not assume an izin record without request is pending', (
    tester,
  ) async {
    final absensi = Absensi.fromJson({
      'id': 43,
      'user_id': 7,
      'status': 'izin',
      'check_in_at': '2026-10-12T08:00:00',
      'workflow_status': {'supervisor': 'pending', 'manager': 'pending'},
    });

    await _pumpHistory(tester, [absensi]);

    expect(find.text('Proses Validasi:'), findsNothing);
    expect(find.text('DI PROSES'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shows validation for a real pending half-day request', (
    tester,
  ) async {
    final absensi = Absensi.fromJson({
      'id': 44,
      'user_id': 7,
      'status': 'izin',
      'submission_type': 'izin_pulang_cepat',
      'status_approval': 'pending',
      'has_approval_request': true,
      'approval': {
        'request_type': 'izin_pulang_cepat',
        'status': 'pending',
        'workflow': {'supervisor': 'pending'},
      },
      'check_in_at': '2026-10-12T08:00:00',
      'workflow_status': {'supervisor': 'pending'},
    });

    await _pumpHistory(tester, [absensi]);

    expect(find.text('Proses Validasi:'), findsOneWidget);
    expect(find.text('MENUNGGU APPROVAL'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shows backend shift and salary details in attendance history', (
    tester,
  ) async {
    final absensi = Absensi.fromJson({
      'id': 46,
      'user_id': 7,
      'status': 'hadir',
      'check_in_at': '2026-10-12T20:00:00',
      'check_out_at': '2026-10-13T05:00:00',
      'payroll_snapshot': {
        'shift': {
          'name': 'Shift Malam',
          'starts_at': '20:00',
          'ends_at': '05:00',
          'crosses_midnight': true,
        },
        'pay_scheme': {'name': 'Skema Harian', 'daily_salary': 175000},
      },
      'base_salary': 175000,
      'late_penalty': 10000,
      'final_salary': 165000,
      'formatted_base_salary': 'Rp 175.000',
      'formatted_late_penalty': 'Rp 10.000',
      'formatted_final_salary': 'Rp 165.000',
      'lembur_start': '18:00',
      'lembur_end': '20:00',
      'lembur_keterangan': 'Penyelesaian pekerjaan',
    });

    await _pumpHistory(tester, [absensi]);

    expect(find.text('Shift Malam'), findsOneWidget);
    expect(find.textContaining('hari berikutnya'), findsOneWidget);
    expect(find.text('Skema Harian · Rp 175.000'), findsOneWidget);
    expect(find.text('Gaji Pokok'), findsOneWidget);
    expect(find.text('Gaji Bersih'), findsOneWidget);
    expect(find.text('Rp 165.000'), findsOneWidget);
    expect(find.text('18:00 – 20:00'), findsOneWidget);
    expect(find.text('Penyelesaian pekerjaan'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}

Future<void> _pumpHistory(WidgetTester tester, List<Absensi> records) async {
  SharedPreferences.setMockInitialValues({});
  final api = _HistoryApiService(records);
  final auth = AuthProvider(apiService: api, storage: _TestSecureStorage());
  await auth.initializationFuture;
  final attendance = AbsensiProvider(apiService: api);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApiService>.value(value: api),
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<AbsensiProvider>.value(value: attendance),
      ],
      child: const MaterialApp(home: AttendanceHistoryScreen()),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

class _TestSecureStorage extends FlutterSecureStorage {
  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    return key == 'auth_token' ? 'test-token' : null;
  }
}

class _HistoryApiService extends ApiService {
  _HistoryApiService(this.records)
    : super(dio: Dio(), storage: _TestSecureStorage());

  final List<Absensi> records;

  @override
  Future<List<Absensi>> getHistoryAbsensi({
    String? searchDate,
    int? month,
    int? year,
  }) async {
    return records;
  }
}
