import 'dart:typed_data';
import 'dart:ui';

/// Where the picture sits in the square sticker. [offset] is in fractions of
/// the sticker's side, so the same framing works at any size. The picture is
/// mirrored first (when [flip]), then turned clockwise by [turns] quarters.
class Framing {
  const Framing({
    this.scale = 1,
    this.offset = Offset.zero,
    this.turns = 0,
    this.flip = false,
  });

  static const minScale = 0.4;
  static const maxScale = 5.0;

  final double scale;
  final Offset offset;

  /// Quarter turns clockwise, 0 to 3.
  final int turns;
  final bool flip;

  /// The picture's size once turned.
  Size oriented(Size picture) =>
      turns.isOdd ? Size(picture.height, picture.width) : picture;

  /// The turned picture's rectangle in a square of [side], before any
  /// clipping. At scale 1 the whole picture fits, centred.
  Rect rectFor(Size picture, double side) {
    final shown = oriented(picture);
    final fit =
        side /
        (shown.width > shown.height ? shown.width : shown.height) *
        scale;
    return Rect.fromCenter(
      center: Offset(side / 2 + offset.dx * side, side / 2 + offset.dy * side),
      width: shown.width * fit,
      height: shown.height * fit,
    );
  }

  /// The scale at which the picture covers the whole square.
  double fillScale(Size picture) {
    final shown = oriented(picture);
    final long = shown.width > shown.height ? shown.width : shown.height;
    final short = shown.width > shown.height ? shown.height : shown.width;
    return long / short;
  }

  Framing copyWith({double? scale, Offset? offset, int? turns, bool? flip}) =>
      Framing(
        scale: scale ?? this.scale,
        offset: offset ?? this.offset,
        turns: turns ?? this.turns,
        flip: flip ?? this.flip,
      );

  Map<String, Object> toJson() => {
    'scale': scale,
    'dx': offset.dx,
    'dy': offset.dy,
    'turns': turns,
    'flip': flip,
  };

  factory Framing.fromJson(Map<String, Object?> json) => Framing(
    scale: (json['scale'] as num?)?.toDouble() ?? 1,
    offset: Offset(
      (json['dx'] as num?)?.toDouble() ?? 0,
      (json['dy'] as num?)?.toDouble() ?? 0,
    ),
    turns: (json['turns'] as int? ?? 0) % 4,
    flip: json['flip'] as bool? ?? false,
  );

  @override
  bool operator ==(Object other) =>
      other is Framing &&
      other.scale == scale &&
      other.offset == offset &&
      other.turns == turns &&
      other.flip == flip;

  @override
  int get hashCode => Object.hash(scale, offset, turns, flip);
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

  Map<String, Object> toJson() => {
    'text': text,
    'color': color,
    'x': center.dx,
    'y': center.dy,
    'angle': angle,
    'scale': scale,
  };

  factory Caption.fromJson(Map<String, Object?> json) => Caption(
    text: json['text'] as String? ?? '',
    color: json['color'] as int? ?? 0,
    center: Offset(
      (json['x'] as num?)?.toDouble() ?? 0.5,
      (json['y'] as num?)?.toDouble() ?? 0.82,
    ),
    angle: (json['angle'] as num?)?.toDouble() ?? 0,
    scale: (json['scale'] as num?)?.toDouble() ?? 1,
  );

  @override
  bool operator ==(Object other) =>
      other is Caption &&
      other.text == text &&
      other.color == color &&
      other.center == center &&
      other.angle == angle &&
      other.scale == scale;

  @override
  int get hashCode => Object.hash(text, color, center, angle, scale);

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
    this.keepSound = false,
  });

  final String path;

  /// Give the sticker the clip's sound (WhatsApp plays it on tap).
  final bool keepSound;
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
  const EditedSticker({required this.emojis, this.recipe});

  /// 1 to 3 emoji WhatsApp uses to suggest the sticker.
  final List<String> emojis;

  /// How to open the sticker in the editor again, settings and all.
  final StickerRecipe? recipe;
}

class EditedPhoto extends EditedSticker {
  const EditedPhoto(this.png, {required super.emojis, super.recipe});

  /// The finished 512 square.
  final Uint8List png;
}

class EditedClip extends EditedSticker {
  const EditedClip(this.clip, {required super.emojis, super.recipe});

  final ClipEdit clip;
}

/// Everything needed to reopen a sticker in the editor: the source it was made
/// from and the settings. [source] (and [cutout]) are files the recipe owns.
class StickerRecipe {
  const StickerRecipe({
    required this.video,
    required this.source,
    required this.framing,
    required this.caption,
    this.start = Duration.zero,
    this.length = Duration.zero,
    this.border = true,
    this.cutout,
    this.sound = true,
  });

  final bool video;

  /// Videos: keep the clip's sound in the sticker.
  final bool sound;
  final String source;
  final Framing framing;
  final Caption caption;

  /// Videos: the picked part of [source].
  final Duration start;
  final Duration length;

  /// Photos: the white edge, and the cut-out (with touch-ups) when the
  /// background was removed.
  final bool border;
  final String? cutout;

  StickerRecipe withFiles({required String source, String? cutout}) =>
      StickerRecipe(
        video: video,
        source: source,
        framing: framing,
        caption: caption,
        start: start,
        length: length,
        border: border,
        cutout: cutout,
        sound: sound,
      );

  /// File paths are stored by name only; [dir] is where they live.
  Map<String, Object?> toJson() => {
    'video': video,
    'source': source.split('/').last,
    'framing': framing.toJson(),
    'caption': caption.toJson(),
    'startMs': start.inMilliseconds,
    'lengthMs': length.inMilliseconds,
    'border': border,
    'sound': sound,
    if (cutout != null) 'cutout': cutout!.split('/').last,
  };

  factory StickerRecipe.fromJson(Map<String, Object?> json, String dir) =>
      StickerRecipe(
        video: json['video'] as bool? ?? false,
        source: '$dir/${json['source']}',
        framing: Framing.fromJson(
          (json['framing'] as Map? ?? const {}).cast<String, Object?>(),
        ),
        caption: Caption.fromJson(
          (json['caption'] as Map? ?? const {}).cast<String, Object?>(),
        ),
        start: Duration(milliseconds: json['startMs'] as int? ?? 0),
        length: Duration(milliseconds: json['lengthMs'] as int? ?? 0),
        border: json['border'] as bool? ?? true,
        cutout: json['cutout'] == null ? null : '$dir/${json['cutout']}',
        sound: json['sound'] as bool? ?? true,
      );
}
