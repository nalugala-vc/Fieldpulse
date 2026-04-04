import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Result returned on successful confirmation.
typedef SignatureResult = ({Uint8List bytes, String filePath});

/// Full-screen landscape modal for handwritten signature capture.
///
/// Implements D9:
///   • Forced landscape via [SystemChrome.setPreferredOrientations].
///   • Smooth strokes with Catmull-Rom → cubic Bézier conversion.
///   • Clear + Confirm buttons.
///   • PNG export at min 800 × 400 px, saved to `<documents>/checklist_signatures/`.
class SignatureCaptureModal extends StatefulWidget {
  const SignatureCaptureModal({super.key});

  /// Push the modal as a full-screen route; returns [SignatureResult] or `null`.
  static Future<SignatureResult?> show(BuildContext context) =>
      Navigator.of(context).push<SignatureResult>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => const SignatureCaptureModal(),
        ),
      );

  @override
  State<SignatureCaptureModal> createState() => _SignatureCaptureModalState();
}

class _SignatureCaptureModalState extends State<SignatureCaptureModal> {
  final List<List<Offset>> _strokes = [];
  List<Offset> _current = [];
  bool _exporting = false;
  Size _canvasSize = Size.zero;

  static const double _minExportW = 800;
  static const double _minExportH = 400;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    super.dispose();
  }

  // ── Drawing helpers ────────────────────────────────────────────────────────

  bool get _isEmpty => _strokes.isEmpty && _current.isEmpty;

  void _clear() => setState(() {
        _strokes.clear();
        _current = [];
      });

  /// Converts a list of sampled gesture points into a smooth path using
  /// Catmull-Rom → cubic Bézier conversion for 60 fps rendering.
  Path _buildPath(List<Offset> pts) {
    if (pts.isEmpty) return Path();
    if (pts.length == 1) {
      return Path()
        ..addOval(Rect.fromCircle(center: pts[0], radius: 1.5));
    }
    if (pts.length == 2) {
      return Path()
        ..moveTo(pts[0].dx, pts[0].dy)
        ..lineTo(pts[1].dx, pts[1].dy);
    }

    // Phantom points at start and end so first/last segments are smooth.
    final extended = [pts[0], ...pts, pts.last];
    final path = Path()..moveTo(pts[0].dx, pts[0].dy);

    for (int i = 1; i < extended.length - 2; i++) {
      final p0 = extended[i - 1];
      final p1 = extended[i];
      final p2 = extended[i + 1];
      final p3 = extended[i + 2];

      // Catmull-Rom control points → cubic Bézier (α = 0.5 chord-length)
      final cp1 = Offset(
        p1.dx + (p2.dx - p0.dx) / 6,
        p1.dy + (p2.dy - p0.dy) / 6,
      );
      final cp2 = Offset(
        p2.dx - (p3.dx - p1.dx) / 6,
        p2.dy - (p3.dy - p1.dy) / 6,
      );
      path.cubicTo(cp1.dx, cp1.dy, cp2.dx, cp2.dy, p2.dx, p2.dy);
    }
    return path;
  }

  // ── Export & save ──────────────────────────────────────────────────────────

  Future<void> _confirm() async {
    if (_isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please draw your signature first.')),
      );
      return;
    }
    setState(() => _exporting = true);
    try {
      final cw = _canvasSize.width;
      final ch = _canvasSize.height;
      final exportW = max(cw, _minExportW);
      final exportH = max(ch, _minExportH);

      // Scale strokes uniformly so they fill the (potentially larger) canvas.
      final scale = min(exportW / max(cw, 1), exportH / max(ch, 1));

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(
        recorder,
        Rect.fromLTWH(0, 0, exportW, exportH),
      );

      // White background
      canvas.drawRect(
        Rect.fromLTWH(0, 0, exportW, exportH),
        Paint()..color = Colors.white,
      );

      final ink = Paint()
        ..color = Colors.black87
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true;

      canvas.save();
      canvas.scale(scale, scale);
      for (final stroke in [..._strokes, if (_current.isNotEmpty) _current]) {
        if (stroke.isNotEmpty) canvas.drawPath(_buildPath(stroke), ink);
      }
      canvas.restore();

      final picture = recorder.endRecording();
      final img =
          await picture.toImage(exportW.round(), exportH.round());
      final byteData =
          await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      final pngBytes = byteData!.buffer.asUint8List();

      // Persist
      final dir = await getApplicationDocumentsDirectory();
      final sigDir =
          Directory(p.join(dir.path, 'checklist_signatures'));
      await sigDir.create(recursive: true);
      final fname = 'sig_${DateTime.now().millisecondsSinceEpoch}.png';
      final file = File(p.join(sigDir.path, fname));
      await file.writeAsBytes(pngBytes);

      if (!mounted) return;
      Navigator.of(context)
          .pop<SignatureResult>((bytes: pngBytes, filePath: file.path));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            _Header(
              exporting: _exporting,
              onClear: _clear,
              onConfirm: _confirm,
              onCancel: () => Navigator.of(context).pop(),
            ),
            Expanded(child: _buildCanvas()),
          ],
        ),
      ),
    );
  }

  Widget _buildCanvas() {
    return LayoutBuilder(builder: (context, constraints) {
      _canvasSize = Size(constraints.maxWidth, constraints.maxHeight);

      return Stack(
        children: [
          // Parchment background + horizontal guide line
          CustomPaint(
            painter: _BackgroundPainter(),
            size: _canvasSize,
          ),
          // Gesture + ink
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: (d) =>
                setState(() => _current = [d.localPosition]),
            onPanUpdate: (d) =>
                setState(() => _current.add(d.localPosition)),
            onPanEnd: (_) => setState(() {
              if (_current.isNotEmpty) {
                _strokes.add(List.of(_current));
                _current = [];
              }
            }),
            child: CustomPaint(
              painter: _InkPainter(
                strokes: _strokes,
                current: _current,
                buildPath: _buildPath,
              ),
              child: SizedBox.expand(),
            ),
          ),
          // "Sign here" placeholder
          if (_isEmpty)
            IgnorePointer(
              child: Center(
                child: Text(
                  'Sign here',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 24,
                    color: Colors.grey.shade300,
                    fontWeight: FontWeight.w300,
                    letterSpacing: 3,
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }
}

// ── Sub-widgets ──────────────────────────────────────────────────────────────

class _Header extends StatelessWidget {
  const _Header({
    required this.exporting,
    required this.onClear,
    required this.onConfirm,
    required this.onCancel,
  });

  final bool exporting;
  final VoidCallback onClear;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Cancel',
            onPressed: exporting ? null : onCancel,
          ),
          Expanded(
            child: Text(
              'Draw your signature',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: exporting ? null : onClear,
            child: Text(
              'Clear',
              style: GoogleFonts.plusJakartaSans(color: AppPallete.greyColor),
            ),
          ),
          const SizedBox(width: 4),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppPallete.cypress,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20),
            ),
            onPressed: exporting ? null : onConfirm,
            child: exporting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : Text(
                    'Confirm',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }
}

class _BackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFF8F8F5),
    );
    final linePaint = Paint()
      ..color = Colors.grey.shade300
      ..strokeWidth = 1;
    final y = size.height * 0.68;
    canvas.drawLine(Offset(32, y), Offset(size.width - 32, y), linePaint);
  }

  @override
  bool shouldRepaint(_BackgroundPainter _) => false;
}

class _InkPainter extends CustomPainter {
  const _InkPainter({
    required this.strokes,
    required this.current,
    required this.buildPath,
  });

  final List<List<Offset>> strokes;
  final List<Offset> current;
  final Path Function(List<Offset>) buildPath;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black87
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;

    for (final stroke in strokes) {
      if (stroke.isNotEmpty) canvas.drawPath(buildPath(stroke), paint);
    }
    if (current.isNotEmpty) canvas.drawPath(buildPath(current), paint);
  }

  @override
  bool shouldRepaint(_InkPainter old) =>
      old.strokes != strokes || old.current != current;
}
