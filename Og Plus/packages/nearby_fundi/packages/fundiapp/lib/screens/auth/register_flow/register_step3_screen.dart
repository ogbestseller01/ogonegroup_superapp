// lib/screens/auth/register_flow/register_step3_screen.dart
//
// Thumb PHOTO taken with the rear camera. Phone fingerprint sensors never
// give apps the fingerprint image, so this is not a scanner template.
import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:provider/provider.dart';

import '../../../config/app_routes.dart';
import '../../../providers/auth_provider.dart';
import '../../../widgets/register_shell.dart';

// Tune on real phones.
const double _minSharpness = 60;
const double _minLight = 60;
const double _maxLight = 215;

class _Processed {
  final Uint8List? jpg;
  final String? problem; // 'dark' | 'bright' | 'blurry' | 'unreadable'
  const _Processed({this.jpg, this.problem});
}

/// Runs in a background isolate: crop the guide area and check quality.
_Processed _processThumb(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return const _Processed(problem: 'unreadable');
  final full = img.bakeOrientation(decoded);

  final w = (full.width * 0.6).round();
  final h = (full.height * 0.5).round();
  final crop = img.copyCrop(full,
      x: (full.width - w) ~/ 2, y: (full.height - h) ~/ 2, width: w, height: h);
  final out = img.copyResize(crop, width: 480);

  final gw = out.width, gh = out.height;
  final g = Float64List(gw * gh);
  var light = 0.0;
  for (var y = 0; y < gh; y++) {
    for (var x = 0; x < gw; x++) {
      final v = out.getPixel(x, y).luminance.toDouble();
      g[y * gw + x] = v;
      light += v;
    }
  }
  light /= g.length;
  if (light < _minLight) return const _Processed(problem: 'dark');
  if (light > _maxLight) return const _Processed(problem: 'bright');

  var sum = 0.0, sq = 0.0, n = 0;
  for (var y = 1; y < gh - 1; y++) {
    for (var x = 1; x < gw - 1; x++) {
      final i = y * gw + x;
      final lap = g[i - 1] + g[i + 1] + g[i - gw] + g[i + gw] - 4 * g[i];
      sum += lap;
      sq += lap * lap;
      n++;
    }
  }
  final mean = sum / n;
  if (sq / n - mean * mean < _minSharpness) {
    return const _Processed(problem: 'blurry');
  }

  return _Processed(jpg: img.encodeJpg(out, quality: 90));
}

class RegisterStep3Screen extends StatefulWidget {
  final int draftId;
  const RegisterStep3Screen({super.key, required this.draftId});

  @override
  State<RegisterStep3Screen> createState() => _RegisterStep3ScreenState();
}

class _RegisterStep3ScreenState extends State<RegisterStep3Screen>
    with WidgetsBindingObserver {
  CameraController? _camera;
  bool _opening = false;
  bool _busy = false;
  bool _torch = false;
  String _hand = 'right';
  Uint8List? _photo;
  String? _error;

  String _t(String en, String sw) =>
      Localizations.localeOf(context).languageCode == 'sw' ? sw : en;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _openCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _camera?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      final c = _camera;
      _camera = null;
      _torch = false;
      c?.dispose();
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed && _camera == null) {
      _openCamera();
    }
  }

  Future<void> _openCamera() async {
    if (_opening) return;
    _opening = true;
    try {
      final cameras = await availableCameras();
      final back = cameras.firstWhere(
            (c) => c.lensDirection == CameraLensDirection.back,
      );
      final c = CameraController(back, ResolutionPreset.veryHigh,
          enableAudio: false);
      await c.initialize();
      try {
        await c.setFlashMode(FlashMode.off);
        await c.setFocusMode(FocusMode.auto);
      } catch (_) {}
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() => _camera = c);
    } catch (e) {
      if (mounted) {
        setState(() => _error = _t(
            'Could not open the camera. Allow camera access and try again.',
            'Imeshindwa kufungua kamera. Ruhusu kamera kisha jaribu tena.'));
      }
    } finally {
      _opening = false;
    }
  }

  Future<void> _toggleTorch() async {
    try {
      await _camera?.setFlashMode(_torch ? FlashMode.off : FlashMode.torch);
      if (mounted) setState(() => _torch = !_torch);
    } catch (_) {}
  }

  String _problemText(String problem) => switch (problem) {
    'dark' => _t('Too dark. Add light.', 'Giza sana. Ongeza mwanga.'),
    'bright' => _t('Too bright. Turn off the light.',
        'Mwanga mkali sana. Zima taa.'),
    'blurry' => _t('Blurry. Hold still and try again.',
        'Picha haiko wazi. Tulia kisha jaribu tena.'),
    _ => _t('Could not read the photo.', 'Imeshindwa kusoma picha.'),
  };

  Future<void> _capture() async {
    final c = _camera;
    if (c == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await c.takePicture();
      final result =
      await compute(_processThumb, await File(file.path).readAsBytes());
      try {
        await File(file.path).delete();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _photo = result.jpg;
        if (result.problem != null) _error = _problemText(result.problem!);
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            _t('Capture failed. Try again.', 'Imeshindikana. Jaribu tena.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    final photo = _photo;
    if (photo == null || _busy) return;
    final auth = context.read<AuthProvider>();
    if (!auth.hasRegistrationToken) {
      Navigator.of(context).pushReplacementNamed(AppRoutes.registerStep1);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final ok = await auth.submitThumb(hand: _hand, jpg: photo);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pushReplacementNamed(
        AppRoutes.registerStep4,
        arguments: {'draftId': widget.draftId},
      );
      return;
    }
    setState(() {
      _busy = false;
      _error = auth.errorMessage ??
          _t('Could not save. Try again.', 'Imeshindwa kuhifadhi. Jaribu tena.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = RegPalette.of(context);
    final side = _hand == 'left' ? _t('LEFT', 'KUSHOTO') : _t('RIGHT', 'KULIA');

    return RegisterShell(
      step: 3,
      total: 7,
      title: _t('Thumb capture', 'Picha ya dole gumba'),
      subtitle: _t(
          'Place your $side thumb pad inside the oval, about 10 cm from the camera.',
          'Weka dole gumba la $side ndani ya duara, takribani sm 10 kutoka kwenye kamera.'),
      showNext: false,
      backEnabled: !_busy,
      isLoading: _busy,
      bottom: _footer(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<String>(
            segments: [
              ButtonSegment(
                  value: 'left',
                  label: Text(_t('Left thumb', 'Gumba la kushoto'))),
              ButtonSegment(
                  value: 'right',
                  label: Text(_t('Right thumb', 'Gumba la kulia'))),
            ],
            selected: {_hand},
            onSelectionChanged: _busy
                ? null
                : (s) => setState(() {
              _hand = s.first;
              _photo = null;
            }),
          ),
          const SizedBox(height: 14),
          SizedBox(height: 400, child: _preview(p)),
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

  Widget _preview(RegPalette p) {
    final photo = _photo;
    if (photo != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Image.memory(photo, fit: BoxFit.contain),
      );
    }
    final c = _camera;
    final size = c?.value.previewSize;
    if (c == null || size == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        fit: StackFit.expand,
        children: [
          FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: size.height,
              height: size.width,
              child: CameraPreview(c),
            ),
          ),
          Center(
            child: Container(
              width: 170,
              height: 260,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(100),
                border: Border.all(color: Colors.white, width: 3),
              ),
            ),
          ),
          Positioned(
            top: 10,
            right: 10,
            child: IconButton.filled(
              onPressed: _toggleTorch,
              icon: Icon(_torch ? Icons.flash_on : Icons.flash_off),
            ),
          ),
        ],
      ),
    );
  }

  Widget _footer() {
    if (_photo == null) {
      return FilledButton.icon(
        onPressed: _busy || _camera == null
            ? (_camera == null && !_busy ? _openCamera : null)
            : _capture,
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        icon: const Icon(Icons.camera_alt_rounded),
        label: Text(_t('Capture thumb', 'Piga picha')),
      );
    }
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: _busy ? null : () => setState(() => _photo = null),
            style:
            OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            child: Text(_t('Retake', 'Rudia')),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton(
            onPressed: _busy ? null : _submit,
            style:
            FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            child: Text(_t('Confirm', 'Thibitisha')),
          ),
        ),
      ],
    );
  }
}