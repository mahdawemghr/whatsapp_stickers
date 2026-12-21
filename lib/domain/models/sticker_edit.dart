import 'dart:typed_data';
import 'dart:ui';

/// Where the picture sits in the square sticker. [offset] is in fractions of
/// the sticker's side, so the same framing works at any size.
class Framing {
  const Framing({this.scale = 1, this.offset = Offset.zero});

  static const minScale = 0.4;
  static const maxScale = 5.0;

  final double scale;
  final Offset offset;

  /// The picture's rectangle in a square of [side], before any clipping. At
  /// scale 1 the whole picture fits, centred.
  Rect rectFor(Size picture, double side) {
    final fit =
        side /
        (picture.width > picture.height ? picture.width : picture.height) *
        scale;
    return Rect.fromCenter(
      center: Offset(side / 2 + offset.dx * side, side / 2 + offset.dy * side),
      width: picture.width * fit,
      height: picture.height * fit,
    );
  }
}

/// A caption the user can drag anywhere, turn and resize. [center] is in
/// fractions of the sticker's side; [angle] is in radians.
class Caption {
  const Caption({
    this.text = '',
    this.color = 0,
    this.center = const Offset(0.5, 0.82),
    this.angle = 0,
    this.scale = 1,
  });

  static const minScale = 0.4;
  static const maxScale = 3.0;

  final String text;

  /// Index into the caption colours.
  final int color;
  final Offset center;
  final double angle;
  final double scale;

  bool get isEmpty => text.trim().isEmpty;

  Caption copyWith({
    String? text,
    int? color,
    Offset? center,
    double? angle,
    double? scale,
  }) => Caption(
    text: text ?? this.text,
    color: color ?? this.color,
    center: center ?? this.center,
    angle: angle ?? this.angle,
    scale: scale ?? this.scale,
  );
}

/// Everything the encoder needs to turn part of a video into a sticker.
class ClipEdit {
  const ClipEdit({
    required this.path,
    required this.start,
    required this.length,
    required this.pictureSize,
    required this.framing,
    required this.thumbnailPng,
    this.overlayPng,
  });

  final String path;
  final Duration start;

  /// Of the source. Longer than the sticker limit means it plays faster.
  final Duration length;

  /// Only the aspect ratio matters.
  final Size pictureSize;
  final Framing framing;

  /// The caption as a transparent 512 square, drawn over every frame.
  final Uint8List? overlayPng;

  /// A 96 px still of the finished sticker, for lists and the tray icon.
  final Uint8List thumbnailPng;
}

/// What the editor hands back: a finished still, or a clip to encode.
sealed class EditedSticker {
  const EditedSticker({required this.emojis});

  /// 1 to 3 emoji WhatsApp uses to suggest the sticker.
  final List<String> emojis;
}

class EditedPhoto extends EditedSticker {
  const EditedPhoto(this.png, {required super.emojis});

  /// The finished 512 square.
  final Uint8List png;
}

class EditedClip extends EditedSticker {
  const EditedClip(this.clip, {required super.emojis});

  final ClipEdit clip;
}
