import 'package:absensi_app/api/api.service.dart';
import 'package:absensi_app/models/absensi_model.dart';
import 'package:absensi_app/models/missing_checkout.dart';
import 'package:absensi_app/providers/absensi_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:universal_io/io.dart';

void main() {
  test('does not submit a new half-day leave before check-in', () async {
    final api = _FlowApi();
    final provider = AbsensiProvider(apiService: api);
    await provider.fetchHistoryAbsensi();

    final result = await provider.submitHalfDayLeave(
      jamPulangRencana: '13:00',
      keterangan: 'Keperluan keluarga',
      fileBukti: _unusedFile,
    );

    expect(result['success'], isFalse);
    expect(api.newLeaveRequests, 0);
  });

  test(
    'an unresolved previous checkout does not block check-in day leave',
    () async {
      final api = _FlowApi()
        ..history = [_attendance(DateTime.now())]
        ..missing = [
          const MissingCheckout(
            id: 8,
            checkInAt: '2026-11-01T08:00:00+07:00',
            statusApproval: 'approved',
          ),
        ];
      final provider = AbsensiProvider(apiService: api);
      await provider.fetchHistoryAbsensi();
      await provider.fetchMissingCheckouts();

      final result = await provider.submitHalfDayLeave(
        jamPulangRencana: '13:00',
        keterangan: 'Keperluan keluarga',
        fileBukti: _unusedFile,
      );

      expect(result['success'], isTrue);
      expect(api.newLeaveRequests, 1);
    },
  );

  test(
    'an unresolved previous checkout does not block today check-in',
    () async {
      final directory = await Directory.systemTemp.createTemp('checkin-flow-');
      final photo = File('${directory.path}${Platform.pathSeparator}photo.jpg');
      await photo.writeAsBytes([1, 2, 3]);
      addTearDown(() => directory.delete(recursive: true));

      final api = _FlowApi()
        ..missing = [
          const MissingCheckout(
            id: 8,
            checkInAt: '2026-11-01T08:00:00+07:00',
            statusApproval: 'approved',
          ),
        ];
      final provider = AbsensiProvider(apiService: api);
      await provider.fetchMissingCheckouts();

      final result = await provider.absenMasuk(
        foto: photo,
        lat: -6.2,
        lng: 106.8,
        status: 'izin',
      );

      expect(result['success'], isTrue);
      expect(api.checkInRequests, 1);
    },
  );

  test('resubmission requires a rejected request and existing proof', () async {
    final api = _FlowApi();
    final provider = AbsensiProvider(apiService: api);
    final pending = _attendance(DateTime.now()).copyWith(
      status: 'izin',
      submissionType: 'izin_pulang_cepat',
      statusApproval: 'pending',
    );
    final blocked = await provider.resubmitHalfDayLeave(
      absensi: pending,
      jamPulangRencana: '14:00',
      keterangan: 'Perbaikan keterangan',
    );
    expect(blocked['success'], isFalse);
    expect(api.resubmitRequests, 0);

    final rejected = pending.copyWith(statusApproval: 'rejected');
    final missingProof = await provider.resubmitHalfDayLeave(
      absensi: rejected,
      jamPulangRencana: '14:00',
      keterangan: 'Perbaikan keterangan',
    );
    expect(missingProof['success'], isFalse);
    expect(api.resubmitRequests, 0);

    final rejectedWithProof = rejected.copyWith(fileBukti: 'proof.jpg');
    final result = await provider.resubmitHalfDayLeave(
      absensi: rejectedWithProof,
      jamPulangRencana: '14:00',
      keterangan: 'Perbaikan keterangan',
    );
    expect(result['success'], isTrue);
    expect(api.resubmitRequests, 1);
  });
}

final _unusedFile = File('unused-proof.jpg');

Absensi _attendance(DateTime date) => Absensi(
  id: 1,
  userId: 2,
  status: 'hadir',
  checkInAt: date.toIso8601String(),
);

class _FlowApi extends ApiService {
  _FlowApi() : super(dio: Dio(), storage: _TestSecureStorage());

  List<Absensi> history = [];
  List<MissingCheckout> missing = [];
  int newLeaveRequests = 0;
  int resubmitRequests = 0;
  int checkInRequests = 0;

  @override
  Future<List<Absensi>> getHistoryAbsensi({
    String? searchDate,
    int? month,
    int? year,
  }) async => history;

  @override
  Future<List<MissingCheckout>> getMissingCheckouts() async => missing;

  @override
  Future<Map<String, dynamic>> absenMasuk({
    required File foto,
    required double lat,
    required double lng,
    required String status,
    bool isMocked = false,
    Function(int sent, int total)? onProgress,
  }) async {
    checkInRequests++;
    return {'success': true};
  }

  @override
  Future<Map<String, dynamic>> submitHalfDayLeave({
    required String jamPulangRencana,
    required String keterangan,
    required File fileBukti,
  }) async {
    newLeaveRequests++;
    return {'success': true};
  }

  @override
  Future<Map<String, dynamic>> resubmitHalfDayLeave({
    required int absensiId,
    required String jamPulangRencana,
    required String keterangan,
    File? fileBukti,
  }) async {
    resubmitRequests++;
    return {'success': true};
  }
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
  }) async => null;
}
