import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Result from a completed photo capture + processing pipeline.
class CapturedPhoto {
  const CapturedPhoto({
    required this.bytes,
    required this.filePath,
    required this.timestamp,
    this.latitude,
    this.longitude,
  });

  /// Final JPEG bytes (compressed, timestamped).
  final Uint8List bytes;

  /// Absolute path where the JPEG is persisted (in app documents dir).
  final String filePath;

  /// Human-readable timestamp string burned into the image.
  final String timestamp;

  final double? latitude;
  final double? longitude;
}

/// Photo capture pipeline implementing the D8 specification:
///   1. Camera-only (caller must supply [XFile] from [ImageSource.camera]).
///   2. EXIF orientation correction via [FlutterImageCompress].
///   3. Compression: max 1 200 px on longest side, 80 % JPEG quality.
///   4. Timestamp + GPS burn-in via [dart:ui] canvas overlay.
///   5. Persisted to `<documents>/checklist_photos/` for the sync queue.
class PhotoPipeline {
  PhotoPipeline._();

  static const int _maxDimension = 1200;
  static const int _jpegQuality = 80;

  /// Runs the full pipeline on [rawBytes] from the camera.
  /// Throws if compression or I/O fails; GPS errors are silently ignored.
  static Future<CapturedPhoto> process(Uint8List rawBytes) async {
    // ── 1. EXIF orientation fix + downscale ──────────────────────────────────
    // flutter_image_compress auto-rotates pixels per EXIF tag on both
    // Android and iOS, and scales the image to fit within the bounding box.
    final compressed = await FlutterImageCompress.compressWithList(
      rawBytes,
      minWidth: _maxDimension,
      minHeight: _maxDimension,
      quality: _jpegQuality,
      keepExif: false,
    );

    // ── 2. GPS (best-effort, 5 s timeout) ────────────────────────────────────
    double? lat, lng;
    try {
      final svc = await Geolocator.isLocationServiceEnabled();
      final perm = await Geolocator.checkPermission();
      if (svc &&
          (perm == LocationPermission.whileInUse ||
              perm == LocationPermission.always)) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 5),
          ),
        );
        lat = pos.latitude;
        lng = pos.longitude;
      }
    } catch (_) {}

    // ── 3. Timestamp burn-in ─────────────────────────────────────────────────
    final ts = DateFormat('yyyy-MM-dd  HH:mm').format(DateTime.now());
    final finalBytes = await _burnOverlay(compressed, ts, lat, lng);

    // ── 4. Persist ───────────────────────────────────────────────────────────
    final dir = await getApplicationDocumentsDirectory();
    final photosDir = Directory(p.join(dir.path, 'checklist_photos'));
    await photosDir.create(recursive: true);
    final fname = 'photo_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final file = File(p.join(photosDir.path, fname));
    await file.writeAsBytes(finalBytes);

    return CapturedPhoto(
      bytes: finalBytes,
      filePath: file.path,
      timestamp: ts,
      latitude: lat,
      longitude: lng,
    );
  }

  /// Decodes [jpegBytes], draws timestamp + GPS text in the bottom-right
  /// corner with a semi-transparent pill background, then re-encodes to JPEG.
  static Future<Uint8List> _burnOverlay(
    Uint8List jpegBytes,
    String timestamp,
    double? lat,
    double? lng,
  ) async {
    final codec = await ui.instantiateImageCodec(jpegBytes);
    final frame = await codec.getNextFrame();
    final img = frame.image;
    final w = img.width.toDouble();
    final h = img.height.toDouble();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, w, h));

    // Draw source image
    canvas.drawImage(img, Offset.zero, Paint());
    img.dispose();

    // Build lines to render
    final lines = [
      timestamp,
      if (lat != null && lng != null)
        '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
    ];

    const padding = 8.0;
    final fontSize = (h * 0.028).clamp(11.0, 26.0);
    final lineH = fontSize * 1.4;
    final blockH = lines.length * lineH + padding * 2;
    final bgPaint = Paint()..color = const Color(0xAA000000);

    // Paint rounded-rect background
    final bgRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, h - blockH, w, blockH),
      const Radius.circular(0),
    );
    canvas.drawRRect(bgRect, bgPaint);

    // Paint each text line
    double yPos = h - blockH + padding;
    for (final line in lines) {
      final tp = TextPainter(
        text: TextSpan(
          text: line,
          style: TextStyle(
            color: Colors.white,
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout(maxWidth: w - padding * 2);
      tp.paint(canvas, Offset(padding, yPos));
      yPos += lineH;
    }

    final picture = recorder.endRecording();
    final outputImg = await picture.toImage(w.round(), h.round());
    final pngData =
        await outputImg.toByteData(format: ui.ImageByteFormat.png);
    outputImg.dispose();

    // Re-encode PNG → JPEG to keep file size small
    final finalJpeg = await FlutterImageCompress.compressWithList(
      pngData!.buffer.asUint8List(),
      minWidth: w.round(),
      minHeight: h.round(),
      quality: _jpegQuality,
      format: CompressFormat.jpeg,
    );
    return finalJpeg;
  }

  /// Returns the display dimensions of a JPEG without full decode.
  static Future<Size> imageSizeOf(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final sz = Size(
      frame.image.width.toDouble(),
      frame.image.height.toDouble(),
    );
    frame.image.dispose();
    return sz;
  }
}
