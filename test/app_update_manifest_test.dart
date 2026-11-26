import 'package:absensi_app/models/app_update_manifest.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppUpdateManifest', () {
    test('parses release metadata and HTTPS download URL', () {
      final manifest = AppUpdateManifest.fromJson({
        'version': '1.0.2',
        'build_number': 4,
        'download_url': 'https://example.com/absensi.apk',
        'release_notes': 'Perbaikan aplikasi',
      });

      expect(manifest.version, '1.0.2');
      expect(manifest.buildNumber, 4);
      expect(manifest.downloadUrl.scheme, 'https');
      expect(manifest.releaseNotes, 'Perbaikan aplikasi');
      expect(
        manifest.downloadUrl.toString(),
        'https://example.com/absensi.apk',
      );
    });

    test('compares Android build number when it is available', () {
      final manifest = AppUpdateManifest.fromJson({
        'version': '1.0.1',
        'build_number': 4,
        'download_url': 'https://example.com/absensi.apk',
      });

      expect(
        manifest.isNewerThan(currentVersion: '1.0.1', currentBuildNumber: '3'),
        isTrue,
      );
      expect(
        manifest.isNewerThan(currentVersion: '1.0.2', currentBuildNumber: '4'),
        isFalse,
      );
    });

    test(
      'compares version name for an older manifest without build number',
      () {
        final manifest = AppUpdateManifest.fromJson({
          'version': '1.0.2',
          'download_url': 'https://example.com/absensi.apk',
        });

        expect(manifest.buildNumber, isNull);
        expect(
          manifest.isNewerThan(
            currentVersion: '1.0.1',
            currentBuildNumber: '3',
          ),
          isTrue,
        );
        expect(
          manifest.isNewerThan(
            currentVersion: '1.0.2',
            currentBuildNumber: '3',
          ),
          isFalse,
        );
      },
    );

    test('rejects non-HTTPS and incomplete update metadata', () {
      expect(
        () => AppUpdateManifest.fromJson({
          'version': '1.0.2',
          'download_url': 'http://example.com/absensi.apk',
        }),
        throwsFormatException,
      );
      expect(
        () => AppUpdateManifest.fromJson({
          'version': '1.0.2',
          'download_url': 'https://example.com/absensi.apk',
          'build_number': 0,
        }),
        throwsFormatException,
      );
    });
  });
}
