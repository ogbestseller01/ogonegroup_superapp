// lib/services/biometric_api.dart
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';

const String _prefix = '${AppConfig.baseUrl}/v19/technicians/register';
const Duration _timeout = Duration(seconds: 60);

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

    final id = data['challenge_id'];
    final steps = data['steps'];
    if (id is! String || steps is! List || steps.isEmpty) {
      throw BiometricException('Invalid server response. Try again.', 200);
    }
    return FaceChallenge(id, steps.map((s) => '$s').toList());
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
    final http.Response res;
    try {
      // One timeout covers both sending and reading the answer.
      res = await req.send().then(http.Response.fromStream).timeout(_timeout);
    } on TimeoutException {
      throw BiometricException('Connection timed out. Try again.');
    } catch (e) {
      debugPrint('BiometricApi network error: $e');
      throw BiometricException('Network error. Check your connection.');
    }

    Map<String, dynamic> body = {};
    try {
      body = Map<String, dynamic>.from(jsonDecode(res.body) as Map);
    } catch (_) {}

    if (res.statusCode == 401) {
      throw BiometricException(
          'Registration session expired. Please start over.', 401);
    }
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