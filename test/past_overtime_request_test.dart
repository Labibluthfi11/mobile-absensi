import 'dart:convert';
import 'dart:typed_data';

import 'package:absensi_app/api/api.service.dart';
import 'package:absensi_app/services/past_overtime_policy.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:universal_io/io.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('past overtime date policy', () {
    final today = DateTime(2026, 11, 16, 16);

    test('allows yesterday through exactly 14 days ago', () {
      expect(
        PastOvertimePolicy.isAllowedDate(DateTime(2026, 11, 15), now: today),
        isTrue,
      );
      expect(
        PastOvertimePolicy.isAllowedDate(DateTime(2026, 11, 2), now: today),
        isTrue,
      );
    });

    test('rejects today, future dates, and dates older than 14 days', () {
      for (final date in [
        today,
        DateTime(2026, 11, 17),
        DateTime(2026, 11, 1),
      ]) {
        expect(PastOvertimePolicy.isAllowedDate(date, now: today), isFalse);
      }
    });
  });

  group('past overtime API', () {
    late Directory tempDirectory;
    late File proof;
    late _CaptureAdapter adapter;
    late Dio dio;
    late ApiService api;

    setUp(() async {
      tempDirectory = await Directory.systemTemp.createTemp('past-overtime-');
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

    test(
      'sends past overtime as authenticated multipart and accepts only 201',
      () async {
        adapter.statusCode = 201;
        adapter.responseData = {
          'message': 'Menunggu approval',
          'data': {'id': 8},
        };

        final result = await api.submitLemburLampau(
          tanggal: '2026-11-15',
          jamMulai: '17:00',
          jamSelesai: '19:30',
          istirahat: true,
          keterangan: 'Menyelesaikan laporan bulanan',
          goals: 'Laporan selesai',
          fotoBukti: proof,
        );

        final request = adapter.request!;
        final form = request.data as FormData;
        expect(request.uri.path, '/api/v1/absensi/lembur/lampau');
        expect(request.headers['Authorization'], 'Bearer test-token');
        expect(_hasField(form, 'tanggal', '2026-11-15'), isTrue);
        expect(_hasField(form, 'jam_mulai', '17:00'), isTrue);
        expect(_hasField(form, 'jam_selesai', '19:30'), isTrue);
        expect(_hasField(form, 'istirahat', '1'), isTrue);
        expect(
          _hasField(form, 'keterangan', 'Menyelesaikan laporan bulanan'),
          isTrue,
        );
        expect(_hasField(form, 'keterangan_goals', 'Laporan selesai'), isTrue);
        expect(form.files.map((entry) => entry.key), contains('foto_bukti'));
        expect(result['success'], isTrue);
        expect(result['statusCode'], 201);

        adapter.statusCode = 200;
        expect(
          (await api.submitLemburLampau(
            tanggal: '2026-11-15',
            jamMulai: '17:00',
            jamSelesai: '19:30',
            istirahat: false,
            keterangan: 'Menyelesaikan laporan bulanan',
            fotoBukti: proof,
          ))['success'],
          isFalse,
        );
      },
    );

    test(
      'omits empty optional goals and preserves server 409 and 422 messages',
      () async {
        adapter.responseData = {'message': 'Slip gaji sudah terbit.'};
        adapter.statusCode = 409;

        final conflict = await api.submitLemburLampau(
          tanggal: '2026-11-15',
          jamMulai: '17:00',
          jamSelesai: '19:30',
          istirahat: false,
          keterangan: 'Menyelesaikan laporan bulanan',
          goals: ' ',
          fotoBukti: proof,
        );
        expect(conflict['statusCode'], 409);
        expect(conflict['message'], 'Slip gaji sudah terbit.');
        expect(
          (adapter.request!.data as FormData).fields.map((entry) => entry.key),
          isNot(contains('keterangan_goals')),
        );

        adapter.responseData = {
          'message': 'Data pengajuan tidak valid.',
          'errors': {
            'jam_mulai': ['Format jam mulai tidak valid.'],
          },
        };
        adapter.statusCode = 422;
        final validation = await api.submitLemburLampau(
          tanggal: '2026-11-15',
          jamMulai: '17:00',
          jamSelesai: '19:30',
          istirahat: false,
          keterangan: 'Menyelesaikan laporan bulanan',
          fotoBukti: proof,
        );
        expect(validation['statusCode'], 422);
        expect(validation['message'], 'Data pengajuan tidak valid.');
        expect(validation['data']['errors']['jam_mulai'], [
          'Format jam mulai tidak valid.',
        ]);
      },
    );

    test('rejects oversized proof before making a request', () async {
      await proof.writeAsBytes(List<int>.filled(2 * 1024 * 1024 + 1, 0));

      final result = await api.submitLemburLampau(
        tanggal: '2026-11-15',
        jamMulai: '17:00',
        jamSelesai: '19:30',
        istirahat: false,
        keterangan: 'Menyelesaikan laporan bulanan',
        fotoBukti: proof,
      );

      expect(result['success'], isFalse);
      expect(result['statusCode'], 422);
      expect(adapter.request, isNull);
    });
  });
}

bool _hasField(FormData form, String key, String value) =>
    form.fields.any((entry) => entry.key == key && entry.value == value);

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

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {}
}

class _CaptureAdapter implements HttpClientAdapter {
  RequestOptions? request;
  int statusCode = 200;
  Object? responseData = {'success': true};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    request = options;
    await requestStream?.drain<void>();
    return ResponseBody.fromString(
      jsonEncode(responseData),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
