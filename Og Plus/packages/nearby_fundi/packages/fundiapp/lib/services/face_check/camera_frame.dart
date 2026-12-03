// lib/services/face_check/camera_frame.dart
//
// Turns a camera stream frame into (1) what ML Kit needs and (2) a JPEG for
// the server. The JPEG comes from the SAME frame that passed the check, so we
// never stop the stream to call takePicture().
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;

/// Our own copy of one frame (the camera reuses its buffers).
class CameraFrame {
  final Uint8List bytes; // NV21 (Android) or BGRA (iOS)
  final int width;
  final int height;
  final int bytesPerRow;
  final bool isBgra;
  final int sensorRotation; // passed to ML Kit
  final int uprightRotation; // clockwise turn needed to make the JPEG upright

  const CameraFrame({
    required this.bytes,
    required this.width,
    required this.height,
    required this.bytesPerRow,
    required this.isBgra,
    required this.sensorRotation,
    required this.uprightRotation,
  });

  bool get _swapped => uprightRotation == 90 || uprightRotation == 270;
  int get uprightWidth => _swapped ? height : width;
  int get uprightHeight => _swapped ? width : height;

  /// Null when the frame format is not one we understand.
  static CameraFrame? fromImage(CameraImage image, CameraDescription camera) {
    if (image.planes.isEmpty) return null;
    final w = image.width, h = image.height;
    final rotation = camera.sensorOrientation;

    if (Platform.isIOS) {
      final plane = image.planes.first;
      return CameraFrame(
        bytes: Uint8List.fromList(plane.bytes),
        width: w,
        height: h,
        bytesPerRow: plane.bytesPerRow,
        isBgra: true,
        sensorRotation: rotation,
        // iOS stream frames are normally already portrait.
        uprightRotation: h >= w ? 0 : rotation,
      );
    }

    final nv21 = _toNv21(image);
    if (nv21 == null) return null;
    return CameraFrame(
      bytes: nv21,
      width: w,
      height: h,
      bytesPerRow: w,
      isBgra: false,
      sensorRotation: rotation,
      uprightRotation: rotation, // screen is locked to portrait
    );
  }

  /// Handles both a ready NV21 buffer and 3-plane YUV_420_888.
  static Uint8List? _toNv21(CameraImage image) {
    final w = image.width, h = image.height;
    final size = w * h * 3 ~/ 2;
    final out = Uint8List(size);

    if (image.planes.length == 1) {
      final plane = image.planes.first;
      if (plane.bytes.length == size) {
        out.setAll(0, plane.bytes);
        return out;
      }
      final stride = plane.bytesPerRow;
      final rows = h * 3 ~/ 2;
      if (stride < w || plane.bytes.length < stride * (rows - 1) + w) {
        return null;
      }
      for (var y = 0; y < rows; y++) {
        out.setRange(y * w, y * w + w, plane.bytes, y * stride);
      }
      return out;
    }

    if (image.planes.length != 3) return null;
    final yP = image.planes[0], uP = image.planes[1], vP = image.planes[2];
    for (var y = 0; y < h; y++) {
      out.setRange(y * w, y * w + w, yP.bytes, y * yP.bytesPerRow);
    }
    var i = w * h;
    final uStep = uP.bytesPerPixel ?? 1;
    final vStep = vP.bytesPerPixel ?? 1;
    for (var y = 0; y < h ~/ 2; y++) {
      for (var x = 0; x < w ~/ 2; x++) {
        out[i++] = vP.bytes[y * vP.bytesPerRow + x * vStep];
        out[i++] = uP.bytes[y * uP.bytesPerRow + x * uStep];
      }
    }
    return out;
  }

  InputImage toInputImage() => InputImage.fromBytes(
    bytes: bytes,
    metadata: InputImageMetadata(
      size: Size(width.toDouble(), height.toDouble()),
      rotation: InputImageRotationValue.fromRawValue(sensorRotation) ??
          InputImageRotation.rotation0deg,
      format: isBgra ? InputImageFormat.bgra8888 : InputImageFormat.nv21,
      bytesPerRow: bytesPerRow,
    ),
  );

  /// Average light (0..255), sampled cheaply.
  double get brightness {
    var sum = 0, n = 0;
    for (var y = 0; y < height; y += 16) {
      for (var x = 0; x < width; x += 16) {
        // Y value on NV21; the green channel on BGRA.
        sum += isBgra
            ? bytes[y * bytesPerRow + x * 4 + 1]
            : bytes[y * width + x];
        n++;
      }
    }
    return n == 0 ? 0 : sum / n;
  }

  Uint8List toJpg({int quality = 85}) {
    final out = img.Image(width: uprightWidth, height: uprightHeight);

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        int r, g, b;
        if (isBgra) {
          final i = y * bytesPerRow + x * 4;
          b = bytes[i];
          g = bytes[i + 1];
          r = bytes[i + 2];
        } else {
          final luma = bytes[y * width + x];
          final uv = width * height + (y >> 1) * width + (x & ~1);
          final v = bytes[uv] - 128;
          final u = bytes[uv + 1] - 128;
          r = (luma + 1.402 * v).round().clamp(0, 255).toInt();
          g = (luma - 0.344 * u - 0.714 * v).round().clamp(0, 255).toInt();
          b = (luma + 1.772 * u).round().clamp(0, 255).toInt();
        }

        var dx = x, dy = y;
        switch (uprightRotation) {
          case 90:
            dx = height - 1 - y;
            dy = x;
          case 180:
            dx = width - 1 - x;
            dy = height - 1 - y;
          case 270:
            dx = y;
            dy = width - 1 - x;
        }
        out.setPixelRgb(dx, dy, r, g, b);
      }
    }
    return img.encodeJpg(out, quality: quality);
  }
}

/// Top-level so it can run in a background isolate with compute().
List<Uint8List> encodeFrames(List<CameraFrame> frames) =>
    frames.map((f) => f.toJpg()).toList();