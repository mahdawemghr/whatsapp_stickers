import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

final _identity = Float64List.fromList([
  1,
  0,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  0,
  1,
]);

/// One brush drag, in the photo's own pixels.
class BrushStroke {
  BrushStroke({required this.erase, required this.radius});

  final bool erase;
  final double radius;
  final points = <Offset>[];
}

/// The photo with its background removed, plus the user's touch-ups:
/// erasing takes more away, restoring paints the original photo back.
class Cutout {
  Cutout({required this.original, required this.base}) {
    _bake();
  }

  final ui.Image original;

  /// What ML Kit cut out.
  final ui.Image base;
  final _strokes = <BrushStroke>[];
  ui.Image? _image;

  /// The cut-out with every touch-up applied, at the photo's size.
  ui.Image get image => _image!;
  bool get canUndo => _strokes.isNotEmpty;

  void begin(BrushStroke stroke) => _strokes.add(stroke);

  void extend(Offset point) {
    if (_strokes.isEmpty) return;
    _strokes.last.points.add(point);
    _bake();
  }

  void undo() {
    if (_strokes.isEmpty) return;
    _strokes.removeLast();
    _bake();
  }

  void _bake() {
    final w = original.width, h = original.height;
    final bounds = Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, bounds)
      ..saveLayer(bounds, Paint())
      ..drawImageRect(
        base,
        Rect.fromLTWH(0, 0, base.width.toDouble(), base.height.toDouble()),
        bounds,
        Paint(),
      );
    final restore = ImageShader(
      original,
      TileMode.clamp,
      TileMode.clamp,
      _identity,
    );
    for (final stroke in _strokes) {
      if (stroke.points.isEmpty) continue;
      final paint = Paint()
        ..isAntiAlias = true
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = stroke.radius * 2
        ..blendMode = stroke.erase ? BlendMode.clear : BlendMode.srcOver;
      if (!stroke.erase) paint.shader = restore;
      if (stroke.points.length == 1) {
        canvas.drawCircle(
          stroke.points.first,
          stroke.radius,
          paint..style = PaintingStyle.fill,
        );
      } else {
        final path = Path()
          ..moveTo(stroke.points.first.dx, stroke.points.first.dy);
        for (final p in stroke.points.skip(1)) {
          path.lineTo(p.dx, p.dy);
        }
        canvas.drawPath(path, paint..style = PaintingStyle.stroke);
      }
    }
    canvas.restore();
    final next = recorder.endRecording().toImageSync(w, h);
    _image?.dispose();
    _image = next;
  }

  void dispose() {
    _image?.dispose();
    base.dispose();
  }
}
