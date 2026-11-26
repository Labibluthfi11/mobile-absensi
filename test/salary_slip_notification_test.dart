import 'package:absensi_app/api/api.service.dart';
import 'package:absensi_app/models/notification_model.dart';
import 'package:absensi_app/models/salary_slip.dart';
import 'package:absensi_app/pages/notifications_page.dart';
import 'package:absensi_app/providers/absensi_provider.dart';
import 'package:absensi_app/screens/home/salary_slip_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  testWidgets('opens and reloads the detail for a salary slip notification', (
    tester,
  ) async {
    final notification = _salaryNotification(targetId: 73);
    final api = _NotificationApi(
      notifications: [notification],
      detailResponse: {'success': true, 'data': _sampleSlip()},
    );

    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Slip gaji siap'));
    await tester.pumpAndSettle();

    expect(api.requestedSlipIds, [73]);
    expect(find.byType(SalarySlipDetailScreen), findsOneWidget);
    expect(find.text('Rincian penghasilan'), findsOneWidget);
    expect(api.markedNotificationIds, contains(notification.id));
  });

  testWidgets('opens the slip list when the notification has no target ID', (
    tester,
  ) async {
    final notification = _salaryNotification();
    final api = _NotificationApi(
      notifications: [notification],
      listResponse: {'success': true, 'data': <SalarySlip>[]},
    );

    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Slip gaji siap'));
    await tester.pumpAndSettle();

    expect(find.byType(SalarySlipListScreen), findsOneWidget);
    expect(find.text('Belum ada slip gaji'), findsOneWidget);
    expect(api.requestedSlipIds, isEmpty);
    expect(api.markedNotificationIds, contains(notification.id));
  });

  testWidgets('shows an error and does not navigate for an invalid target ID', (
    tester,
  ) async {
    final notification = NotificationModel.fromJson({
      'id': 14,
      'title': 'Slip gaji siap',
      'message': 'Slip gaji sudah diterbitkan.',
      'type': 'salary_slip',
      'target_page': 'salary_slips',
      'target_id': 'invalid-id',
      'is_read': 1,
      'created_at': '2026-11-12T10:00:00+07:00',
    });
    final api = _NotificationApi(notifications: [notification]);

    await tester.pumpWidget(_app(api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Slip gaji siap'));
    await tester.pumpAndSettle();

    expect(notification.hasInvalidTargetId, isTrue);
    expect(
      find.text('ID slip gaji dari notifikasi tidak valid.'),
      findsOneWidget,
    );
    expect(find.byType(SalarySlipDetailScreen), findsNothing);
    expect(find.byType(SalarySlipListScreen), findsNothing);
    expect(api.markedNotificationIds, contains(notification.id));
  });

  for (final statusCode in [403, 404]) {
    testWidgets('shows HTTP $statusCode from a salary slip notification', (
      tester,
    ) async {
      final api = _NotificationApi(
        notifications: [_salaryNotification(targetId: 73)],
        detailResponse: {
          'success': false,
          'statusCode': statusCode,
          'message': 'Request denied',
        },
      );

      await tester.pumpWidget(_app(api));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Slip gaji siap'));
      await tester.pumpAndSettle();

      expect(find.textContaining('($statusCode)'), findsOneWidget);
      if (statusCode == 403) {
        expect(
          find.text('Akun ini belum memiliki akses ke slip gaji.'),
          findsOneWidget,
        );
      } else {
        expect(
          find.text('Slip gaji yang diminta tidak tersedia.'),
          findsOneWidget,
        );
      }
    });
  }

  testWidgets('keeps navigation for other notification types', (tester) async {
    final api = _NotificationApi(
      notifications: [
        NotificationModel(
          id: 21,
          title: 'Pengajuan diperbarui',
          message: 'Status pengajuan diperbarui.',
          type: 'pengajuan',
          targetPage: '/existing-target',
          isRead: true,
          createdAt: DateTime(2026, 11, 12),
        ),
      ],
    );

    await tester.pumpWidget(_app(api, includeOtherRoute: true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pengajuan diperbarui'));
    await tester.pumpAndSettle();

    expect(find.text('Halaman notifikasi lain'), findsOneWidget);
    expect(api.markedNotificationIds, contains(21));
  });
}

NotificationModel _salaryNotification({int? targetId}) => NotificationModel(
  id: 11,
  title: 'Slip gaji siap',
  message: 'Slip gaji sudah diterbitkan.',
  type: 'salary_slip',
  targetPage: 'salary_slips',
  targetId: targetId,
  isRead: true,
  createdAt: DateTime(2026, 11, 12),
);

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
  dailyBreakdown: const [],
);

Widget _app(_NotificationApi api, {bool includeOtherRoute = false}) {
  final absensiProvider = _NoopAbsensiProvider(api);
  return MultiProvider(
    providers: [
      Provider<ApiService>.value(value: api),
      ChangeNotifierProvider<AbsensiProvider>.value(value: absensiProvider),
    ],
    child: MaterialApp(
      home: NotificationsPage(apiService: api),
      routes: {
        if (includeOtherRoute)
          '/existing-target': (_) =>
              const Scaffold(body: Text('Halaman notifikasi lain')),
      },
    ),
  );
}

class _NoopAbsensiProvider extends AbsensiProvider {
  _NoopAbsensiProvider(ApiService apiService) : super(apiService: apiService);

  @override
  Future<void> refreshAbsensi() async {}
}

class _NotificationApi extends ApiService {
  _NotificationApi({
    required this.notifications,
    this.listResponse = const {'success': true, 'data': <SalarySlip>[]},
    this.detailResponse,
  });

  final List<NotificationModel> notifications;
  final Map<String, dynamic> listResponse;
  final Map<String, dynamic>? detailResponse;
  final List<int> requestedSlipIds = [];
  final List<int> markedNotificationIds = [];

  @override
  Future<List<NotificationModel>> fetchNotifications() async => notifications;

  @override
  Future<Map<String, dynamic>> markNotificationAsRead(
    int notificationId,
  ) async {
    markedNotificationIds.add(notificationId);
    return {'success': true};
  }

  @override
  Future<Map<String, dynamic>> getSalarySlips() async => listResponse;

  @override
  Future<Map<String, dynamic>> getSalarySlip(int id) async {
    requestedSlipIds.add(id);
    return detailResponse ?? {'success': true, 'data': _sampleSlip()};
  }
}
