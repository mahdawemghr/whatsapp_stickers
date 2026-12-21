import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:whatsapp_stickers/domain/models/sticker_edit.dart';
import 'package:whatsapp_stickers/ui/features/editor/cutout.dart';
import 'package:whatsapp_stickers/ui/features/editor/sticker_painting.dart';

ui.Image solid(Color color, {int size = 20}) {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(
    Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
    Paint()..color = color,
  );
  return recorder.endRecording().toImageSync(size, size);
}

Future<int> alphaAt(ui.Image image, int x, int y) async {
  final data = await image.toByteData();
  return data!.getUint8((y * image.width + x) * 4 + 3);
}

void main() {
  testWidgets('a caption can be grabbed where it is, even when turned', (
    tester,
  ) async {
    const side = 400.0;
    const caption = Caption(
      text: 'Hello',
      center: Offset(0.3, 0.3),
      angle: math.pi / 2,
    );
    expect(captionHit(caption, side, const Offset(120, 120)), isTrue);
    // Turned a quarter, the caption is tall and thin: far to the side misses.
    expect(captionHit(caption, side, const Offset(120 + 150, 120)), isFalse);
    expect(captionHit(caption, side, const Offset(120, 120 + 60)), isTrue);
    expect(captionHit(const Caption(), side, const Offset(200, 328)), isFalse);
  });

  testWidgets('erase clears the cut-out and restore brings the photo back', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final original = solid(const Color(0xFFFF0000));
      final cutout = Cutout(original: original, base: solid(Colors.blue));
      expect(await alphaAt(cutout.image, 5, 5), 255);

      cutout
        ..begin(BrushStroke(erase: true, radius: 4))
        ..extend(const Offset(5, 5));
      expect(await alphaAt(cutout.image, 5, 5), 0);
      expect(await alphaAt(cutout.image, 18, 18), 255);

      cutout
        ..begin(BrushStroke(erase: false, radius: 4))
        ..extend(const Offset(5, 5));
      expect(await alphaAt(cutout.image, 5, 5), 255);

      cutout
        ..undo()
        ..undo();
      expect(cutout.canUndo, isFalse);
      expect(await alphaAt(cutout.image, 5, 5), 255);
      cutout.dispose();
      original.dispose();
    });
  });
}
