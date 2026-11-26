import 'dart:convert';
import 'dart:typed_data';

import 'package:absensi_app/api/api.service.dart';
import 'package:absensi_app/models/missing_checkout.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:universal_io/io.dart';

void main() {
  late Directory tempDirectory;
  late File proof;
  late _CaptureAdapter adapter;
  late Dio dio;
  late ApiService api;

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp('checkout-flow-');
    proof = File('${tempDirectory.path}${Platform.pathSeparator}proof.jpg');
    await proof.writeAsBytes([1, 2, 3]);
    adapter = _CaptureAdapter();
    dio = Dio(BaseOptions(baseUrl: 'https://example.test/api/v1/'))
      ..httpClientAdapter = adapter;
    api = ApiService(dio: dio, storage: _TestSecureStorage());
  });

  tearDown(() async {
    dio.close(force: true);
    await tempDirectory.delete(recursive: true);
  });

  test('loads empty, one, and several missing-checkout records', () async {
    adapter.responseData = {'data': []};
    expect(await api.getMissingCheckouts(), isEmpty);

    adapter.responseData = {
      'data': [
        {'id': 8, 'check_in_at': '2026-11-08T08:00:00+07:00'},
      ],
    };
    expect((await api.getMissingCheckouts()).single.id, 8);

    adapter.responseData = {
      'data': [
        {'id': 8, 'check_in_at': '2026-11-08T08:00:00+07:00'},
        {'id': 9, 'check_in_at': '2026-11-07T08:00:00+07:00'},
      ],
    };
    expect(await api.getMissingCheckouts(), hasLength(2));
    expect(adapter.request!.uri.path, '/api/v1/absensi/missing-checkouts');
    expect(adapter.request!.headers['Authorization'], 'Bearer test-token');
  });

  test(
    'sends either correction type with required proof as multipart',
    () async {
      for (final type in CheckoutCorrectionType.values) {
        await api.submitCheckoutCorrection(
          absensiId: 55,
          jenisKoreksi: type.value,
          jamPulang: '17:15',
          keterangan: 'Pulang sesuai kondisi',
          fileBukti: proof,
        );
        final request = adapter.request!;
        final form = request.data as FormData;
        expect(request.uri.path, '/api/v1/absensi/55/checkout-correction');
        expect(_hasField(form, 'jenis_koreksi', type.value), isTrue);
        expect(_hasField(form, 'jam_pulang', '17:15'), isTrue);
        expect(
          form.files.map((entry) => entry.key),
          contains('file_bukti'),
        );
      }
    },
  );

  test(
    'submits new half-day leave with required multipart fields and proof',
    () async {
      await api.submitHalfDayLeave(
        jamPulangRencana: '13:00',
        keterangan: 'Ada keperluan keluarga',
        fileBukti: proof,
      );

      final request = adapter.request!;
      final form = request.data as FormData;
      expect(request.uri.path, '/api/v1/absensi/izin');
      expect([
        _hasField(form, 'status', 'izin'),
        _hasField(form, 'catatan_admin', 'izin_pulang_cepat'),
        _hasField(form, 'jam_pulang_rencana', '13:00'),
        _hasField(form, 'keterangan_izin_sakit', 'Ada keperluan keluarga'),
      ], everyElement(isTrue));
      expect(form.files.map((entry) => entry.key), contains('file_bukti'));
    },
  );

  test('submits scheduled overtime with required proof', () async {
    await api.submitLemburTerjadwal(
      tanggalLembur: '2026-11-19',
      keterangan: 'Persiapan acara',
      fotoBukti: proof,
    );

    final request = adapter.request!;
    final form = request.data as FormData;
    expect(request.uri.path, '/api/v1/absensi/scheduled-lembur');
    expect(form.files.map((entry) => entry.key), contains('foto_bukti'));
  });

  test(
    'resubmits rejected half-day leave with optional replacement proof',
    () async {
      await api.resubmitHalfDayLeave(
        absensiId: 71,
        jamPulangRencana: '14:00',
        keterangan: 'Keterangan revisi',
      );

      final request = adapter.request!;
      final form = request.data as FormData;
      expect(request.uri.path, '/api/v1/absensi/izin/71/resubmit');
      expect(_hasField(form, 'jam_pulang_rencana', '14:00'), isTrue);
      expect(
        _hasField(form, 'keterangan_izin_sakit', 'Keterangan revisi'),
        isTrue,
      );
      expect(form.files, isEmpty);

      await api.resubmitHalfDayLeave(
        absensiId: 71,
        jamPulangRencana: '14:00',
        keterangan: 'Keterangan revisi',
        fileBukti: proof,
      );
      expect(
        (adapter.request!.data as FormData).files.map((entry) => entry.key),
        contains('file_bukti'),
      );
    },
  );
}

bool _hasField(FormData form, String key, String value) =>
    form.fields.any((field) => field.key == key && field.value == value);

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
  }) async => key == 'auth_token' ? 'test-token' : null;
}

class _CaptureAdapter implements HttpClientAdapter {
  RequestOptions? request;
  Object? responseData = const {'message': 'ok'};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    request = options;
    await requestStream?.drain<void>();
    return ResponseBody.fromString(
      responseData is String ? responseData! as String : _encode(responseData),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  String _encode(Object? value) {
    return jsonEncode(value);
  }

  @override
  void close({bool force = false}) {}
}
