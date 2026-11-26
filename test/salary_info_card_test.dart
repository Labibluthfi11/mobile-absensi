import 'package:absensi_app/models/absensi_model.dart';
import 'package:absensi_app/widgets/salary_info_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the separate overtime salary', (tester) async {
    final absensi = Absensi(
      id: 1,
      userId: 2,
      status: 'hadir',
      overtimeSalary: 30000,
      formattedOvertimeSalary: 'Rp 30.000',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SalaryInfoCard(absensi: absensi)),
      ),
    );

    expect(find.text('Gaji Lembur'), findsOneWidget);
    expect(find.text('Rp 30.000'), findsOneWidget);
  });
}
