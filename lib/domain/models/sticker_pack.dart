import 'package:flutter/foundation.dart';

/// WhatsApp's limits for third-party sticker packs.
abstract final class PackRules {
  static const minStickers = 3;
  static const maxStickers = 30;
  static const maxEmojis = 3;
  static const maxNameLength = 128;
  static const stickerSize = 512;
  static const trayIconSize = 96;
  static const maxStaticBytes = 100 * 1024;
  static const maxAnimatedBytes = 500 * 1024;
  static const maxTrayBytes = 50 * 1024;
  static const defaultEmoji = '😀';

  /// How many cover colours the app has. The UI owns the colours themselves.
  static const coverColors = 6;
}

enum StickerKind { still, animated }

@immutable
class Sticker {
  const Sticker({required this.id, required this.emojis, this.sound});

  final String id;

  /// The sound file WhatsApp plays when the sticker is tapped, in the pack
  /// folder; null for a silent sticker.
  final String? sound;

  /// 1–3 emojis. WhatsApp uses them to search stickers.
  final List<String> emojis;

  /// The WebP WhatsApp reads.
  String get fileName => '$id.webp';

  /// A 96 px PNG frame of this sticker. The pack's tray icon is a copy of the
  /// first sticker's thumbnail, because FFmpeg cannot read animated WebP back.
  String get thumbnailName => '${id}_thumb.png';

  Sticker copyWith({List<String>? emojis}) =>
      Sticker(id: id, emojis: emojis ?? this.emojis, sound: sound);

  bool get hasSound => sound != null;

  Map<String, Object> toJson() => {'id': id, 'emojis': emojis, 'sound': ?sound};

  factory Sticker.fromJson(Map<String, Object?> json) => Sticker(
    id: json['id']! as String,
    emojis: (json['emojis']! as List).cast<String>(),
    sound: json['sound'] as String?,
  );
}

@immutable
class StickerPack {
  const StickerPack({
    required this.id,
    required this.name,
    required this.stickers,
    this.kind,
    this.imageDataVersion = 1,
    this.cover,
  });

  /// Letters, digits, `_`, `-` and `.` only (WhatsApp's rule).
  final String id;
  final String name;
  final List<Sticker> stickers;

  /// Set by the first sticker. WhatsApp refuses packs that mix kinds.
  final StickerKind? kind;

  /// Bumped on every change so WhatsApp reloads the pack.
  final int imageDataVersion;

  /// Index of the pack's cover colour, picked once when the pack is made.
  /// Null for packs saved before covers existed.
  final int? cover;

  static const trayFileName = 'tray.png';

  bool get isFull => stickers.length >= PackRules.maxStickers;
  int get missingForWhatsApp =>
      (PackRules.minStickers - stickers.length).clamp(0, PackRules.minStickers);
  bool get canAddToWhatsApp => missingForWhatsApp == 0;

  bool accepts(StickerKind candidate) =>
      !isFull && (kind == null || kind == candidate);

  StickerPack copyWith({
    String? name,
    List<Sticker>? stickers,
    StickerKind? kind,
    bool clearKind = false,
    int? imageDataVersion,
  }) {
    return StickerPack(
      id: id,
      name: name ?? this.name,
      stickers: stickers ?? this.stickers,
      kind: clearKind ? null : (kind ?? this.kind),
      imageDataVersion: imageDataVersion ?? this.imageDataVersion,
      cover: cover,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'kind': kind?.name,
    'imageDataVersion': imageDataVersion,
    if (cover != null) 'cover': cover,
    'stickers': [for (final s in stickers) s.toJson()],
  };

  factory StickerPack.fromJson(Map<String, Object?> json) {
    final kindName = json['kind'] as String?;
    return StickerPack(
      id: json['id']! as String,
      name: json['name']! as String,
      kind: kindName == null ? null : StickerKind.values.byName(kindName),
      imageDataVersion: json['imageDataVersion']! as int,
      cover: json['cover'] as int?,
      stickers: [
        for (final s in json['stickers']! as List)
          Sticker.fromJson((s as Map).cast<String, Object?>()),
      ],
    );
  }
}
