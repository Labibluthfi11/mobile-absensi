import 'dart:ui';

import 'package:absensi_app/services/face_detection_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('hasClearlyDetectedFace', () {
    test('rejects a photo when no face is detected', () {
      expect(hasClearlyDetectedFace(const <DetectedFace>[]), isFalse);
    });

    test('accepts a face when both eyes, nose, and mouth are visible', () {
      expect(hasClearlyDetectedFace([_face()]), isTrue);
    });

    test('rejects a forehead-only detection without eyes, nose, or mouth', () {
      expect(
        hasClearlyDetectedFace([
          _face(
            hasLeftEye: false,
            hasRightEye: false,
            hasNose: false,
            hasMouth: false,
          ),
        ]),
        isFalse,
      );
    });

    test('rejects a partially visible face missing a required feature', () {
      expect(hasClearlyDetectedFace([_face(hasMouth: false)]), isFalse);
    });

    test('rejects invalid empty face bounds even if landmarks are present', () {
      expect(
        hasClearlyDetectedFace([
          _face(boundingBox: const Rect.fromLTWH(20, 30, 0, 0)),
        ]),
        isFalse,
      );
    });
  });
}

DetectedFace _face({
  Rect boundingBox = const Rect.fromLTWH(20, 30, 120, 140),
  bool hasLeftEye = true,
  bool hasRightEye = true,
  bool hasNose = true,
  bool hasMouth = true,
}) => DetectedFace(
  boundingBox: boundingBox,
  hasLeftEye: hasLeftEye,
  hasRightEye: hasRightEye,
  hasNose: hasNose,
  hasMouth: hasMouth,
);
