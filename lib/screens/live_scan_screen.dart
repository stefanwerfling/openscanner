import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../l10n/l10n.dart';
import '../models/document.dart';
import '../services/image_processing.dart';
import '../services/ocr_service.dart';
import '../services/page_detector.dart';
import '../widgets/common.dart';

/// A captured page: photo and detected crop.
class LiveScanResult {
  const LiveScanResult(this.path, this.crop);
  final String path;
  final List<double>? crop;
}

/// Live scanner: detects the page in the camera image, captures
/// automatically as soon as it is held steady, then waits for the next page
/// and skips duplicate pages.
///
/// Returns the captured pages (or `null` if cancelled).
class LiveScanScreen extends StatefulWidget {
  const LiveScanScreen({super.key, this.maxPages = 100});

  final int maxPages;

  @override
  State<LiveScanScreen> createState() => _LiveScanScreenState();
}

// Thresholds for the live logic.
const _stableTime = Duration(milliseconds: 700);
const _maxMovement = 0.02; // relative corner movement between two frames
const _liveDuplicate = 0.88; // signature similarity: "already scanned"
const _pageChanged = 0.7; // below this the sheet counts as changed
const _lostFramesToRearm = 4;

class _Capture {
  _Capture(this.path, this.liveQuad, this.liveSig, this.liveAspect);

  final String path;
  final List<double>? liveQuad;
  final Float32List? liveSig;
  final double liveAspect;
  List<double>? crop;
  String? preview;
  PageFingerprint? fingerprint;
  bool processing = true;
}

class _LiveScanScreenState extends State<LiveScanScreen> with WidgetsBindingObserver {
  CameraController? _controller;
  String? _error;
  bool _auto = true;
  bool _torch = false;

  // Live detection
  bool _frameBusy = false;
  List<double>? _quad;
  List<double>? _lastQuad;
  DateTime? _stableSince;
  double _stableProgress = 0;
  int _lostFrames = 0;
  int? _liveDupOf;
  Float32List? _sig;
  double? _aspect;

  // Capture
  bool _armed = true;
  bool _capturing = false;
  bool _flash = false;
  Float32List? _lastCaptureSig;
  final _captures = <_Capture>[];
  Future<void> _pipeline = Future.value();
  TextRecognizer? _recognizer;
  Directory? _tmp;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    if (OcrService.isSupported) _recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    _initCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SystemChrome.setPreferredOrientations([]);
    _controller?.dispose();
    _recognizer?.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _controller;
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      if (c != null) {
        _controller = null;
        _torch = false;
        c.dispose();
        if (mounted) setState(() {});
      }
    } else if (state == AppLifecycleState.resumed && c == null) {
      _initCamera();
    }
  }

  Future<void> _initCamera() async {
    try {
      _tmp ??= await getTemporaryDirectory();
      final cams = await availableCameras();
      if (cams.isEmpty) {
        if (mounted) setState(() => _error = context.l10n.noCameraFound);
        return;
      }
      final back = cams.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cams.first,
      );
      final c = CameraController(
        back,
        ResolutionPreset.max,
        enableAudio: false,
        imageFormatGroup: Platform.isIOS ? ImageFormatGroup.bgra8888 : ImageFormatGroup.yuv420,
      );
      await c.initialize();
      await c.lockCaptureOrientation(DeviceOrientation.portraitUp);
      await c.setFlashMode(FlashMode.off);
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        _controller = c;
        _error = null;
      });
      await c.startImageStream(_onFrame);
    } on CameraException catch (e) {
      if (mounted) {
        setState(
          () => _error = e.code == 'CameraAccessDenied'
              ? context.l10n.cameraAccessDenied
              : context.l10n.cameraError(e.description ?? e.code),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = context.l10n.cameraError('$e'));
    }
  }

  // --- Live frames ----------------------------------------------------------

  Future<void> _onFrame(CameraImage image) async {
    final c = _controller;
    if (_frameBusy || _capturing || c == null || !mounted) return;
    _frameBusy = true;
    try {
      final plane = image.planes.first;
      final bgra = image.format.group == ImageFormatGroup.bgra8888;
      final yuv = !bgra && image.planes.length >= 3;
      final landscape = image.width > image.height;
      GrayImage sample({required bool whiteness}) => sampleLuma(
        plane.bytes,
        width: image.width,
        height: image.height,
        rowStride: plane.bytesPerRow,
        pixelStride: bgra ? 4 : (plane.bytesPerPixel ?? 1),
        quarterTurns: landscape ? c.description.sensorOrientation ~/ 90 : 0,
        bgra: bgra,
        u: yuv ? image.planes[1].bytes : null,
        v: yuv ? image.planes[2].bytes : null,
        uvRowStride: yuv ? image.planes[1].bytesPerRow : 0,
        uvPixelStride: yuv ? (image.planes[1].bytesPerPixel ?? 1) : 1,
        whiteness: whiteness,
      );
      // Both images are sampled here, because the camera buffer is only
      // valid during this callback; the brightness image is only analyzed
      // if nothing is found in the whiteness image (colored cards).
      final white = sample(whiteness: true);
      final luma = yuv || bgra ? sample(whiteness: false) : null;
      final result = await _analyzeLive(white, luma);
      if (mounted) _handleLive(result.$1, result.$2, white.width / white.height);
    } catch (e) {
      debugPrint('Live detection: $e');
    } finally {
      _frameBusy = false;
    }
  }

  void _handleLive(List<double>? quad, Float32List? sig, double aspect) {
    final now = DateTime.now();
    _sig = sig;
    _aspect = aspect;
    if (quad == null) {
      _lostFrames++;
      if (_lostFrames >= _lostFramesToRearm) {
        _armed = true;
        _quad = null;
      }
      _lastQuad = null;
      _stableSince = null;
      _liveDupOf = null;
      setState(() => _stableProgress = 0);
      return;
    }
    _lostFrames = 0;
    // A different sheet without the old one having left the view?
    if (!_armed && sig != null && _lastCaptureSig != null) {
      if (signatureSimilarity(sig, _lastCaptureSig!) < _pageChanged) _armed = true;
    }
    final moved = _lastQuad == null ? 1.0 : _maxDelta(quad, _lastQuad!);
    _lastQuad = quad;
    if (moved > _maxMovement) {
      _stableSince = now;
    } else {
      _stableSince ??= now;
    }

    int? dupOf;
    if (_armed && sig != null) {
      for (var i = 0; i < _captures.length; i++) {
        final s = _captures[i].liveSig;
        if (s != null && signatureSimilarity(sig, s) >= _liveDuplicate) {
          dupOf = i;
          break;
        }
      }
    }
    final stableFor = now.difference(_stableSince!);
    final progress = (stableFor.inMilliseconds / _stableTime.inMilliseconds).clamp(0.0, 1.0);
    setState(() {
      _quad = quad;
      _liveDupOf = dupOf;
      _stableProgress = _armed && dupOf == null ? progress : 0;
    });
    if (_auto &&
        _armed &&
        dupOf == null &&
        !_capturing &&
        stableFor >= _stableTime &&
        _captures.length < widget.maxPages) {
      _capture(quad: quad, sig: sig, aspect: aspect);
    }
  }

  static double _maxDelta(List<double> a, List<double> b) {
    var m = 0.0;
    for (var i = 0; i < 8; i++) {
      m = math.max(m, (a[i] - b[i]).abs());
    }
    return m;
  }

  // --- Capture ----------------------------------------------------------------

  Future<void> _capture({List<double>? quad, Float32List? sig, double? aspect}) async {
    final c = _controller;
    if (c == null || _capturing) return;
    if (_captures.length >= widget.maxPages) {
      showSnack(context, context.l10n.maxPagesLimit(widget.maxPages));
      return;
    }
    _capturing = true;
    HapticFeedback.mediumImpact();
    setState(() => _flash = true);
    Future.delayed(const Duration(milliseconds: 120), () {
      if (mounted) setState(() => _flash = false);
    });
    try {
      XFile file;
      try {
        file = await c.takePicture();
      } on CameraException {
        // Some devices do not allow taking a photo while streaming.
        await c.stopImageStream();
        file = await c.takePicture();
        await c.startImageStream(_onFrame);
      }
      final cap = _Capture(file.path, quad, sig, aspect ?? 0);
      _armed = false;
      _lastCaptureSig = sig;
      _stableSince = null;
      setState(() {
        _captures.add(cap);
        _stableProgress = 0;
      });
      _pipeline = _pipeline.then((_) => _process(cap));
    } catch (e) {
      if (mounted) showSnack(context, context.l10n.captureFailed('$e'));
    } finally {
      _capturing = false;
    }
  }

  /// Processes a photo: crop, preview image, text and duplicate check.
  Future<void> _process(_Capture cap) async {
    try {
      final analysis = await _analyzeStillIsolate(cap.path, cap.liveQuad, cap.liveAspect);
      cap.crop = analysis.quad;
      final preview = p.join(_tmp!.path, 'live_${DateTime.now().microsecondsSinceEpoch}.jpg');
      await renderPageFile(
        src: cap.path,
        dst: preview,
        filter: PageFilter.enhanced,
        rotation: 0,
        crop: cap.crop,
        maxSide: 1600,
        quality: 85,
      );
      cap.preview = preview;
      var words = const <String>{};
      final r = _recognizer;
      if (r != null) {
        try {
          words = wordSet((await r.processImage(InputImage.fromFilePath(preview))).text);
        } catch (e) {
          debugPrint('Live OCR: $e');
        }
      }
      final sig = analysis.signature ?? cap.liveSig;
      if (sig != null) cap.fingerprint = PageFingerprint(sig, words);
    } catch (e) {
      debugPrint('Processing failed: $e');
    }
    if (!mounted) return;
    cap.processing = false;

    final fp = cap.fingerprint;
    var dupIndex = -1;
    if (fp != null) {
      for (var i = 0; i < _captures.length; i++) {
        final other = _captures[i];
        if (identical(other, cap) || other.processing || other.fingerprint == null) continue;
        if (isDuplicate(fp, other.fingerprint!)) {
          dupIndex = i;
          break;
        }
      }
    }
    if (dupIndex < 0) {
      setState(() {});
      return;
    }
    final index = _captures.indexOf(cap);
    setState(() => _captures.remove(cap));
    HapticFeedback.heavyImpact();
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    final result = await messenger
        .showSnackBar(
          SnackBar(
            content: Text(l10n.duplicateSkipped(dupIndex + 1)),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
            action: SnackBarAction(label: l10n.keep, onPressed: () {}),
          ),
        )
        .closed;
    if (!mounted) return;
    if (result == SnackBarClosedReason.action) {
      setState(() => _captures.insert(math.min(index, _captures.length), cap));
    } else {
      _deleteCaptureFiles(cap);
    }
  }

  void _deleteCaptureFiles(_Capture cap) {
    for (final f in [cap.path, cap.preview]) {
      if (f != null) File(f).delete().ignore();
    }
  }

  Future<void> _removeAt(int i) async {
    final ok = await confirm(
      context,
      title: context.l10n.removePageTitle(i + 1),
      message: context.l10n.captureDiscardedMessage,
      confirmLabel: context.l10n.remove,
    );
    if (!ok || !mounted) return;
    final cap = _captures[i];
    setState(() => _captures.removeAt(i));
    // The same page may be captured again afterwards.
    if (identical(cap.liveSig, _lastCaptureSig)) _armed = true;
    _deleteCaptureFiles(cap);
  }

  Future<void> _finish() async {
    if (_captures.isEmpty) {
      Navigator.pop(context);
      return;
    }
    await runBusy(context, context.l10n.evaluatingPages, () => _pipeline);
    if (!mounted) return;
    for (final c in _captures) {
      if (c.preview != null) File(c.preview!).delete().ignore();
    }
    Navigator.pop(context, [for (final c in _captures) LiveScanResult(c.path, c.crop)]);
  }

  Future<bool> _confirmDiscard() async {
    if (_captures.isEmpty) return true;
    final ok = await confirm(
      context,
      title: context.l10n.cancelScanTitle,
      message: context.l10n.capturedPagesDiscarded(_captures.length),
      confirmLabel: context.l10n.discard,
    );
    if (ok) {
      await _pipeline;
      _captures.forEach(_deleteCaptureFiles);
    }
    return ok;
  }

  Future<void> _toggleTorch() async {
    final c = _controller;
    if (c == null) return;
    try {
      await c.setFlashMode(_torch ? FlashMode.off : FlashMode.torch);
      setState(() => _torch = !_torch);
    } catch (e) {
      if (mounted) showSnack(context, context.l10n.torchUnavailable);
    }
  }

  // --- UI ---------------------------------------------------------------------

  String get _hint {
    final l10n = context.l10n;
    if (_captures.length >= widget.maxPages) return l10n.maxPagesReached;
    if (_quad == null) {
      return _captures.isEmpty ? l10n.holdPageInView : l10n.holdNextPageInView;
    }
    if (!_armed) return l10n.capturedNextPage;
    if (_liveDupOf != null) return l10n.pageAlreadyScanned(_liveDupOf! + 1);
    return _auto ? l10n.holdSteady : l10n.pressShutter;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              _topBar(),
              Expanded(child: _preview()),
              _bottomPanel(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    return Row(
      children: [
        IconButton(
          tooltip: context.l10n.cancel,
          color: Colors.white,
          icon: const Icon(Icons.close),
          onPressed: () async {
            if (await _confirmDiscard() && mounted) Navigator.pop(context);
          },
        ),
        Expanded(
          child: Text(
            _hint,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _liveDupOf != null && _armed ? Colors.amberAccent : Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        IconButton(
          tooltip: _torch ? context.l10n.torchOff : context.l10n.torchOn,
          color: Colors.white,
          icon: Icon(_torch ? Icons.flash_on : Icons.flash_off),
          onPressed: _controller == null ? null : _toggleTorch,
        ),
      ],
    );
  }

  Widget _preview() {
    final c = _controller;
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _error!,
            style: const TextStyle(color: Colors.white),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    if (c == null || !c.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    final scheme = Theme.of(context).colorScheme;
    final color = !_armed
        ? Colors.white54
        : _liveDupOf != null
        ? Colors.amberAccent
        : Color.lerp(Colors.white, scheme.primaryContainer, _stableProgress)!;
    return Center(
      child: AspectRatio(
        aspectRatio: 1 / c.value.aspectRatio,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CameraPreview(c),
            if (_quad != null) CustomPaint(painter: _QuadPainter(_quad!, color, _stableProgress)),
            IgnorePointer(
              child: AnimatedOpacity(
                opacity: _flash ? 0.7 : 0,
                duration: const Duration(milliseconds: 100),
                child: const ColoredBox(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottomPanel() {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: Colors.black,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 84,
            child: _captures.isEmpty
                ? Center(
                    child: Text(
                      context.l10n.liveScanHint,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  )
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    reverse: true,
                    itemCount: _captures.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, k) {
                      final i = _captures.length - 1 - k;
                      return _Thumb(
                        capture: _captures[i],
                        number: i + 1,
                        onTap: () => _removeAt(i),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FilterChip(
                    label: Text(context.l10n.autoCapture),
                    selected: _auto,
                    onSelected: (v) => setState(() => _auto = v),
                  ),
                ),
              ),
              GestureDetector(
                onTap: _controller == null
                    ? null
                    : () => _capture(quad: _quad, sig: _sig, aspect: _aspect),
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 4),
                  ),
                  padding: const EdgeInsets.all(4),
                  child: const DecoratedBox(
                    decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                  ),
                ),
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: scheme.primaryContainer,
                      foregroundColor: scheme.onPrimaryContainer,
                    ),
                    onPressed: _finish,
                    child: Text(
                      _captures.isEmpty
                          ? context.l10n.done
                          : context.l10n.doneWithCount(_captures.length),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.capture, required this.number, required this.onTap});

  final _Capture capture;
  final int number;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 62,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: capture.preview == null
                  ? const ColoredBox(color: Colors.white12)
                  : Image.file(File(capture.preview!), fit: BoxFit.cover, cacheWidth: 140),
            ),
            if (capture.processing)
              const Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                ),
              ),
            Positioned(
              right: 3,
              bottom: 3,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('$number', style: const TextStyle(color: Colors.white, fontSize: 11)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuadPainter extends CustomPainter {
  _QuadPainter(this.quad, this.color, this.progress);

  final List<double> quad;
  final Color color;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(quad[0] * size.width, quad[1] * size.height);
    for (var i = 1; i < 4; i++) {
      path.lineTo(quad[i * 2] * size.width, quad[i * 2 + 1] * size.height);
    }
    path.close();
    canvas
      ..drawPath(path, Paint()..color = color.withValues(alpha: 0.15 + 0.2 * progress))
      ..drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 + 2 * progress
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(_QuadPainter old) =>
      old.quad != quad || old.color != color || old.progress != progress;
}

// Isolate calls as top-level functions so that no state gets copied along.

Future<(List<double>?, Float32List?)> _analyzeLive(GrayImage white, GrayImage? luma) =>
    Isolate.run(() {
      final found = detectPageAny([() => white, if (luma != null) () => luma]);
      return (found?.quad, found == null ? null : pageSignature(found.gray, found.quad));
    });

Future<StillAnalysis> _analyzeStillIsolate(String path, List<double>? quad, double aspect) =>
    Isolate.run(() => analyzeStill(path, fallbackQuad: quad, fallbackAspect: aspect));
