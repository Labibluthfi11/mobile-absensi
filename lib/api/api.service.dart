// lib/services/api_service.dart

import 'package:universal_io/io.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:mime/mime.dart';
import 'package:http_parser/http_parser.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as path;

import '../core/constants/api_constants.dart';
import '../models/user_model.dart';
import '../models/absensi_model.dart';
import '../models/historical_attendance_request.dart';
import '../models/missing_checkout.dart';
import '../models/notification_model.dart';
import '../models/salary_slip.dart';
import '../services/attendance_submission_error.dart';

class ApiService {
  late Dio _dio;
  final FlutterSecureStorage _storage;
  static const String _authTokenKey = 'auth_token';

  ApiService({Dio? dio, FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage() {
    _dio =
        dio ??
        Dio(
          BaseOptions(
            baseUrl: ApiConstants.BASE_URL,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 60),
            sendTimeout: const Duration(seconds: 60),
            headers: {'Accept': 'application/json'},
          ),
        );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _storage.read(key: _authTokenKey);
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (DioException e, handler) {
          if (e.response?.statusCode == 401) {
            print(
              'Unauthorized request. Token might be expired or invalid. Attempting to clear token.',
            );
            _deleteToken();
          }
          return handler.next(e);
        },
      ),
    );
  }

  // =========================================================================
  // SECTION AUTH
  // =========================================================================

  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
    required String idKaryawan,
    required String departemen,
    required String employmentType,
    required String workLocation,
  }) async {
    try {
      final response = await _dio.post(
        'register',
        data: {
          'name': name,
          'email': email,
          'password': password,
          'password_confirmation': passwordConfirmation,
          'id_karyawan': idKaryawan,
          'departemen': departemen,
          'employment_type': employmentType,
          'work_location': workLocation,
        },
      );
      if (response.statusCode == 201) {
        await _saveToken(response.data['access_token']);
        final dynamic userData = response.data['user'];
        if (userData != null && userData is Map<String, dynamic>) {
          return {
            'success': true,
            'user': User.fromJson(userData),
            'access_token': response.data['access_token'],
          };
        }
        return {
          'success': true,
          'message':
              'Registration successful, but user data not found or invalid.',
        };
      } else {
        return {
          'success': false,
          'message': response.data['message'] ?? 'Registration failed.',
        };
      }
    } on DioException catch (e) {
      return _handleDioError(e, 'Registration failed');
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _dio.post(
        'login',
        data: {'email': email, 'password': password},
      );
      if (response.statusCode == 200) {
        await _saveToken(response.data['access_token']);
        final dynamic userData = response.data['user'];
        if (userData != null && userData is Map<String, dynamic>) {
          return {
            'success': true,
            'user': User.fromJson(userData),
            'access_token': response.data['access_token'],
          };
        }
        return {
          'success': true,
          'message': 'Login successful, but user data not found or invalid.',
        };
      } else {
        return {
          'success': false,
          'message': response.data['message'] ?? 'Login failed.',
        };
      }
    } on DioException catch (e) {
      return _handleDioError(e, 'Login failed');
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<void> logout() async {
    try {
      await _dio.post('logout');
    } on DioException {
      // Ignore error
    } catch (e) {
      print('Logout error: $e');
    } finally {
      await _deleteToken();
    }
  }

  Future<Map<String, dynamic>> sendOtp({required String email}) async {
    try {
      final response = await _dio.post(
        'forgot-password/send-otp',
        data: {'email': email},
      );
      if (response.statusCode == 200) {
        return {
          'success': true,
          'message':
              response.data['message'] ?? 'OTP telah dikirim ke email Anda.',
        };
      }
      return {
        'success': false,
        'message': response.data['message'] ?? 'Gagal mengirim OTP.',
      };
    } on DioException catch (e) {
      return _handleDioError(e, 'Gagal mengirim OTP');
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> verifyOtp({
    required String email,
    required String otp,
  }) async {
    try {
      final response = await _dio.post(
        'forgot-password/verify-otp',
        data: {'email': email, 'otp': otp},
      );
      if (response.statusCode == 200) {
        return {
          'success': true,
          'message': response.data['message'] ?? 'OTP valid.',
        };
      }
      return {
        'success': false,
        'message': response.data['message'] ?? 'OTP tidak valid.',
      };
    } on DioException catch (e) {
      return _handleDioError(e, 'Gagal verifikasi OTP');
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> resetPassword({
    required String email,
    required String otp,
    required String password,
    required String passwordConfirmation,
  }) async {
    try {
      final response = await _dio.post(
        'forgot-password/reset-password',
        data: {
          'email': email,
          'otp': otp,
          'password': password,
          'password_confirmation': passwordConfirmation,
        },
      );
      if (response.statusCode == 200) {
        return {
          'success': true,
          'message': response.data['message'] ?? 'Password berhasil direset.',
        };
      }
      return {
        'success': false,
        'message': response.data['message'] ?? 'Gagal reset password.',
      };
    } on DioException catch (e) {
      return _handleDioError(e, 'Gagal reset password');
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<User?> getAuthenticatedUser() async {
    try {
      final response = await _dio.get('user');
      if (response.statusCode == 200 && response.data is Map<String, dynamic>) {
        return User.fromJson(response.data as Map<String, dynamic>);
      }
      return null;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await _deleteToken();
      }
      _handleDioError(e, 'Failed to fetch authenticated user');
      return null;
    } on FormatException {
      print('Failed to parse authenticated user profile.');
      return null;
    }
  }

  // =========================================================================
  // SECTION PROFILE
  // =========================================================================

  Future<Map<String, dynamic>> updateProfile({
    required String name,
    required String email,
    required String idKaryawan,
    required String departemen,
    required String employmentType,
    File? profilePhoto,
  }) async {
    try {
      FormData formData = FormData.fromMap({
        'name': name,
        'email': email,
        'id_karyawan': idKaryawan,
        'departemen': departemen,
        'employment_type': employmentType,
      });

      if (profilePhoto != null) {
        String fileName = profilePhoto.path.split('/').last;
        String? mimeType = lookupMimeType(profilePhoto.path);

        formData.files.add(
          MapEntry(
            'profile_photo',
            await MultipartFile.fromFile(
              profilePhoto.path,
              filename: fileName,
              contentType: mimeType != null ? MediaType.parse(mimeType) : null,
            ),
          ),
        );
      }

      final response = await _dio.post(
        'user/profile',
        data: formData,
        options: Options(contentType: 'multipart/form-data'),
      );

      if (response.statusCode == 200 && response.data != null) {
        final dynamic userData = response.data['user'] ?? response.data['data'];
        if (userData != null && userData is Map<String, dynamic>) {
          return {
            'success': true,
            'message': response.data['message'],
            'user': User.fromJson(userData),
          };
        }
        return {
          'success': true,
          'message':
              response.data['message'] ??
              'Profile updated successfully, but user data not returned.',
        };
      }
      return {
        'success': false,
        'message': response.data['message'] ?? 'Failed to update profile.',
      };
    } on DioException catch (e) {
      return _handleDioError(e, 'Gagal mengupdate profil');
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  // =========================================================================
  // SECTION ABSENSI
  // =========================================================================

  Future<Map<String, dynamic>> absenMasuk({
    required File foto,
    required double lat,
    required double lng,
    required String status,
    bool isMocked = false,
    Function(int sent, int total)? onProgress,
  }) async {
    try {
      String fileName = foto.path.split('/').last;
      FormData formData = FormData.fromMap({
        'foto': await MultipartFile.fromFile(foto.path, filename: fileName),
        'lat': lat,
        'lng': lng,
        'status': status,
        'is_mocked': isMocked ? 1 : 0,
      });

      final response = await _dio.post(
        'absensi/masuk',
        data: formData,
        onSendProgress: onProgress,
      );
      if (response.data != null && response.data['data'] != null) {
        return {
          'success': true,
          'message': response.data['message'],
          'data': Absensi.fromJson(response.data['data']),
        };
      }
      return {'success': false, 'message': 'Data absensi tidak ditemukan.'};
    } on DioException catch (e) {
      return _handleDioError(
        e,
        'Absen masuk gagal',
        isAttendanceSubmission: true,
      );
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> absenPulang({
    required File foto,
    required double lat,
    required double lng,
    String? tipe,
    String? keterangan,
    File? fileBukti,
    bool isMocked = false,
    Function(int sent, int total)? onProgress,
  }) async {
    try {
      String fileName = foto.path.split('/').last;
      FormData formData = FormData.fromMap({
        'foto': await MultipartFile.fromFile(foto.path, filename: fileName),
        'lat': lat,
        'lng': lng,
        'is_mocked': isMocked ? 1 : 0,
        if (tipe != null) 'tipe': tipe,
        if (keterangan != null) 'keterangan_izin_sakit': keterangan,
        if (keterangan != null) 'keterangan': keterangan,
      });

      if (fileBukti != null) {
        formData.files.add(
          MapEntry(
            'file_bukti',
            await MultipartFile.fromFile(
              fileBukti.path,
              filename: fileBukti.path.split('/').last,
            ),
          ),
        );
      }

      final response = await _dio.post(
        'absensi/pulang',
        data: formData,
        onSendProgress: onProgress,
      );
      if (response.data != null && response.data['data'] != null) {
        return {
          'success': true,
          'message': response.data['message'],
          'data': Absensi.fromJson(response.data['data']),
        };
      }
      return {'success': false, 'message': 'Data absensi tidak ditemukan.'};
    } on DioException catch (e) {
      return _handleDioError(
        e,
        'Absen pulang gagal',
        isAttendanceSubmission: true,
      );
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> ajukanAbsensiLampau({
    required HistoricalAttendanceRequest request,
    Function(int sent, int total)? onProgress,
  }) async {
    final validationErrors = request.validate();
    if (validationErrors.isNotEmpty) {
      return {
        'success': false,
        'statusCode': 422,
        'message': validationErrors.values.first,
        'data': {
          'errors': validationErrors.map(
            (field, message) => MapEntry(field, [message]),
          ),
        },
      };
    }

    try {
      if (await request.fileBukti!.length() > 2 * 1024 * 1024) {
        const message = 'Ukuran foto bukti maksimal 2 MB.';
        return {
          'success': false,
          'statusCode': 422,
          'message': message,
          'data': {
            'errors': {
              'file_bukti': [message],
            },
          },
        };
      }

      final extension = path.extension(request.fileBukti!.path).toLowerCase();
      final contentType = switch (extension) {
        '.jpg' || '.jpeg' => MediaType('image', 'jpeg'),
        '.png' => MediaType('image', 'png'),
        _ => throw const FormatException('Unsupported proof image format.'),
      };
      final formData = FormData.fromMap({
        ...request.multipartFields,
        'file_bukti': await MultipartFile.fromFile(
          request.fileBukti!.path,
          filename: path.basename(request.fileBukti!.path),
          contentType: contentType,
        ),
      });
      final response = await _dio.post(
        'absensi/pengajuan-lampau',
        data: formData,
        onSendProgress: onProgress,
      );
      final responseData = response.data;
      final message = responseData is Map<String, dynamic>
          ? responseData['message']?.toString()
          : null;
      return {
        'success': true,
        'message': message ?? 'Pengajuan menunggu persetujuan admin.',
        'data': responseData,
      };
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode;
      final responseData = e.response?.data;
      final message = responseData is Map<String, dynamic>
          ? responseData['message']?.toString()
          : null;
      final error = _handleDioError(
        e,
        statusCode == 409
            ? 'Terjadi konflik dengan data absensi pada tanggal tersebut.'
            : 'Gagal mengirim pengajuan absensi tanggal lampau.',
      );
      return {
        ...error,
        'success': false,
        'message': message ?? error['message'],
        'statusCode': statusCode,
        'data': responseData,
      };
    } on FileSystemException {
      return {
        'success': false,
        'message': 'Foto bukti tidak dapat dibaca. Pilih foto lain.',
      };
    } on FormatException {
      return {
        'success': false,
        'statusCode': 422,
        'message': 'Bukti harus berupa gambar JPG, JPEG, atau PNG.',
      };
    }
  }

  Future<Map<String, dynamic>> absenLembur({
    required File foto,
    required double lat,
    required double lng,
    required String jamMulai,
    required String jamSelesai,
    required bool istirahat,
    required String keterangan,
    required String goals,
    required List<File> hasilKerjaFiles,
    Function(int sent, int total)? onProgress,
  }) async {
    try {
      String fileName = foto.path.split('/').last;
      FormData formData = FormData.fromMap({
        'foto': await MultipartFile.fromFile(foto.path, filename: fileName),
        'lat': lat,
        'lng': lng,
        'jam_mulai': jamMulai,
        'jam_selesai': jamSelesai,
        'istirahat': istirahat ? '1' : '0',
        'keterangan': keterangan,
        'keterangan_goals': goals,
      });

      if (hasilKerjaFiles.isNotEmpty) {
        String hFileName2 = hasilKerjaFiles[0].path.split('/').last;
        formData.files.add(
          MapEntry(
            'foto_2',
            await MultipartFile.fromFile(
              hasilKerjaFiles[0].path,
              filename: hFileName2,
            ),
          ),
        );
      }

      if (hasilKerjaFiles.length > 1) {
        String hFileName3 = hasilKerjaFiles[1].path.split('/').last;
        formData.files.add(
          MapEntry(
            'foto_3',
            await MultipartFile.fromFile(
              hasilKerjaFiles[1].path,
              filename: hFileName3,
            ),
          ),
        );
      }

      if (hasilKerjaFiles.length > 2) {
        String hFileName4 = hasilKerjaFiles[2].path.split('/').last;
        formData.files.add(
          MapEntry(
            'foto_4',
            await MultipartFile.fromFile(
              hasilKerjaFiles[2].path,
              filename: hFileName4,
            ),
          ),
        );
      }

      if (hasilKerjaFiles.length > 3) {
        String hFileName5 = hasilKerjaFiles[3].path.split('/').last;
        formData.files.add(
          MapEntry(
            'foto_5',
            await MultipartFile.fromFile(
              hasilKerjaFiles[3].path,
              filename: hFileName5,
            ),
          ),
        );
      }

      if (hasilKerjaFiles.length > 4) {
        String hFileName6 = hasilKerjaFiles[4].path.split('/').last;
        formData.files.add(
          MapEntry(
            'foto_6',
            await MultipartFile.fromFile(
              hasilKerjaFiles[4].path,
              filename: hFileName6,
            ),
          ),
        );
      }

      final response = await _dio.post(
        'absensi/lembur',
        data: formData,
        onSendProgress: onProgress,
        options: Options(
          sendTimeout: const Duration(seconds: 120),
          receiveTimeout: const Duration(seconds: 120),
        ),
      );
      if (response.data != null && response.data['data'] != null) {
        return {
          'success': true,
          'message': response.data['message'],
          'data': Absensi.fromJson(response.data['data']),
        };
      }
      return {
        'success': false,
        'message': 'Data absensi lembur tidak ditemukan.',
      };
    } on DioException catch (e) {
      return _handleDioError(e, 'Absen lembur gagal');
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  /// Pengajuan lembur terpisah dari flow pulang
  /// Endpoint: POST /absensi/submit-lembur
  Future<Map<String, dynamic>> submitLembur({
    required String jamMulai,
    required String jamSelesai,
    required bool istirahat,
    required String keterangan,
    required String goals,
    required List<File> hasilKerjaFiles,
    Function(int sent, int total)? onProgress,
  }) async {
    try {
      FormData formData = FormData.fromMap({
        'jam_mulai': jamMulai,
        'jam_selesai': jamSelesai,
        'istirahat': istirahat ? '1' : '0',
        'keterangan': keterangan,
        'keterangan_goals': goals,
      });

      for (int i = 0; i < hasilKerjaFiles.length && i < 5; i++) {
        String fieldName = i == 0 ? 'foto_bukti' : 'foto_${i + 1}';
        String fName = hasilKerjaFiles[i].path.split('/').last;
        formData.files.add(
          MapEntry(
            fieldName,
            await MultipartFile.fromFile(
              hasilKerjaFiles[i].path,
              filename: fName,
            ),
          ),
        );
      }

      final response = await _dio.post(
        'absensi/submit-lembur',
        data: formData,
        onSendProgress: onProgress,
        options: Options(
          sendTimeout: const Duration(seconds: 120),
          receiveTimeout: const Duration(seconds: 120),
        ),
      );

      if (response.data != null) {
        return {
          'success': true,
          'message': response.data['message'] ?? 'Pengajuan lembur berhasil.',
          'data': response.data['data'],
        };
      }
      return {'success': false, 'message': 'Data tidak ditemukan.'};
    } on DioException catch (e) {
      return _handleDioError(e, 'Pengajuan lembur gagal');
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> submitLemburLampau({
    required String tanggal,
    required String jamMulai,
    required String jamSelesai,
    required bool istirahat,
    required String keterangan,
    String? goals,
    required File fotoBukti,
    Function(int sent, int total)? onProgress,
  }) async {
    try {
      final fileSize = await fotoBukti.length();
      if (fileSize > 2 * 1024 * 1024) {
        return {
          'success': false,
          'statusCode': 422,
          'message': 'Ukuran foto bukti maksimal 2 MB.',
          'data': {
            'errors': {
              'foto_bukti': ['Ukuran foto bukti maksimal 2 MB.'],
            },
          },
        };
      }

      final extension = path.extension(fotoBukti.path).toLowerCase();
      final contentType = switch (extension) {
        '.jpg' || '.jpeg' => MediaType('image', 'jpeg'),
        '.png' => MediaType('image', 'png'),
        _ => null,
      };
      if (contentType == null) {
        return {
          'success': false,
          'statusCode': 422,
          'message': 'Bukti harus berupa gambar JPG, JPEG, atau PNG.',
          'data': {
            'errors': {
              'foto_bukti': ['Bukti harus berupa gambar JPG, JPEG, atau PNG.'],
            },
          },
        };
      }

      final formData = FormData.fromMap({
        'tanggal': tanggal,
        'jam_mulai': jamMulai,
        'jam_selesai': jamSelesai,
        'istirahat': istirahat ? '1' : '0',
        'keterangan': keterangan,
        if (goals?.trim().isNotEmpty == true) 'keterangan_goals': goals!.trim(),
        'foto_bukti': await MultipartFile.fromFile(
          fotoBukti.path,
          filename: path.basename(fotoBukti.path),
          contentType: contentType,
        ),
      });

      final response = await _dio.post(
        'absensi/lembur/lampau',
        data: formData,
        onSendProgress: onProgress,
        options: Options(
          sendTimeout: const Duration(seconds: 120),
          receiveTimeout: const Duration(seconds: 120),
        ),
      );
      final responseData = response.data;
      final serverMessage = responseData is Map<String, dynamic>
          ? responseData['message']?.toString()
          : null;
      if (response.statusCode == 201) {
        return {
          'success': true,
          'statusCode': response.statusCode,
          'message':
              serverMessage ?? 'Pengajuan lembur lampau berhasil dikirim.',
          'data': responseData,
        };
      }
      return {
        'success': false,
        'statusCode': response.statusCode,
        'message': serverMessage ?? 'Pengajuan lembur lampau gagal dikirim.',
        'data': responseData,
      };
    } on DioException catch (e) {
      final responseData = e.response?.data;
      final serverMessage = responseData is Map<String, dynamic>
          ? responseData['message']?.toString()
          : null;
      final error = _handleDioError(
        e,
        'Gagal mengirim pengajuan lembur lampau.',
      );
      return {
        ...error,
        'success': false,
        'message': serverMessage ?? error['message'],
        'statusCode': e.response?.statusCode,
        'data': responseData,
      };
    } on FileSystemException {
      return {
        'success': false,
        'message': 'Foto bukti tidak dapat dibaca. Pilih foto lain.',
      };
    }
  }

  Future<Map<String, dynamic>> submitLemburTerjadwal({
    required String tanggalLembur,
    required String keterangan,
    required File fotoBukti,
  }) async {
    try {
      FormData formData = FormData.fromMap({
        'tanggal_lembur': tanggalLembur,
        'keterangan': keterangan,
        'foto_bukti': await MultipartFile.fromFile(
          fotoBukti.path,
          filename: path.basename(fotoBukti.path),
        ),
      });

      final response = await _dio.post(
        'absensi/scheduled-lembur',
        data: formData,
        options: Options(
          sendTimeout: const Duration(seconds: 60),
          receiveTimeout: const Duration(seconds: 60),
        ),
      );

      if (response.data != null) {
        return {
          'success': true,
          'message': response.data['message'],
          'data': response.data['data'],
        };
      }
      return {'success': false, 'message': 'Data tidak ditemukan.'};
    } on DioException catch (e) {
      return _handleDioError(e, 'Pengajuan lembur terjadwal gagal');
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<List<dynamic>> getLemburTerjadwal() async {
    try {
      final response = await _dio.get('absensi/scheduled-lembur');
      if (response.statusCode == 200 &&
          response.data != null &&
          response.data['data'] is List) {
        return response.data['data'];
      }
      return [];
    } catch (e) {
      print('Error fetching scheduled lembur: $e');
      return [];
    }
  }

  Future<List<Absensi>> getHistoryAbsensi({
    String? searchDate,
    int? month,
    int? year,
  }) async {
    try {
      Map<String, dynamic> queryParameters = {};
      if (searchDate != null) queryParameters['search_date'] = searchDate;
      if (month != null) queryParameters['month'] = month;
      if (year != null) queryParameters['year'] = year;

      final response = await _dio.get(
        'absensi/me',
        queryParameters: queryParameters,
      );

      if (response.statusCode == 200 &&
          response.data != null &&
          response.data['data'] is List) {
        return (response.data['data'] as List)
            .map((e) => Absensi.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      return [];
    } on DioException catch (e) {
      _handleDioError(e, 'Gagal mengambil riwayat absensi');
      return [];
    } catch (e) {
      print('Error fetching personal attendance: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>> getSalarySlips() async {
    try {
      final response = await _dio.get('salary-slips');
      final rawSlips = _salarySlipResponseData(response.data);
      if (rawSlips is! List) {
        throw const FormatException('Format daftar slip gaji tidak valid.');
      }

      final slips = rawSlips.map((item) {
        if (item is! Map) {
          throw const FormatException(
            'Item daftar slip gaji harus berupa objek.',
          );
        }
        return SalarySlip.fromJson(Map<String, dynamic>.from(item));
      }).toList();

      return {'success': true, 'data': slips};
    } on DioException catch (e) {
      return _handleDioError(e, 'Gagal mengambil daftar slip gaji');
    } on FormatException catch (e) {
      return {
        'success': false,
        'message': e.message,
        'statusCode': null,
        'isNetworkError': false,
        'data': null,
      };
    }
  }

  Future<Map<String, dynamic>> getSalarySlip(int id) async {
    try {
      final response = await _dio.get('salary-slips/$id');
      final rawSlip = _salarySlipResponseData(response.data);
      if (rawSlip is! Map) {
        throw const FormatException('Format detail slip gaji tidak valid.');
      }

      return {
        'success': true,
        'data': SalarySlip.fromJson(Map<String, dynamic>.from(rawSlip)),
      };
    } on DioException catch (e) {
      return _handleDioError(e, 'Gagal mengambil detail slip gaji');
    } on FormatException catch (e) {
      return {
        'success': false,
        'message': e.message,
        'statusCode': null,
        'isNetworkError': false,
        'data': null,
      };
    }
  }

  Object? _salarySlipResponseData(Object? responseData) {
    if (responseData is! Map) {
      throw const FormatException('Format respons slip gaji tidak valid.');
    }

    final envelope = Map<String, dynamic>.from(responseData);
    if (envelope['success'] != true || !envelope.containsKey('data')) {
      final message = envelope['message']?.toString();
      throw FormatException(message ?? 'Respons slip gaji tidak berhasil.');
    }
    return envelope['data'];
  }

  Future<List<MissingCheckout>> getMissingCheckouts() async {
    final response = await _dio.get('absensi/missing-checkouts');
    final responseData = response.data;
    final rawList = responseData is Map ? responseData['data'] : responseData;
    if (rawList is! List) {
      throw const FormatException(
        'Format daftar absensi yang belum memiliki checkout tidak valid.',
      );
    }

    return rawList.map((item) {
      if (item is! Map) {
        throw const FormatException(
          'Item daftar missing-checkouts harus berupa objek.',
        );
      }
      return MissingCheckout.fromJson(Map<String, dynamic>.from(item));
    }).toList();
  }

  Future<Map<String, dynamic>> submitCheckoutCorrection({
    required int absensiId,
    required String jenisKoreksi,
    required String jamPulang,
    required String keterangan,
    required File fileBukti,
  }) async {
    try {
      final formData = FormData.fromMap({
        'jenis_koreksi': jenisKoreksi,
        'jam_pulang': jamPulang,
        'keterangan': keterangan,
        'file_bukti': await MultipartFile.fromFile(
          fileBukti.path,
          filename: path.basename(fileBukti.path),
        ),
      });
      final response = await _dio.post(
        'absensi/$absensiId/checkout-correction',
        data: formData,
      );
      final data = response.data;
      return {
        'success': true,
        'message': data is Map
            ? data['message']?.toString() ??
                  'Koreksi checkout berhasil dikirim.'
            : 'Koreksi checkout berhasil dikirim.',
        'data': data,
      };
    } on DioException catch (e) {
      return _handleDioError(e, 'Gagal mengirim koreksi checkout');
    } on FileSystemException {
      return {'success': false, 'message': 'Bukti tidak dapat dibaca.'};
    }
  }

  Future<Map<String, dynamic>> submitHalfDayLeave({
    required String jamPulangRencana,
    required String keterangan,
    required File fileBukti,
  }) async {
    try {
      final formData = FormData.fromMap({
        'status': 'izin',
        'catatan_admin': 'izin_pulang_cepat',
        'jam_pulang_rencana': jamPulangRencana,
        'keterangan_izin_sakit': keterangan,
        'file_bukti': await MultipartFile.fromFile(
          fileBukti.path,
          filename: path.basename(fileBukti.path),
        ),
      });
      final response = await _dio.post('absensi/izin', data: formData);
      final data = response.data;
      return {
        'success': true,
        'message': data is Map
            ? data['message']?.toString() ?? 'Pengajuan izin berhasil dikirim.'
            : 'Pengajuan izin berhasil dikirim.',
        'data': data,
      };
    } on DioException catch (e) {
      return _handleDioError(e, 'Gagal mengajukan izin setengah hari');
    } on FileSystemException {
      return {'success': false, 'message': 'Bukti tidak dapat dibaca.'};
    }
  }

  Future<Map<String, dynamic>> resubmitHalfDayLeave({
    required int absensiId,
    required String jamPulangRencana,
    required String keterangan,
    File? fileBukti,
  }) async {
    try {
      final formData = FormData.fromMap({
        'jam_pulang_rencana': jamPulangRencana,
        'keterangan_izin_sakit': keterangan,
        if (fileBukti != null)
          'file_bukti': await MultipartFile.fromFile(
            fileBukti.path,
            filename: path.basename(fileBukti.path),
          ),
      });
      final response = await _dio.post(
        'absensi/izin/$absensiId/resubmit',
        data: formData,
      );
      final data = response.data;
      return {
        'success': true,
        'message': data is Map
            ? data['message']?.toString() ?? 'Pengajuan ulang berhasil dikirim.'
            : 'Pengajuan ulang berhasil dikirim.',
        'data': data,
      };
    } on DioException catch (e) {
      return _handleDioError(e, 'Gagal mengajukan ulang izin setengah hari');
    } on FileSystemException {
      return {'success': false, 'message': 'Bukti tidak dapat dibaca.'};
    }
  }

  Future<Map<String, dynamic>> absenSakit({
    required File fileBukti,
    required String catatan,
    DateTime? startDate,
    DateTime? endDate,
    String? jamPulangRencana,
    Function(int sent, int total)? onProgress,
  }) async {
    try {
      String fileName = fileBukti.path.split('/').last;
      FormData formData = FormData.fromMap({
        'file_bukti': await MultipartFile.fromFile(
          fileBukti.path,
          filename: fileName,
        ),
        'keterangan_izin_sakit': catatan,
        'keterangan': catatan,
        'status': 'sakit',
        if (startDate != null)
          'start_date': DateFormat('yyyy-MM-dd').format(startDate),
        if (endDate != null)
          'end_date': DateFormat('yyyy-MM-dd').format(endDate),
        if (jamPulangRencana != null) 'jam_pulang_rencana': jamPulangRencana,
      });

      final response = await _dio.post(
        'absensi/sakit',
        data: formData,
        onSendProgress: onProgress,
      );
      if (response.data != null) {
        return {
          'success': true,
          'message':
              response.data['message'] ?? 'Pengajuan izin sakit berhasil.',
        };
      }
      return {'success': false, 'message': 'Data absensi tidak ditemukan.'};
    } on DioException catch (e) {
      return _handleDioError(e, 'Gagal mengajukan izin sakit');
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> absenIzin({
    required File fileBukti,
    required String catatan,
    required String catatanPanggilan,
    DateTime? startDate,
    DateTime? endDate,
    String? jamPulangRencana,
    Function(int sent, int total)? onProgress,
  }) async {
    try {
      String fileName = fileBukti.path.split('/').last;
      FormData formData = FormData.fromMap({
        'file_bukti': await MultipartFile.fromFile(
          fileBukti.path,
          filename: fileName,
        ),
        'keterangan_izin_sakit': catatan, // ✅ fix
        'catatan_admin': catatanPanggilan, // ✅ fix
        'status': 'izin', // ✅ tambah status
        'submission_type': catatanPanggilan, // ✅ simpan jenis cuti
        if (startDate != null)
          'start_date': DateFormat('yyyy-MM-dd').format(startDate),
        if (endDate != null)
          'end_date': DateFormat('yyyy-MM-dd').format(endDate),
        if (jamPulangRencana != null) 'jam_pulang_rencana': jamPulangRencana,
      });

      final response = await _dio.post(
        'absensi/izin',
        data: formData,
        onSendProgress: onProgress,
      );
      if (response.data != null) {
        return {
          'success': true,
          'message': response.data['message'] ?? 'Pengajuan izin berhasil.',
        };
      }
      return {'success': false, 'message': 'Data absensi tidak ditemukan.'};
    } on DioException catch (e) {
      return _handleDioError(e, 'Gagal mengajukan izin');
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> pengajuanTelat({
    required File fileBukti,
    required String keterangan,
    required int absensiId,
  }) async {
    try {
      String fileName = fileBukti.path.split('/').last;
      FormData formData = FormData.fromMap({
        'file_bukti': await MultipartFile.fromFile(
          fileBukti.path,
          filename: fileName,
        ),
        'keterangan': keterangan,
        'absensi_id': absensiId,
      });

      final response = await _dio.post('absensi/telat', data: formData);
      if (response.data != null) {
        return {
          'success': true,
          'message': response.data['message'] ?? 'Pengajuan telat berhasil.',
          'late_minutes': response.data['late_minutes'],
        };
      }
      return {'success': false, 'message': 'Data tidak ditemukan.'};
    } on DioException catch (e) {
      return _handleDioError(e, 'Gagal mengajukan keterangan telat');
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  // =========================================================================
  // =========================================================================
  // UNIVERSAL RESUBMIT
  // =========================================================================

  Future<Map<String, dynamic>> resubmitPengajuan(
    int absensiId,
    FormData data,
  ) async {
    try {
      final response = await _dio.post(
        'absensi/resubmit/$absensiId',
        data: data,
      );
      return {
        'success': true,
        'message': response.data['message'] ?? 'Resubmit berhasil.',
      };
    } on DioException catch (e) {
      return _handleDioError(e, 'Gagal resubmit pengajuan');
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  // NEW METHODS: RESUBMIT
  // =========================================================================

  Future<Map<String, dynamic>> resubmitSakit({
    required int absensiId,
    required File fileBukti,
    required String catatan,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      String fileName = fileBukti.path.split('/').last;
      FormData formData = FormData.fromMap({
        'file_bukti': await MultipartFile.fromFile(
          fileBukti.path,
          filename: fileName,
        ),
        'keterangan_izin_sakit': catatan,
        'keterangan': catatan,
        'status': 'pending',

        if (startDate != null)
          'start_date': DateFormat('yyyy-MM-dd').format(startDate),
        if (endDate != null)
          'end_date': DateFormat('yyyy-MM-dd').format(endDate),
      });

      final response = await _dio.post(
        'absensi/sakit/$absensiId/resubmit',
        data: formData,
      );
      if (response.data != null) {
        return {
          'success': true,
          'message':
              response.data['message'] ?? 'Resubmit izin sakit berhasil.',
        };
      }
      return {'success': false, 'message': 'Data absensi tidak ditemukan.'};
    } on DioException catch (e) {
      return _handleDioError(e, 'Gagal resubmit izin sakit');
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> resubmitIzin({
    required int absensiId,
    required File fileBukti,
    required String catatan,
    required String catatanPanggilan,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      String fileName = fileBukti.path.split('/').last;
      FormData formData = FormData.fromMap({
        'file_bukti': await MultipartFile.fromFile(
          fileBukti.path,
          filename: fileName,
        ),
        'catatan': catatan,
        'catatan_panggilan': catatanPanggilan,
        'tipe': 'izin',
        'status': 'pending',

        if (startDate != null)
          'start_date': DateFormat('yyyy-MM-dd').format(startDate),
        if (endDate != null)
          'end_date': DateFormat('yyyy-MM-dd').format(endDate),
      });

      final response = await _dio.post(
        'absensi/izin/$absensiId/resubmit',
        data: formData,
      );
      if (response.data != null) {
        return {
          'success': true,
          'message': response.data['message'] ?? 'Resubmit izin berhasil.',
        };
      }
      return {'success': false, 'message': 'Data absensi tidak ditemukan.'};
    } on DioException catch (e) {
      return _handleDioError(e, 'Gagal resubmit izin');
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> resubmitLembur({
    required int absensiId,
    required List<File> hasilKerjaFiles,
    required double lat,
    required double lng,
    required String jamMulai,
    required String jamSelesai,
    required bool istirahat,
    required String keterangan,
    required String goals,
  }) async {
    try {
      FormData formData = FormData.fromMap({
        'lat': lat,
        'lng': lng,
        'jam_mulai': jamMulai,
        'jam_selesai': jamSelesai,
        'istirahat': istirahat ? '1' : '0',
        'keterangan': keterangan,
        'keterangan_goals': goals,
        'status': 'pending',
      });

      // Upload multiple files
      for (int i = 0; i < hasilKerjaFiles.length && i < 5; i++) {
        String fieldName = i == 0
            ? 'foto'
            : 'foto_${i + 1}'; // Backend usually uses 'foto' for the first one in lembur resubmit or 'foto_bukti'
        // If it follows submitLembur logic:
        // i == 0 ? 'foto_bukti' : 'foto_${i+1}'
        // But the previous resubmitLembur used 'foto'. I'll stick to 'foto' for the first one but add others.
        String fName = hasilKerjaFiles[i].path.split('/').last;
        formData.files.add(
          MapEntry(
            fieldName,
            await MultipartFile.fromFile(
              hasilKerjaFiles[i].path,
              filename: fName,
            ),
          ),
        );
      }

      final response = await _dio.post(
        'absensi/lembur/$absensiId/resubmit',
        data: formData,
        options: Options(
          sendTimeout: const Duration(seconds: 120),
          receiveTimeout: const Duration(seconds: 120),
        ),
      );
      if (response.data != null) {
        return {
          'success': true,
          'message': response.data['message'] ?? 'Resubmit lembur berhasil.',
          'data': response.data['data'],
        };
      }
      return {'success': false, 'message': 'Data tidak ditemukan.'};
    } on DioException catch (e) {
      return _handleDioError(e, 'Gagal resubmit lembur');
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  // =========================================================================
  // SECTION IZIN KELUAR
  // =========================================================================

  Future<Map<String, dynamic>> getActiveIzinKeluar() async {
    try {
      final response = await _dio.get('izin-keluar/active');
      final data = response.data;
      if (response.statusCode == 200 &&
          data is Map<String, dynamic> &&
          data['data'] is Map<String, dynamic> &&
          data['data']['active'] is bool) {
        return {'success': true, 'data': data['data']['active']};
      }

      return {
        'success': false,
        'message': 'Format status izin keluar dari server tidak valid.',
      };
    } on DioException catch (e) {
      return _handleDioError(e, 'Gagal memeriksa izin keluar aktif');
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> startIzinKeluar({
    required String tipeIzin,
    String? tipeDurasi,
    required String alasanKeluar,
    required File fotoSurat,
  }) async {
    try {
      var formData = FormData.fromMap({
        'tipe_izin': tipeIzin,
        'alasan_keluar': alasanKeluar,
        if (tipeDurasi != null) 'tipe_durasi': tipeDurasi,
        'foto_surat': await MultipartFile.fromFile(
          fotoSurat.path,
          filename: fotoSurat.path.split('/').last,
        ),
      });

      final response = await _dio.post('izin-keluar/start', data: formData);
      return {
        'success': true,
        'message': response.data['message'] ?? 'Berhasil memulai izin',
        'statusCode': response.statusCode,
      };
    } on DioException catch (e) {
      return _handleDioError(e, 'Gagal memulai izin keluar');
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> endIzinKeluar({
    required String keteranganKembali,
    required File dokumenKembali,
  }) async {
    try {
      var formData = FormData.fromMap({
        'keterangan_kembali': keteranganKembali,
        'dokumen_kembali': await MultipartFile.fromFile(
          dokumenKembali.path,
          filename: dokumenKembali.path.split('/').last,
        ),
      });

      final response = await _dio.post('izin-keluar/end', data: formData);
      return {
        'success': true,
        'message': response.data['message'] ?? 'Berhasil menyelesaikan izin',
        'statusCode': response.statusCode,
        'is_pelanggaran': response.data['is_pelanggaran'] == true,
      };
    } on DioException catch (e) {
      return _handleDioError(e, 'Gagal menyelesaikan izin keluar');
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  // =========================================================================
  // SECTION KOREKSI LUPA ABSEN (UPDATED)
  // =========================================================================

  Future<int> fetchUnreadCount() async {
    try {
      final response = await _dio.get('notifications');
      if (response.statusCode == 200 &&
          response.data != null &&
          response.data['data'] is List) {
        final List notifs = response.data['data'];
        final unread = notifs.where((n) {
          final isRead = n['is_read'];
          return isRead == 0 || isRead == '0';
        }).length;
        return unread;
      }
      return 0;
    } on DioException catch (e) {
      _handleDioError(e, 'Gagal mengambil jumlah notifikasi belum dibaca');
      return 0;
    } catch (e) {
      print('Error fetching unread count: $e');
      return 0;
    }
  }

  Future<List<NotificationModel>> fetchNotifications() async {
    try {
      final response = await _dio.get('notifications');
      if (response.statusCode == 200 &&
          response.data != null &&
          response.data['data'] is List) {
        return (response.data['data'] as List)
            .map((e) => NotificationModel.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      return [];
    } on DioException catch (e) {
      _handleDioError(e, 'Gagal mengambil daftar notifikasi');
      return [];
    } catch (e) {
      print('Error fetching notifications: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>> markNotificationAsRead(
    int notificationId,
  ) async {
    try {
      final response = await _dio.put('notifications/$notificationId/read');
      if (response.statusCode == 200) {
        return {
          'success': true,
          'message':
              response.data['message'] ??
              'Notifikasi berhasil ditandai dibaca.',
        };
      }
      return {
        'success': false,
        'message': response.data['message'] ?? 'Gagal menandai notifikasi.',
      };
    } on DioException catch (e) {
      return _handleDioError(e, 'Gagal menandai notifikasi dibaca');
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  // =========================================================================
  // SECTION TOKEN & ERROR HANDLING
  // =========================================================================

  Future<void> _saveToken(String token) async {
    await _storage.write(key: _authTokenKey, value: token);
  }

  Future<void> _deleteToken() async {
    await _storage.delete(key: _authTokenKey);
  }

  Future<String?> getToken() async {
    return await _storage.read(key: _authTokenKey);
  }

  Map<String, dynamic> _handleDioError(
    DioException e,
    String defaultMessage, {
    bool isAttendanceSubmission = false,
  }) {
    String message = defaultMessage;
    bool isNetworkError = false;

    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      isNetworkError = true;
      message = "internet lu bapuk banget boy asli";
    }

    if (e.response != null) {
      final attendanceMessage = isAttendanceSubmission
          ? attendanceSubmissionPolicyErrorMessage(
              e.response!.statusCode,
              e.response!.data,
            )
          : null;
      if (attendanceMessage != null) {
        message = attendanceMessage;
      } else if (e.response!.data != null &&
          e.response!.data is Map<String, dynamic>) {
        if (e.response!.data.containsKey('message') &&
            e.response!.data['message'] != null) {
          message = e.response!.data['message'];
        } else if (e.response!.data.containsKey('errors') &&
            e.response!.data['errors'] != null) {
          Map<String, dynamic> errors = e.response!.data['errors'];
          if (errors.values.isNotEmpty && errors.values.first.isNotEmpty) {
            message = errors.values.first[0].toString();
          } else {
            message = 'Validation error.';
          }
        }
      } else {
        message = 'Server error: ${e.response!.statusCode}';
      }
      print('Dio error: ${e.response!.statusCode}');
    } else if (!isNetworkError) {
      message = 'Network error: ${e.message}';
      print('Dio request failed without a server response.');
    }

    return {
      'success': false,
      'message': message,
      'statusCode': e.response?.statusCode,
      'isNetworkError': isNetworkError,
      'data': e.response?.data,
    };
  }
}
