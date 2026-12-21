// lib/screens/auth/register_flow/register_step4_screen.dart
//
// Simple, forgiving face check (server contract unchanged):
//   1. Face found  -> 2. server challenge (left / right / blink, any order)
//   3. one frame per action + a straight selfie -> upload.
// Waits for Start; user can also Stop mid-scan. Small problems only show a hint; they never fail the user.
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:provider/provider.dart';

import '../../../config/app_routes.dart';
import '../../../l10n/app_localizations.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/biometric_api.dart';
import '../../../services/face_check/camera_frame.dart';
import '../../../widgets/register_shell.dart';

// ── Tuning (all in one place) ───────────────────────────────
const bool _invertYawAndroid = false;
const bool _invertYawIos = false;

const double _minFaceWidth = 0.18; // face width / image width (far faces OK)
const double _maxFaceWidth = 0.95;
const double _maxOffsetX = 0.30; // from image centre
const double _maxOffsetY = 0.32;
const double _minBrightness = 25; // 0..255
const double _maxStartYaw = 28; // face must roughly face the camera to start
const double _turnDegrees = 12; // head turn needed
const double _selfieYaw = 16;
const double _blinkMaxYaw = 28;

const int _findHoldMs = 500; // face must be seen this long before start
const int _turnHoldMs = 150;
const int _cooldownMs = 450; // pause after each captured step
const int _softPassMs = 7000; // capture anyway if an action is not confirmed
const int _selfieWaitMs = 3000;
const int _frameGapMs = 120; // ~8 fps analysis, light on weak phones
const int _findTimeoutMs = 60000;
const int _challengeTimeoutMs = 95000; // server challenge lives 120 s

// The server rejects a check finished in under 4 s.
const Duration _minChallengeTime = Duration(milliseconds: 4600);

enum _Stage { idle, starting, scanning, uploading }

enum _Phase { finding, waitingServer, steps, selfie, done }

enum _Hint {
  noFace,
  moveCloser,
  moveBack,
  centreFace,
  moreLight,
  lookStraight,
  holdStill,
  turnLeft,
  turnRight,
  blink,
}

class _Reading {
  final double width, cx, cy, yaw, pitch;
  final double? eye; // average eye-open probability, null if unknown
  final double brightness;
  const _Reading({
    required this.width,
    required this.cx,
    required this.cy,
    required this.yaw,
    required this.pitch,
    required this.eye,
    required this.brightness,
  });
}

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
      enableTracking: false,
      minFaceSize: 0.1, // see small / far faces too
    ),
  );

  CameraController? _camera;
  Future<void>? _releasing;
  Timer? _timer;

  _Stage _stage = _Stage.idle;
  _Phase _phase = _Phase.finding;
  final Stopwatch _clock = Stopwatch();
  final Stopwatch _challengeClock = Stopwatch();

  FaceChallenge? _challenge;
  List<String> _steps = const [];
  int _stepIdx = 0;
  final List<CameraFrame> _evidence = [];

  // baseline (the user's own straight pose)
  double _baseYaw = 0, _basePitch = 0, _baseEye = 0.9;
  final List<_Reading> _samples = [];
  int? _stableSince;

  // per-step state
  int _stepStart = 0;
  int _lastPass = 0;
  int _selfieStart = 0;
  int? _turnSince;
  int? _closedAt;
  CameraFrame? _closedFrame;
  int _lastFrameMs = -1000;

  _Hint _hint = _Hint.noFace;
  double _progress = 0;
  bool _detecting = false;
  int _badFrames = 0;
  int _run = 0; // bumps on every start/stop so old async work is ignored
  String? _error;

  AppLocalizations get _l10n => AppLocalizations.of(context)!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SystemChrome.setPreferredOrientations(const []);
    _run++;
    _release().whenComplete(_detector.close);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final hidden = state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden;
    final interrupted = (_stage == _Stage.starting && hidden) ||
        (_stage == _Stage.scanning &&
            (hidden || state == AppLifecycleState.inactive));
    if (interrupted && mounted) {
      _abort(_l10n.faceCheckInterrupted);
    }
  }

  // ── Flow ────────────────────────────────────────────────
  Future<void> _start() async {
    if (_stage != _Stage.idle) return;
    final auth = context.read<AuthProvider>();
    if (!auth.hasRegistrationToken) {
      Navigator.of(context).pushReplacementNamed(AppRoutes.registerStep1);
      return;
    }

    final run = ++_run;
    setState(() {
      _stage = _Stage.starting;
      _phase = _Phase.finding;
      _error = null;
      _challenge = null;
      _steps = const [];
      _stepIdx = 0;
      _evidence.clear();
      _samples.clear();
      _stableSince = null;
      _turnSince = null;
      _closedAt = null;
      _closedFrame = null;
      _hint = _Hint.noFace;
      _progress = 0;
      _badFrames = 0;
      _lastFrameMs = -1000;
    });

    CameraController? camera;
    try {
      await _releasing; // previous camera must be fully closed
      final cameras = await availableCameras();
      final front = cameras.firstWhere(
            (c) => c.lensDirection == CameraLensDirection.front,
      );
      camera = CameraController(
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
      setState(() => _stage = _Stage.scanning);

      _clock
        ..reset()
        ..start();
      _timer = Timer.periodic(
          const Duration(milliseconds: 500), (_) => _tick(run));
      await camera.startImageStream((image) => _onFrame(image, run));
    } on CameraException catch (e) {
      debugPrint('face camera: ${e.code} ${e.description}');
      if (_camera != camera) await camera?.dispose();
      if (!mounted || run != _run) return;
      _abort(e.code.startsWith('CameraAccess')
          ? _l10n.faceCheckPermissionDenied
          : _l10n.faceCheckCameraOpenFailed);
    } catch (e) {
      debugPrint('face start: $e');
      if (!mounted || run != _run) return;
      _abort(_l10n.faceCheckCameraOpenFailed);
    }
  }

  void _stop() {
    _run++; // ignore any camera or server work still running
    _release();
    _evidence.clear();
    _closedFrame = null;
    setState(() {
      _stage = _Stage.idle;
      _phase = _Phase.finding;
      _challenge = null;
      _steps = const [];
      _stepIdx = 0;
      _error = null;
      _progress = 0;
    });
  }

  void _tick(int run) {
    if (!mounted || run != _run) return;
    final ms = _clock.elapsedMilliseconds;
    if (_phase == _Phase.finding && ms > _findTimeoutMs) {
      _abort(_l10n.faceCheckNoFaceTimeout);
    } else if (_challenge != null &&
        _challengeClock.elapsedMilliseconds > _challengeTimeoutMs &&
        _phase != _Phase.done) {
      _abort(_l10n.faceCheckTimeout);
    }
  }

  Future<void> _release() {
    _timer?.cancel();
    _timer = null;
    final c = _camera;
    _camera = null;
    if (c == null) return _releasing ?? Future<void>.value();
    return _releasing = () async {
      try {
        if (c.value.isStreamingImages) await c.stopImageStream();
      } catch (_) {}
      try {
        await c.dispose();
      } catch (_) {}
    }();
  }

  void _abort(String message) {
    _run++;
    _release();
    _evidence.clear();
    _closedFrame = null;
    if (!mounted) return;
    setState(() {
      _stage = _Stage.idle;
      _error = message;
      _progress = 0;
    });
  }

  // ── Frames ──────────────────────────────────────────────
  Future<void> _onFrame(CameraImage image, int run) async {
    if (_detecting || run != _run || _stage != _Stage.scanning) return;
    final now = _clock.elapsedMilliseconds;
    if (now - _lastFrameMs < _frameGapMs) return;
    final camera = _camera;
    if (camera == null) return;
    _detecting = true;
    _lastFrameMs = now;
    try {
      final frame = CameraFrame.fromImage(image, camera.description);
      if (frame == null) {
        _countBadFrame('format ${image.format.raw}');
        return;
      }
      final faces = await _detector.processImage(frame.toInputImage());
      if (!mounted || run != _run || _stage != _Stage.scanning) return;
      _badFrames = 0;
      _process(_reading(faces, frame), frame, run);
    } catch (e) {
      if (run == _run) _countBadFrame('$e');
    } finally {
      _detecting = false;
    }
  }

  void _countBadFrame(String why) {
    if (_badFrames == 0) debugPrint('face frame problem: $why');
    if (++_badFrames >= 30 && mounted) {
      _abort(_l10n.faceCheckCameraUnreadable);
    }
  }

  /// Uses the LARGEST face, so a person passing behind never fails the check.
  _Reading? _reading(List<Face> faces, CameraFrame frame) {
    if (faces.isEmpty) return null;
    final face = faces.reduce(
            (a, b) => a.boundingBox.width >= b.boundingBox.width ? a : b);
    var yaw = face.headEulerAngleY ?? 0;
    if (Platform.isAndroid ? _invertYawAndroid : _invertYawIos) yaw = -yaw;
    final box = face.boundingBox;
    final l = face.leftEyeOpenProbability;
    final r = face.rightEyeOpenProbability;
    final eye = (l == null && r == null)
        ? null
        : ((l ?? r!) + (r ?? l!)) / 2;
    return _Reading(
      width: box.width / frame.uprightWidth,
      cx: box.center.dx / frame.uprightWidth,
      cy: box.center.dy / frame.uprightHeight,
      yaw: yaw,
      pitch: face.headEulerAngleX ?? 0,
      eye: eye,
      brightness: frame.brightness,
    );
  }

  void _setHint(_Hint h, [double p = 0]) {
    if (h == _hint && (p - _progress).abs() < 0.02) return;
    setState(() {
      _hint = h;
      _progress = p.clamp(0.0, 1.0).toDouble();
    });
  }

  void _process(_Reading? s, CameraFrame frame, int run) {
    final now = _clock.elapsedMilliseconds;

    if (s == null) {
      // No face: only a hint. Never a failure.
      if (_phase == _Phase.finding) {
        _stableSince = null;
        _samples.clear();
      }
      _turnSince = null;
      _setHint(_Hint.noFace);
      return;
    }

    switch (_phase) {
      case _Phase.finding:
        _finding(s, now, run);
      case _Phase.waitingServer:
        _setHint(_Hint.holdStill, 1);
      case _Phase.steps:
        _runStep(s, frame, now);
      case _Phase.selfie:
        _selfie(s, frame, now, run);
      case _Phase.done:
        break;
    }
  }

  // ── 1. find a face ──────────────────────────────────────
  void _finding(_Reading s, int now, int run) {
    _Hint? problem;
    if (s.width < _minFaceWidth) {
      problem = _Hint.moveCloser;
    } else if (s.width > _maxFaceWidth) {
      problem = _Hint.moveBack;
    } else if ((s.cx - 0.5).abs() > _maxOffsetX ||
        (s.cy - 0.5).abs() > _maxOffsetY) {
      problem = _Hint.centreFace;
    } else if (s.brightness < _minBrightness) {
      problem = _Hint.moreLight;
    } else if (s.yaw.abs() > _maxStartYaw) {
      problem = _Hint.lookStraight;
    }

    if (problem != null) {
      _stableSince = null;
      _samples.clear();
      _setHint(problem);
      return;
    }

    _stableSince ??= now;
    _samples.add(s);
    final held = now - _stableSince!;
    _setHint(_Hint.holdStill, held / _findHoldMs);
    if (held < _findHoldMs || _samples.length < 3) return;

    double avg(double Function(_Reading) f) =>
        _samples.map(f).reduce((a, b) => a + b) / _samples.length;
    _baseYaw = avg((x) => x.yaw);
    _basePitch = avg((x) => x.pitch);
    final eyes = _samples.map((x) => x.eye).whereType<double>().toList();
    _baseEye = eyes.isEmpty
        ? 0.9
        : (eyes.reduce((a, b) => a + b) / eyes.length).clamp(0.5, 1.0);

    _phase = _Phase.waitingServer;
    _requestChallenge(run);
  }

  /// Asked only once a face is found, so a badly held phone does not use up
  /// the server's limited number of challenges.
  Future<void> _requestChallenge(int run) async {
    final auth = context.read<AuthProvider>();
    final challenge = await auth.requestFaceChallenge();
    if (!mounted || run != _run) return;
    const known = {'left', 'right', 'blink'};
    if (challenge == null) {
      _abort(auth.errorMessage ?? _l10n.faceCheckStartFailed);
      return;
    }
    if (challenge.steps.isEmpty || !challenge.steps.every(known.contains)) {
      _abort(_l10n.faceCheckUpdateApp);
      return;
    }
    _challenge = challenge;
    _steps = List.of(challenge.steps);
    _stepIdx = 0;
    _challengeClock
      ..reset()
      ..start();
    final now = _clock.elapsedMilliseconds;
    _stepStart = now;
    _lastPass = now;
    _turnSince = null;
    _closedAt = null;
    _closedFrame = null;
    setState(() {
      _phase = _Phase.steps;
      _hint = _hintFor(_steps[0]);
      _progress = 0;
    });
  }

  // ── 2. actions ──────────────────────────────────────────
  _Hint _hintFor(String step) => switch (step) {
    'left' => _Hint.turnLeft,
    'right' => _Hint.turnRight,
    _ => _Hint.blink,
  };

  void _runStep(_Reading s, CameraFrame frame, int now) {
    if (now - _lastPass < _cooldownMs) return;
    final step = _steps[_stepIdx];

    // Not confirmed in time: keep the frame anyway (admin reviews frames).
    if (now - _stepStart > _softPassMs) {
      _pass(_closedFrame ?? frame, now);
      return;
    }

    if (step == 'blink') {
      _blink(s, frame, now);
    } else {
      _turn(s, step, frame, now);
    }
  }

  void _turn(_Reading s, String step, CameraFrame frame, int now) {
    final sign = step == 'left' ? 1.0 : -1.0;
    final turned = (s.yaw - _baseYaw) * sign;
    final ok = turned > _turnDegrees;

    if (ok) {
      _turnSince ??= now;
      if (now - _turnSince! >= _turnHoldMs) {
        _pass(frame, now);
        return;
      }
    } else {
      _turnSince = null;
    }
    _setHint(_hintFor(step), (turned / _turnDegrees) * 0.9);
  }

  void _blink(_Reading s, CameraFrame frame, int now) {
    final eye = s.eye;
    if ((s.yaw - _baseYaw).abs() > _blinkMaxYaw) {
      _setHint(_Hint.lookStraight);
      return;
    }
    if (eye == null) {
      _setHint(_Hint.blink); // cannot measure: soft-pass will handle it
      return;
    }
    final closedThr = math.min(0.35, _baseEye * 0.5);
    final openThr = math.max(0.40, _baseEye * 0.7);

    if (_closedAt == null) {
      if (eye < closedThr) {
        _closedAt = now;
        _closedFrame = frame; // eyes-closed frame is the evidence
        _setHint(_Hint.blink, 0.5);
      } else {
        _setHint(_Hint.blink);
      }
      return;
    }
    if (eye >= openThr) {
      _pass(_closedFrame ?? frame, now);
    } else if (now - _closedAt! > 1800) {
      _closedAt = null; // eyes kept shut: look for a new blink
      _closedFrame = null;
    }
  }

  void _pass(CameraFrame frame, int now) {
    _evidence.add(frame);
    HapticFeedback.mediumImpact();
    _stepIdx++;
    _lastPass = now;
    _stepStart = now;
    _turnSince = null;
    _closedAt = null;
    _closedFrame = null;
    if (_stepIdx >= _steps.length) {
      _phase = _Phase.selfie;
      _selfieStart = now;
      setState(() {
        _hint = _Hint.lookStraight;
        _progress = 0;
      });
    } else {
      setState(() {
        _hint = _hintFor(_steps[_stepIdx]);
        _progress = 0;
      });
    }
  }

  // ── 3. straight selfie ──────────────────────────────────
  void _selfie(_Reading s, CameraFrame frame, int now, int run) {
    if (now - _lastPass < _cooldownMs) return;
    final frontal = (s.yaw - _baseYaw).abs() < _selfieYaw &&
        s.width >= _minFaceWidth;
    if (frontal || now - _selfieStart > _selfieWaitMs) {
      _phase = _Phase.done;
      _finish(frame, run);
    } else {
      _setHint(_Hint.lookStraight);
    }
  }

  Future<void> _finish(CameraFrame selfie, int run) async {
    final challenge = _challenge;
    if (challenge == null || _evidence.length != challenge.steps.length) {
      _abort(_l10n.faceCheckCaptureFailed);
      return;
    }
    final auth = context.read<AuthProvider>();
    final frames = [..._evidence, selfie];
    setState(() => _stage = _Stage.uploading);
    await _release();

    try {
      final jpgs = await compute(encodeFrames, frames);
      final wait = _minChallengeTime - _challengeClock.elapsed;
      if (wait > Duration.zero) await Future<void>.delayed(wait);
      if (!mounted || run != _run) return;

      final ok = await auth.submitFaceEvidence(
        challengeId: challenge.id,
        frames: jpgs.sublist(0, jpgs.length - 1),
        selfie: jpgs.last,
      );
      if (!mounted || run != _run) return;
      if (ok) {
        Navigator.of(context).pushReplacementNamed(
          AppRoutes.registerStep5,
          arguments: {'draftId': widget.draftId},
        );
        return;
      }
      _abort(auth.errorMessage ?? _l10n.faceCheckSaveFailed);
    } catch (e) {
      debugPrint('face upload: $e');
      if (mounted && run == _run) {
        _abort(_l10n.faceCheckSaveFailed);
      }
    }
  }

  // ── Text ────────────────────────────────────────────────
  String _hintText(_Hint h, AppLocalizations l10n) => switch (h) {
    _Hint.noFace => l10n.faceHintNoFace,
    _Hint.moveCloser => l10n.faceHintMoveCloser,
    _Hint.moveBack => l10n.faceHintMoveBack,
    _Hint.centreFace => l10n.faceHintCentreFace,
    _Hint.moreLight => l10n.faceHintMoreLight,
    _Hint.lookStraight => l10n.faceHintLookStraight,
    _Hint.holdStill => l10n.faceHintHoldStill,
    _Hint.turnLeft => l10n.faceHintTurnLeft,
    _Hint.turnRight => l10n.faceHintTurnRight,
    _Hint.blink => l10n.faceHintBlink,
  };

  String _instruction(AppLocalizations l10n) => switch (_stage) {
    _Stage.idle => _error == null
        ? l10n.faceCheckReady
        : l10n.faceCheckRetryPrompt,
    _Stage.starting => l10n.faceCheckOpeningCamera,
    _Stage.scanning => _hintText(_hint, l10n),
    _Stage.uploading => l10n.faceCheckSaving,
  };

  // ── UI ──────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final p = RegPalette.of(context);
    final l10n = _l10n;
    final scanning = _stage == _Stage.scanning;

    return RegisterShell(
      step: 4,
      total: 7,
      title: l10n.faceCheckTitle,
      subtitle: l10n.faceCheckSubtitle,
      showNext: false,
      backEnabled: _stage == _Stage.idle,
      isLoading: _stage == _Stage.uploading,
      bottom: FilledButton.icon(
        onPressed: scanning ? _stop : (_stage == _Stage.idle ? _start : null),
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          backgroundColor: scanning ? Theme.of(context).colorScheme.error : null,
        ),
        icon: Icon(scanning ? Icons.stop_rounded : Icons.play_arrow_rounded),
        label: Text(scanning
            ? l10n.faceCheckStop
            : (_error == null ? l10n.faceCheckStart : l10n.faceCheckTryAgain)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_stage == _Stage.idle) ...[
            Text(l10n.faceCheckTips,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13.5, color: p.muted)),
            const SizedBox(height: 10),
          ],
          if (scanning && _phase == _Phase.steps)
            Text(l10n.faceCheckStepOf(_stepIdx + 1, _steps.length),
                textAlign: TextAlign.center,
                style: TextStyle(color: p.muted)),
          Semantics(
            liveRegion: true,
            child: Text(_instruction(l10n),
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 19, fontWeight: FontWeight.w700, color: p.text)),
          ),
          const SizedBox(height: 10),
          if (_steps.isNotEmpty) _stepDots(p),
          const SizedBox(height: 10),
          SizedBox(height: 400, child: Center(child: _preview(p))),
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

  Widget _stepDots(RegPalette p) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: List.generate(
      _steps.length,
          (i) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Icon(
          i < _stepIdx
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked,
          size: 20,
          color: i < _stepIdx ? Colors.green : p.muted,
        ),
      ),
    ),
  );

  Widget _preview(RegPalette p) {
    final c = _camera;
    final size = c?.value.previewSize;
    if (_stage != _Stage.scanning || c == null || size == null) {
      return Icon(Icons.face_rounded, size: 120, color: p.muted);
    }
    final ratio =
        math.min(size.width, size.height) / math.max(size.width, size.height);
    final arrow = switch (_hint) {
      _Hint.turnLeft => Icons.arrow_back_rounded,
      _Hint.turnRight => Icons.arrow_forward_rounded,
      _ => null,
    };

    return AspectRatio(
      aspectRatio: ratio,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CameraPreview(c),
            CustomPaint(painter: _OvalPainter(_progress)),
            if (arrow != null)
              Align(
                alignment: Alignment(_hint == _Hint.turnLeft ? -0.9 : 0.9, 0),
                child: Icon(arrow, size: 48, color: Colors.white),
              ),
          ],
        ),
      ),
    );
  }
}

class _OvalPainter extends CustomPainter {
  final double progress;
  const _OvalPainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final oval = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: size.width * 0.68,
      height: size.height * 0.64,
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = Colors.white;
    canvas.drawOval(oval, line);
    if (progress > 0) {
      canvas.drawArc(
        oval,
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..color = Colors.greenAccent,
      );
    }
  }

  @override
  bool shouldRepaint(_OvalPainter old) => old.progress != progress;
}