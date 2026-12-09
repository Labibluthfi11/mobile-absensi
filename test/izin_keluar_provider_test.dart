import 'package:absensi_app/api/api.service.dart';
import 'package:absensi_app/providers/izin_keluar_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'restores active izin status for the same user after recreation',
    () async {
      SharedPreferences.setMockInitialValues({});
      final apiService = _StatusApiService(
        error: StateError('offline'),
      );
      final firstProvider = IzinKeluarProvider(apiService: apiService);

      await firstProvider.loadStatusForUser(42);
      await firstProvider.ubahStatusIzinBerjalan(true);
      firstProvider.dispose();

      final reopenedProvider = IzinKeluarProvider(apiService: apiService);
      await reopenedProvider.loadStatusForUser(42);

      expect(reopenedProvider.isInitialized, isTrue);
      expect(reopenedProvider.isIzinBerjalan, isTrue);
      reopenedProvider.dispose();
    },
  );

  test("does not reuse another user's active izin status", () async {
    SharedPreferences.setMockInitialValues({});
    final provider = IzinKeluarProvider(
      apiService: _StatusApiService(error: StateError('offline')),
    );

    await provider.loadStatusForUser(42);
    await provider.ubahStatusIzinBerjalan(true);
    await provider.loadStatusForUser(43);

    expect(provider.isIzinBerjalan, isFalse);
    provider.dispose();
  });

  test('uses the server status and caches it for the user', () async {
    SharedPreferences.setMockInitialValues({});
    final provider = IzinKeluarProvider(
      apiService: _StatusApiService(active: true),
    );

    await provider.loadStatusForUser(42);

    expect(provider.isIzinBerjalan, isTrue);
    expect(provider.statusLoadError, isNull);
    provider.dispose();
  });

  test('server inactive status clears a stale cached active status', () async {
    SharedPreferences.setMockInitialValues({
      'izin_keluar_berjalan_42': true,
    });
    final provider = IzinKeluarProvider(
      apiService: _StatusApiService(active: false),
    );

    await provider.loadStatusForUser(42);

    expect(provider.isIzinBerjalan, isFalse);
    provider.dispose();
  });
}

class _StatusApiService extends ApiService {
  _StatusApiService({this.active = false, this.error});

  final bool active;
  final Object? error;

  @override
  Future<Map<String, dynamic>> getActiveIzinKeluar() async {
    if (error != null) throw error!;
    return {'success': true, 'data': active};
  }
}
