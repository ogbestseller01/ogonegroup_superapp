// lib/screens/auth/register_flow/register_step4_screen.dart
//
// Face check with a server-issued random challenge (left / right / blink).
// There is deliberately NO manual capture and NO system-camera fallback:
// both would let a printed photo or a screen through.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:provider/provider.dart';

import '../../../config/app_routes.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/biometric_api.dart';
import '../../../widgets/register_shell.dart';

// Tune on real phones.
const double _turnAngle = 25; // degrees to count as a head turn
const double _straightAngle = 10; // degrees to count as looking straight
const int _holdFrames = 4;
const Duration _stepTimeout = Duration(seconds: 8);

// If "turn LEFT" only passes when you turn RIGHT on a platform, flip its flag.
const bool _invertYawAndroid = false;
const bool _invertYawIos = false;

enum _Phase { idle, running, uploading }

class RegisterStep4Screen extends StatefulWidget {
  final int draftId;
  const RegisterStep4Screen({super.key, required this.draftId});

  @override
  State<RegisterStep4Screen> createState() => _RegisterStep4ScreenState();
}

class _RegisterStep4ScreenState extends State<RegisterStep4Screen>
    with WidgetsBindingObserver {
  final FaceDetector _detector = FaceDetector(
    options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.fast,
      enableClassification: true, // eye-open probability
      enableTracking: true, // detect face swaps
      minFaceSize: 0.25,
    ),
  );

  CameraController? _camera;
  FaceChallenge? _challenge;
  Timer? _timer;

  _Phase _phase = _Phase.idle;
  final List<Uint8List> _frames = [];
  int _index = 0;
  bool _needCentre = true;
  bool _detecting = false;
  bool _capturing = false;
  bool _eyesClosed = false;
  int _hold = 0;
  int _missed = 0;
  int? _trackId;
  DateTime _deadline = DateTime.now();
  DateTime _stepStarted = DateTime.now();
  int _run = 0; // bumps on every start/abort so old async work is ignored
  String? _error;

  String _t(String en, String sw) =>
      Localizations.localeOf(context).languageCode == 'sw' ? sw : en;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _run++;
    _timer?.cancel();
    _camera?.dispose();
    _detector.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive && _phase == _Phase.running) {
      _abort(_t('Check interrupted. Start again.',
          'Zoezi limekatizwa. Anza tena.'));
    }
  }

  // ── Flow ────────────────────────────────────────────────
  Future<void> _start() async {
    if (_phase != _Phase.idle) return;
    final auth = context.read<AuthProvider>();
    if (!auth.hasRegistrationToken) {
      Navigator.of(context).pushReplacementNamed(AppRoutes.registerStep1);
      return;
    }

    final run = ++_run;
    setState(() {
      _phase = _Phase.running;
      _challenge = null;
      _error = null;
      _frames.clear();
      _index = 0;
      _needCentre = true;
      _capturing = false;
      _hold = 0;
      _missed = 0;
      _trackId = null;
    });

    try {
      final cameras = await availableCameras();
      final front = cameras.firstWhere(
            (c) => c.lensDirection == CameraLensDirection.front,
      );
      final camera = CameraController(
        front,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );
      await camera.initialize();
      if (!mounted || run != _run) {
        await camera.dispose();
        return;
      }
      _camera = camera;

      final challenge = await auth.requestFaceChallenge();
      if (!mounted || run != _run) return;
      if (challenge == null) {
        _abort(auth.errorMessage ??
            _t('Could not start the check. Try again.',
                'Imeshindwa kuanza. Jaribu tena.'));
        return;
      }

      setState(() => _challenge = challenge);
      _deadline = DateTime.now().add(_stepTimeout);
      _timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
        if (!_capturing && DateTime.now().isAfter(_deadline)) {
          _abort(_t('Time ran out. Try again.', 'Muda umeisha. Jaribu tena.'));
        }
      });
      await _startStream(run);
    } catch (_) {
      if (mounted && run == _run) {
        _abort(_t('Could not open the front camera.',
            'Imeshindwa kufungua kamera ya mbele.'));
      }
    }
  }

  Future<void> _startStream(int run) async {
    await _camera?.startImageStream((image) => _onFrame(image, run));
  }

  Future<void> _release() async {
    _timer?.cancel();
    _timer = null;
    final c = _camera;
    _camera = null;
    if (c == null) return;
    try {
      if (c.value.isStreamingImages) await c.stopImageStream();
    } catch (_) {}
    await c.dispose();
  }

  void _abort(String message) {
    _run++;
    _release();
    if (mounted) {
      setState(() {
        _phase = _Phase.idle;
        _error = message;
      });
    }
  }

  // ── Detection ───────────────────────────────────────────
  Future<void> _onFrame(CameraImage image, int run) async {
    if (_detecting || _capturing || run != _run) return;
    final camera = _camera;
    if (camera == null) return;
    _detecting = true;
    try {
      final input = _inputImage(image, camera.description);
      if (input == null) return;
      final faces = await _detector.processImage(input);
      if (!mounted || run != _run || _capturing) return;
      await _evaluate(faces, image, run);
    } catch (_) {
      // A bad frame is ignored; the step timer still applies.
    } finally {
      _detecting = false;
    }
  }

  Future<void> _evaluate(List<Face> faces, CameraImage image, int run) async {
    if (faces.length > 1) {
      _abort(_t('Only one person must be visible.',
          'Mtu mmoja tu aonekane kwenye kamera.'));
      return;
    }
    if (faces.isEmpty) {
      _hold = 0;
      if (++_missed > 20 && _trackId != null) {
        _abort(_t('Face left the camera. Try again.',
            'Uso umetoka kwenye kamera. Jaribu tena.'));
      }
      return;
    }
    _missed = 0;

    final face = faces.first;
    final id = face.trackingId;
    if (_trackId != null && id != null && id != _trackId) {
      _abort(_t('The face changed. Try again.', 'Uso umebadilika. Jaribu tena.'));
      return;
    }
    _trackId ??= id;

    if (face.boundingBox.width / math.min(image.width, image.height) < 0.3) {
      _hold = 0;
      return; // too far
    }

    var yaw = face.headEulerAngleY ?? 0; // + means the user's left
    if (Platform.isAndroid ? _invertYawAndroid : _invertYawIos) yaw = -yaw;

    final left = face.leftEyeOpenProbability ?? 0.5;
    final right = face.rightEyeOpenProbability ?? 0.5;
    final straight = yaw.abs() < _straightAngle;
    final eyesOpen = left > 0.7 && right > 0.7;
    final steps = _challenge!.steps;

    if (_needCentre) {
      _hold = straight && eyesOpen ? _hold + 1 : 0;
      if (_hold < _holdFrames) return;
      _hold = 0;
      if (_index == steps.length) {
        await _finish(run);
        return;
      }
      setState(() => _needCentre = false);
      _eyesClosed = false;
      _stepStarted = DateTime.now();
      _deadline = _stepStarted.add(_stepTimeout);
      return;
    }

    final step = steps[_index];
    var done = false;

    if (step == 'blink') {
      if (!straight) return;
      if (left < 0.25 && right < 0.25) _eyesClosed = true;
      done = _eyesClosed && eyesOpen;
    } else {
      final turned = step == 'left' ? yaw : -yaw;
      final grace =
          DateTime.now().difference(_stepStarted).inMilliseconds > 1200;
      if (turned < -_turnAngle && grace) {
        _abort(_t('Wrong direction. Try again.', 'Upande si sahihi. Jaribu tena.'));
        return;
      }
      _hold = turned > _turnAngle ? _hold + 1 : 0;
      done = _hold >= _holdFrames;
    }

    if (!done) return;

    final shot = await _takeShot(run, resume: true);
    if (shot == null || run != _run) return;
    _frames.add(shot);
    setState(() {
      _index++;
      _needCentre = true;
      _hold = 0;
    });
    _deadline = DateTime.now().add(_stepTimeout);
  }

  Future<Uint8List?> _takeShot(int run, {required bool resume}) async {
    final c = _camera;
    if (c == null) return null;
    _capturing = true;
    try {
      await c.stopImageStream();
      final file = await c.takePicture();
      final bytes = await File(file.path).readAsBytes();
      try {
        await File(file.path).delete();
      } catch (_) {}
      if (run != _run) return null;
      _trackId = null; // tracking restarts with the stream
      if (resume) await _startStream(run);
      return bytes;
    } catch (_) {
      if (run == _run && mounted) {
        _abort(_t('Capture failed. Try again.', 'Imeshindikana. Jaribu tena.'));
      }
      return null;
    } finally {
      _capturing = false;
    }
  }

  Future<void> _finish(int run) async {
    final selfie = await _takeShot(run, resume: false);
    if (selfie == null || run != _run || !mounted) return;

    final auth = context.read<AuthProvider>();
    setState(() => _phase = _Phase.uploading);
    await _release();

    final ok = await auth.submitFaceEvidence(
      challengeId: _challenge!.id,
      frames: List.of(_frames),
      selfie: selfie,
    );
    if (!mounted || run != _run) return;
    if (ok) {
      Navigator.of(context).pushReplacementNamed(
        AppRoutes.registerStep5,
        arguments: {'draftId': widget.draftId},
      );
      return;
    }
    _abort(auth.errorMessage ??
        _t('Could not save. Try again.', 'Imeshindwa kuhifadhi. Jaribu tena.'));
  }

  InputImage? _inputImage(CameraImage image, CameraDescription camera) {
    final rotation =
        InputImageRotationValue.fromRawValue(camera.sensorOrientation) ??
            InputImageRotation.rotation0deg;
    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (format == null) return null;

    final buffer = WriteBuffer();
    for (final plane in image.planes) {
      buffer.putUint8List(plane.bytes);
    }

    return InputImage.fromBytes(
      bytes: buffer.done().buffer.asUint8List(),
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: image.planes.first.bytesPerRow,
      ),
    );
  }

  // ── UI ──────────────────────────────────────────────────
  String _instruction() {
    if (_phase == _Phase.uploading) {
      return _t('Saving…', 'Inahifadhi…');
    }
    if (_phase == _Phase.idle) {
      return _t(
          'Use good light and remove hats or dark glasses. Follow each instruction.',
          'Tumia mwanga mzuri, vua kofia au miwani ya giza. Fuata kila maelekezo.');
    }
    final c = _challenge;
    if (c == null) return _t('Preparing…', 'Inaandaa…');
    if (_needCentre) {
      return _t('Look straight at the camera', 'Tazama moja kwa moja kwenye kamera');
    }
    final text = switch (c.steps[_index]) {
      'left' => _t('Turn your head to YOUR LEFT', 'Geuza kichwa KUSHOTO kwako'),
      'right' => _t('Turn your head to YOUR RIGHT', 'Geuza kichwa KULIA kwako'),
      _ => _t('Blink your eyes', 'Pepesa macho'),
    };
    return '(${_index + 1}/${c.steps.length}) $text';
  }

  @override
  Widget build(BuildContext context) {
    final p = RegPalette.of(context);
    final c = _camera;
    final size = c?.value.previewSize;

    return RegisterShell(
      step: 4,
      total: 7,
      title: _t('Face check', 'Uhakiki wa uso'),
      subtitle: _instruction(),
      showNext: false,
      backEnabled: _phase == _Phase.idle,
      isLoading: _phase == _Phase.uploading,
      bottom: FilledButton.icon(
        onPressed: _phase == _Phase.idle ? _start : null,
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        icon: const Icon(Icons.face_retouching_natural),
        label: Text(_error == null
            ? _t('Start face check', 'Anza uhakiki')
            : _t('Try again', 'Jaribu tena')),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The instruction sits above the preview so it is always in view.
          Text(_instruction(),
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w700, color: p.text)),
          const SizedBox(height: 12),
          SizedBox(
            height: 380,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: c != null && size != null
                  ? FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: size.height,
                  height: size.width,
                  child: CameraPreview(c),
                ),
              )
                  : Container(
                color: p.field,
                child: Icon(Icons.face_rounded, size: 80, color: p.muted),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ],
      ),
    );
  }
}