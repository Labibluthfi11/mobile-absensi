import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api/api.service.dart';

class IzinKeluarProvider with ChangeNotifier {
  final ApiService _apiService;

  bool _isLoading = false;
  bool _isIzinBerjalan = false; 
  bool _isInitialized = false;
  int? _userId;
  String? _statusLoadError;

  IzinKeluarProvider({required ApiService apiService}) : _apiService = apiService;

  bool get isLoading => _isLoading;
  bool get isIzinBerjalan => _isIzinBerjalan;
  bool get isInitialized => _isInitialized;
  String? get statusLoadError => _statusLoadError;

  Future<void> loadStatusForUser(int? userId) async {
    if (_isInitialized && _userId == userId) return;

    _userId = userId;
    _isInitialized = false;
    _isIzinBerjalan = false;
    notifyListeners();

    if (userId == null) {
      _isInitialized = true;
      notifyListeners();
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final key = _statusKey(userId);
    final cachedStatus = prefs.getBool(key) ?? false;

    try {
      final response = await _apiService.getActiveIzinKeluar();
      if (response['success'] != true || response['data'] is! bool) {
        throw StateError(
          response['message']?.toString() ??
              'Status izin keluar aktif tidak dapat dibaca.',
        );
      }

      _isIzinBerjalan = response['data'] as bool;
      await prefs.setBool(key, _isIzinBerjalan);
      _statusLoadError = null;
    } catch (e) {
      _isIzinBerjalan = cachedStatus;
      _statusLoadError = e.toString();
    }

    _isInitialized = true;
    notifyListeners();
  }

  void setLoading(bool val) {
    _isLoading = val;
    notifyListeners();
  }

  Future<void> ubahStatusIzinBerjalan(bool val) async {
    final userId = _userId;
    if (userId == null) {
      throw StateError('Status izin keluar belum dikaitkan dengan pengguna.');
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_statusKey(userId), val);
    _isIzinBerjalan = val;
    _statusLoadError = null;
    notifyListeners();
  }

  String _statusKey(int userId) => 'izin_keluar_berjalan_$userId';
}
