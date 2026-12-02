// lib/services/biometric_api.dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';

const String _prefix = '${AppConfig.baseUrl}/v19/technicians/register';

class BiometricException implements Exception {
  final String message;
  final int? statusCode; // null => no HTTP answer (network)
  BiometricException(this.message, [this.statusCode]);
  @override
  String toString() => message;
}

class FaceChallenge {
  final String id;
  final List<String> steps; // 'left' | 'right' | 'blink'
  FaceChallenge(this.id, this.steps);
}

class BiometricApi {
  final String token; // registration (draft) token
  BiometricApi(this.token);

  Map<String, String> get _headers => {
    'Authorization': 'Bearer $token',
    'Accept': 'application/json',
  };

  Future<void> submitThumb({
    required String hand,
    required String deviceId,
    required Uint8List jpg,
  }) async {
    final req = http.MultipartRequest('POST', Uri.parse('$_prefix/step3'))
      ..headers.addAll(_headers)
      ..fields['hand'] = hand
      ..fields['device_id'] = deviceId
      ..files.add(_jpg('thumb', jpg, 'thumb.jpg'));
    await _send(req);
  }

  Future<FaceChallenge> faceChallenge() async {
    final req = http.Request('POST', Uri.parse('$_prefix/step4/challenge'))
      ..headers.addAll(_headers);
    final data = await _send(req);
    return FaceChallenge(
      data['challenge_id'] as String,
      List<String>.from(data['steps'] as List),
    );
  }

  /// [frames] must be in the same order as the challenge steps.
  Future<void> submitFace({
    required String challengeId,
    required List<Uint8List> frames,
    required Uint8List selfie,
  }) async {
    final req = http.MultipartRequest('POST', Uri.parse('$_prefix/step4'))
      ..headers.addAll(_headers)
      ..fields['challenge_id'] = challengeId
      ..files.add(_jpg('selfie', selfie, 'selfie.jpg'));
    for (var i = 0; i < frames.length; i++) {
      req.files.add(_jpg('frames[$i]', frames[i], 'frame$i.jpg'));
    }
    await _send(req);
  }

  http.MultipartFile _jpg(String field, Uint8List bytes, String name) =>
      http.MultipartFile.fromBytes(field, bytes, filename: name);

  Future<Map<String, dynamic>> _send(http.BaseRequest req) async {
    http.Response res;
    try {
      final streamed = await req.send().timeout(const Duration(seconds: 45));
      res = await http.Response.fromStream(streamed);
    } catch (_) {
      throw BiometricException('Network error. Check your connection.');
    }

    Map<String, dynamic> body = {};
    try {
      body = Map<String, dynamic>.from(jsonDecode(res.body) as Map);
    } catch (_) {}

    if (res.statusCode >= 300 || body['success'] == false) {
      throw BiometricException(
        body['message']?.toString() ?? 'Request failed (${res.statusCode}).',
        res.statusCode,
      );
    }

    final data = body['data'];
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }
}