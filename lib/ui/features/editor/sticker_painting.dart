import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../domain/models/sticker_edit.dart';
import '../../core/theme.dart';

const captionFills = [
  Color(0xFFFFFFFF),
  Color(0xFFFFD23F),
  Color(0xFFC9F25B),
  Color(0xFFFF5FA2),
  Color(0xFF7CE0C3),
  Color(0xFFB9A4FF),
];
const _captionInk = Color(0xFF14163A);

/// The caption laid out at its size for a sticker of [side]: heavy display
/// type with a thick ink outline. Dispose both painters after use.
(TextPainter stroke, TextPainter fill) _layoutCaption(
  Caption caption,
  double side,
) {
  final text = caption.text.trim();
  final arabic = hasArabic(text);
  final size = side * 0.13 * caption.scale;
  TextPainter painter(Paint paint) => TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: arabic ? Fonts.arabicDisplay : Fonts.display,
        fontFamilyFallback: [arabic ? Fonts.display : Fonts.arabicDisplay],
        fontSize: size,
        height: arabic ? 1.25 : 1.0,
        fontVariations: arabic ? null : weight(800),
        foreground: paint,
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
  )..layout(maxWidth: side * 0.92 * caption.scale);
  return (
    painter(
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size * 0.2
        ..strokeJoin = StrokeJoin.round
        ..color = _captionInk,
    ),
    painter(Paint()..color = captionFills[caption.color]),
  );
}

void paintCaption(Canvas canvas, double side, Caption caption) {
  if (caption.isEmpty) return;
  final (stroke, fill) = _layoutCaption(caption, side);
  final at = Offset(-fill.width / 2, -fill.height / 2);
  canvas
    ..save()
    ..translate(caption.center.dx * side, caption.center.dy * side)
    ..rotate(caption.angle);
  stroke.paint(canvas, at);
  fill.paint(canvas, at);
  canvas.restore();
  stroke.dispose();
  fill.dispose();
}

/// The caption's unturned size in a sticker of [side].
Size captionSize(Caption caption, double side) {
  if (caption.isEmpty) return Size.zero;
  final (stroke, fill) = _layoutCaption(caption, side);
  final size = Size(fill.width, fill.height);
  stroke.dispose();
  fill.dispose();
  return size;
}

/// Whether [point] (in a sticker of [side]) touches the caption, with some
/// slack so a small caption is still easy to grab.
bool captionHit(Caption caption, double side, Offset point) {
  if (caption.isEmpty) return false;
  final (stroke, fill) = _layoutCaption(caption, side);
  final half = Size(fill.width / 2 + 20, fill.height / 2 + 20);
  stroke.dispose();
  fill.dispose();
  // Turn the touch back into the caption's own unrotated frame.
  final d = point - caption.center * side;
  final c = math.cos(-caption.angle), s = math.sin(-caption.angle);
  final local = Offset(d.dx * c - d.dy * s, d.dx * s + d.dy * c);
  return local.dx.abs() <= half.width && local.dy.abs() <= half.height;
}

/// The whole sticker in a square of [side]: the picture where the user put
/// it, an optional white border, then the caption.
void paintSticker(
  Canvas canvas,
  double side, {
  ui.Image? picture,
  required Framing framing,
  required Caption caption,
  bool border = false,
  bool cutout = false,
}) {
  canvas.save();
  canvas.clipRect(Offset.zero & Size.square(side));
  if (picture != null) {
    final size = Size(picture.width.toDouble(), picture.height.toDouble());
    final rect = framing.rectFor(size, side);
    final rounded = RRect.fromRectAndRadius(
      rect,
      Radius.circular(math.min(rect.shortestSide, side) * 0.08),
    );
    final source = Offset.zero & size;
    final paint = Paint()..filterQuality = FilterQuality.high;
    // Draws the picture into [rect], mirrored and turned as framed.
    void draw(Paint paint) {
      final upright = framing.turns.isOdd
          ? Size(rect.height, rect.width)
          : rect.size;
      canvas
        ..save()
        ..translate(rect.center.dx, rect.center.dy)
        ..rotate(framing.turns * math.pi / 2)
        ..scale(framing.flip ? -1 : 1, 1);
      canvas.drawImageRect(
        picture,
        source,
        Rect.fromCenter(
          center: Offset.zero,
          width: upright.width,
          height: upright.height,
        ),
        paint,
      );
      canvas.restore();
    }

    if (cutout) {
      // A die-cut edge that follows the subject: the picture grown a little
      // and painted white, under the picture itself.
      if (border) {
        final edge = side * 0.025;
        draw(
          Paint()
            ..filterQuality = FilterQuality.medium
            ..imageFilter = ui.ImageFilter.dilate(radiusX: edge, radiusY: edge)
            ..colorFilter = const ColorFilter.mode(
              Colors.white,
              BlendMode.srcIn,
            ),
        );
      }
      draw(paint);
    } else {
      canvas.save();
      if (border) canvas.clipRRect(rounded);
      draw(paint);
      canvas.restore();
      if (border) {
        final width = side * 0.03;
        canvas.drawRRect(
          rounded.deflate(width / 2),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = width
            ..color = Colors.white,
        );
      }
    }
  }
  paintCaption(canvas, side, caption);
  canvas.restore();
}

Future<Uint8List> renderSticker({
  required int size,
  ui.Image? picture,
  required Framing framing,
  required Caption caption,
  bool border = false,
  bool cutout = false,
}) async {
  final recorder = ui.PictureRecorder();
  paintSticker(
    Canvas(recorder),
    size.toDouble(),
    picture: picture,
    framing: framing,
    caption: caption,
    border: border,
    cutout: cutout,
  );
  final image = await recorder.endRecording().toImage(size, size);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List();
}
