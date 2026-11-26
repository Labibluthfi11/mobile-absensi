import 'dart:convert';
import 'dart:typed_data';

import 'package:absensi_app/api/api.service.dart';
import 'package:absensi_app/models/salary_slip.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _CaptureAdapter adapter;
  late Dio dio;
  late ApiService api;

  setUp(() {
    adapter = _CaptureAdapter();
    dio = Dio(BaseOptions(baseUrl: 'https://example.test/api/v1/'))
      ..httpClientAdapter = adapter;
    api = ApiService(dio: dio, storage: _TestSecureStorage());
  });

  tearDown(() {
    dio.close(force: true);
  });

  test('gets and parses the authenticated slip list', () async {
    adapter.responseData = {
      'success': true,
      'data': [_slipJson()],
    };

    final result = await api.getSalarySlips();
    final slips = result['data'] as List<SalarySlip>;

    expect(result['success'], isTrue);
    expect(slips.single.id, 41);
    expect(adapter.request?.uri.path, '/api/v1/salary-slips');
    expect(adapter.request?.headers['Authorization'], 'Bearer test-token');
  });

  test('gets and parses one authenticated slip', () async {
    adapter.responseData = {'success': true, 'data': _slipJson()};

    final result = await api.getSalarySlip(41);

    expect(result['success'], isTrue);
    expect((result['data'] as SalarySlip).id, 41);
    expect(adapter.request?.uri.path, '/api/v1/salary-slips/41');
    expect(adapter.request?.headers['Authorization'], 'Bearer test-token');
  });

  test('returns HTTP errors without replacing them with empty slips', () async {
    for (final statusCode in [401, 403, 404]) {
      adapter.statusCode = statusCode;
      adapter.responseData = {'message': 'HTTP $statusCode'};

      final result = await api.getSalarySlips();

      expect(result['success'], isFalse);
      expect(result['statusCode'], statusCode);
      expect(result['message'], 'HTTP $statusCode');
      expect(result['data'], isNot(isA<List<SalarySlip>>()));
    }
  });

  test('returns a network error instead of an empty slip list', () async {
    adapter.connectionError = true;

    final result = await api.getSalarySlips();

    expect(result['success'], isFalse);
    expect(result['isNetworkError'], isTrue);
    expect(result['data'], isNull);
  });
}

Map<String, dynamic> _slipJson() => {
  'id': 41,
  'period_start': '2026-10-01',
  'period_end': '2026-10-31',
  'employment_type': 'freelance',
  'attendance_days': 20,
  'overtime_minutes': 60,
  'base_salary': '1000000',
  'overtime_pay': 150000,
  'late_penalty': '5000',
  'adjustment_salary': 0,
  'net_salary': '1145000',
  'daily_breakdown': [],
  'issued_at': null,
};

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
  Object? responseData = {'success': true, 'data': []};
  bool connectionError = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    request = options;
    await requestStream?.drain<void>();
    if (connectionError) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }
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
