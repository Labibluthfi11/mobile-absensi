import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:universal_io/io.dart';

abstract interface class FaceDetectionService {
  Future<List<DetectedFace>> detectFaces(File image);
  Future<void> close();
}

class DetectedFace {
  const DetectedFace({
    required this.boundingBox,
    required this.hasLeftEye,
    required this.hasRightEye,
    required this.hasNose,
    required this.hasMouth,
  });

  final Rect boundingBox;
  final bool hasLeftEye;
  final bool hasRightEye;
  final bool hasNose;
  final bool hasMouth;

  bool get hasCompleteFeatures =>
      hasLeftEye && hasRightEye && hasNose && hasMouth;
}

class MlKitFaceDetectionService implements FaceDetectionService {
  final FaceDetector _detector = FaceDetector(
    options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.accurate,
      enableLandmarks: true,
      minFaceSize: 0.15,
    ),
  );

  @override
  Future<List<DetectedFace>> detectFaces(File image) async {
    final faces = await _detector.processImage(
      InputImage.fromFilePath(image.path),
    );
    return faces
        .map(
          (face) => DetectedFace(
            boundingBox: face.boundingBox,
            hasLeftEye: face.landmarks[FaceLandmarkType.leftEye] != null,
            hasRightEye: face.landmarks[FaceLandmarkType.rightEye] != null,
            hasNose: face.landmarks[FaceLandmarkType.noseBase] != null,
            hasMouth: face.landmarks[FaceLandmarkType.bottomMouth] != null,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> close() => _detector.close();
}

bool hasClearlyDetectedFace(Iterable<DetectedFace> faces) {
  return faces.any(
    (face) =>
        face.boundingBox.width > 0 &&
        face.boundingBox.height > 0 &&
        face.hasCompleteFeatures,
  );
}

Future<Map<String, dynamic>> validateFaceThenUpload({
  required File photo,
  required FaceDetectionService Function() createDetector,
  required Future<Map<String, dynamic>> Function(File photo) upload,
}) async {
  FaceDetectionService? detector;
  List<DetectedFace>? faces;
  Object? detectionError;

  try {
    detector = createDetector();
    faces = await detector.detectFaces(photo);
  } catch (error) {
    detectionError = error;
  }

  if (detector != null) {
    try {
      await detector.close();
    } catch (error) {
      detectionError ??= error;
    }
  }

  if (detectionError != null) {
    debugPrint('Pemeriksaan wajah gagal: $detectionError');
    return {
      'success': false,
      'faceDetectionFailed': true,
      'message':
          'Pemeriksaan wajah gagal. Foto tidak diunggah; silakan ambil ulang foto dan coba lagi.',
    };
  }

  if (faces == null || !hasClearlyDetectedFace(faces)) {
    return {
      'success': false,
      'faceNotDetected': true,
      'message':
          'Wajah belum terlihat utuh. Pastikan kedua mata, hidung, dan mulut terlihat jelas, lalu ambil ulang foto.',
    };
  }

  return upload(photo);
}
