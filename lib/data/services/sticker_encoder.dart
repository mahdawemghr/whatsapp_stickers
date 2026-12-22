import 'dart:io';
import 'dart:ui' as ui;

import 'package:ffmpeg_kit_flutter_new_video/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_video/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new_video/return_code.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../domain/models/sticker_edit.dart';
import '../../domain/models/sticker_pack.dart';
import '../repositories/pack_repository.dart';

/// Runs one FFmpeg call; returns whether it succeeded.
typedef FfmpegRunner = Future<bool> Function(List<String> arguments);

Future<bool> runFfmpegKit(List<String> arguments) async {
  final session = await FFmpegKit.executeWithArguments(arguments);
  return ReturnCode.isSuccess(await session.getReturnCode());
}

/// Reads a video's length; null if it can't be read.
typedef DurationProbe = Future<Duration?> Function(String path);

Future<Duration?> probeWithFfprobe(String path) async {
  final session = await FFprobeKit.getMediaInformation(path);
  final seconds = double.tryParse(
    session.getMediaInformation()?.getDuration() ?? '',
  );
  return seconds == null
      ? null
      : Duration(milliseconds: (seconds * 1000).round());
}

/// Why a file couldn't become a sticker. The UI words it per language.
enum EncodeProblem { photoTooDetailed, clipTooBusy, unreadable }

class StickerEncodeException implements Exception {
  const StickerEncodeException(this.problem, this.message);

  final EncodeProblem problem;

  /// English, for logs and tests.
  final String message;

  @override
  String toString() => message;
}

@immutable
class AnimatedAttempt {
  const AnimatedAttempt(this.fps, this.quality);
  final int fps;
  final int quality;
}

/// Turns photos and videos into WhatsApp-ready WebP stickers that fit the
/// size limits, by re-encoding with lower quality until the file fits.
class StickerEncoder {
  StickerEncoder({
    required this.workDir,
    this.run = runFfmpegKit,
    this.probe = probeWithFfprobe,
  });

  final Directory workDir;
  final FfmpegRunner run;
  final DurationProbe probe;

  static const maxClip = Duration(seconds: 6);

  /// A longer pick plays faster to fit [maxClip]; past 4x it is a blur.
  static const maxSpeedUp = 4;
  static const maxPick = Duration(seconds: 6 * maxSpeedUp);
  static const stillQualities = [90, 80, 70, 60, 50, 40, 30];
  static const animatedAttempts = [
    AnimatedAttempt(15, 60),
    AnimatedAttempt(12, 50),
    AnimatedAttempt(12, 40),
    AnimatedAttempt(10, 35),
    AnimatedAttempt(8, 30),
    AnimatedAttempt(8, 20),
  ];

  /// Used only when the user agrees to a lower quality after a sticker
  /// didn't fit: fewer frames and stronger compression.
  static const smallerStillQualities = [25, 20, 15, 10, 5];
  static const smallerAnimatedAttempts = [
    AnimatedAttempt(8, 12),
    AnimatedAttempt(6, 10),
    AnimatedAttempt(6, 6),
    AnimatedAttempt(5, 3),
  ];

  /// WhatsApp's limits for a sticker's sound.
  static const maxSoundBytes = 256 * 1024;
  static const maxSound = Duration(seconds: 10);

  /// Fits [png] (any size, may have transparency) into a 512 square.
  /// [smaller] trades quality for size, for a photo that didn't fit.
  Future<EncodedSticker> encodeStill(
    Uint8List png, {
    bool smaller = false,
  }) async {
    final name = _stamp();
    final source = File('${workDir.path}/$name.png');
    await workDir.create(recursive: true);
    await source.writeAsBytes(png);
    try {
      final webp = File('${workDir.path}/$name.webp');
      final fitted = await _firstThatFits(
        output: webp,
        limit: PackRules.maxStaticBytes,
        attempts: [
          for (final q in smaller ? smallerStillQualities : stillQualities)
            stillArguments(source.path, webp.path, q),
        ],
      );
      if (!fitted) {
        throw const StickerEncodeException(
          EncodeProblem.photoTooDetailed,
          "This photo has too much detail to fit WhatsApp's 100 KB limit.",
        );
      }
      final thumb = await _thumbnailOrCleanUp(
        webp,
        source.path,
        name,
        from: Duration.zero,
      );
      return EncodedSticker(
        webp: webp,
        thumbnail: thumb,
        kind: StickerKind.still,
      );
    } finally {
      if (await source.exists()) await source.delete();
    }
  }

  /// Video or GIF -> looping animated sticker of at most [maxClip].
  Future<EncodedSticker> encodeAnimated(
    String inputPath, {
    Duration start = Duration.zero,
    Duration length = maxClip,
  }) async {
    final clip = length > maxClip ? maxClip : length;
    final name = _stamp();
    await workDir.create(recursive: true);
    final webp = File('${workDir.path}/$name.webp');
    final fitted = await _firstThatFits(
      output: webp,
      limit: PackRules.maxAnimatedBytes,
      attempts: [
        for (final a in animatedAttempts)
          animatedArguments(
            inputPath,
            webp.path,
            a,
            start: start,
            length: clip,
          ),
      ],
    );
    if (!fitted) {
      throw const StickerEncodeException(
        EncodeProblem.clipTooBusy,
        "This clip is too busy to fit WhatsApp's 500 KB limit. Try a shorter or calmer part.",
      );
    }
    final thumb = await _thumbnailOrCleanUp(webp, inputPath, name, from: start);
    return EncodedSticker(
      webp: webp,
      thumbnail: thumb,
      kind: StickerKind.animated,
    );
  }

  Future<Duration?> videoLength(String path) => probe(path);

  /// One still of [path] at [at], at most 512 px on its long side.
  Future<File?> frameAt(String path, Duration at) => _still(path, [
    '-ss',
    _seconds(at),
    '-i',
    path,
    '-frames:v',
    '1',
    '-vf',
    'scale=512:512:force_original_aspect_ratio=decrease',
  ]);

  /// Eight small frames side by side, for the trim strip.
  Future<File?> filmstrip(String path, Duration length) {
    final perSecond = 8 / (length.inMilliseconds / 1000).clamp(0.5, 3600);
    return _still(path, [
      '-i',
      path,
      '-vf',
      'fps=${perSecond.toStringAsFixed(4)},scale=96:-2,tile=8x1',
      '-frames:v',
      '1',
    ]);
  }

  Future<File?> _still(String path, List<String> arguments) async {
    await workDir.create(recursive: true);
    final out = File('${workDir.path}/${_stamp()}_frame.png');
    final ok = await run(['-y', ...arguments, out.path]);
    return ok && await out.exists() ? out : null;
  }

  /// Part of a video, framed and captioned by the user, as a looping sticker.
  /// Picks longer than [maxClip] are sped up rather than cut. With
  /// [ClipEdit.keepSound] it also gets the clip's sound, when there is one.
  /// [smaller] trades quality for size, for a clip that didn't fit.
  Future<EncodedSticker> encodeClip(
    ClipEdit edit, {
    bool smaller = false,
  }) async {
    final name = _stamp();
    await workDir.create(recursive: true);
    File? overlay;
    if (edit.overlayPng != null) {
      overlay = File('${workDir.path}/${name}_caption.png');
      await overlay.writeAsBytes(edit.overlayPng!);
    }
    final webp = File('${workDir.path}/$name.webp');
    final thumb = File('${workDir.path}/${name}_thumb.png');
    try {
      final fitted = await _firstThatFits(
        output: webp,
        limit: PackRules.maxAnimatedBytes,
        attempts: [
          for (final a in smaller ? smallerAnimatedAttempts : animatedAttempts)
            clipArguments(edit, webp.path, a, overlay: overlay?.path),
        ],
      );
      if (!fitted) {
        throw const StickerEncodeException(
          EncodeProblem.clipTooBusy,
          "This clip is too busy to fit WhatsApp's 500 KB limit. Try a shorter or calmer part.",
        );
      }
      await thumb.writeAsBytes(edit.thumbnailPng);
    } finally {
      if (overlay != null && await overlay.exists()) await overlay.delete();
    }
    return EncodedSticker(
      webp: webp,
      thumbnail: thumb,
      kind: StickerKind.animated,
      sound: edit.keepSound ? await encodeSound(edit, name) : null,
    );
  }

  /// The clip's sound as WhatsApp wants it: mono Opus (or AAC in M4A if Opus
  /// fails), at the sticker's speed, no longer than the sticker.
  /// Null when the video has no sound or it can't be made to fit.
  Future<File?> encodeSound(ClipEdit edit, String name) async {
    for (final opus in [true, false]) {
      final out = File(
        '${workDir.path}/${name}_sound.${opus ? 'opus' : 'm4a'}',
      );
      final ok = await run(soundArguments(edit, out.path, opus: opus));
      if (!ok || !await out.exists()) continue;
      final size = await out.length();
      if (size > 0 && size <= maxSoundBytes) return out;
      await out.delete();
    }
    return null;
  }

  static List<String> soundArguments(
    ClipEdit edit,
    String output, {
    required bool opus,
  }) {
    final speed = speedFor(edit.length);
    final played = Duration(
      milliseconds: (edit.length.inMilliseconds / speed).round(),
    );
    final length = played > maxSound ? maxSound : played;
    return [
      '-y',
      '-ss',
      _seconds(edit.start),
      '-t',
      _seconds(edit.length),
      '-i',
      edit.path,
      '-vn',
      '-af',
      [
        ..._tempo(speed),
        // Even loudness, then no timestamp gaps (WhatsApp checks for both).
        'loudnorm',
        'aresample=48000:async=1:first_pts=0',
      ].join(','),
      '-ac',
      '1',
      '-t',
      _seconds(length),
      // This FFmpeg build has its own Opus encoder rather than libopus; it is
      // marked experimental, hence -strict -2.
      if (opus) ...[
        '-c:a',
        'opus',
        '-strict',
        '-2',
        '-b:a',
        '32k',
      ] else ...[
        '-c:a',
        'aac',
        '-b:a',
        '64k',
        '-use_editlist',
        '0',
      ],
      output,
    ];
  }

  /// atempo only goes up to 2x, so faster speeds are chained.
  static List<String> _tempo(double speed) {
    final steps = <String>[];
    var left = speed;
    while (left > 2.0001) {
      steps.add('atempo=2.0');
      left /= 2;
    }
    if (left > 1.0001) steps.add('atempo=${left.toStringAsFixed(4)}');
    return steps;
  }

  /// How much faster a pick of [length] has to play to fit [maxClip].
  static double speedFor(Duration length) =>
      length > maxClip ? length.inMilliseconds / maxClip.inMilliseconds : 1;

  /// Keeps the picked part of a video (plus a little either side) as a small
  /// file, so the sticker can be edited later without the original. Returns
  /// where the pick starts inside the kept file, or null if it failed.
  Future<Duration?> keepSource(
    String path,
    Duration start,
    Duration length,
    File output,
  ) async {
    const margin = Duration(seconds: 2);
    final from = start > margin ? start - margin : Duration.zero;
    final ok = await run(
      keepArguments(path, from, start - from + length + margin, output.path),
    );
    if (!ok || !await output.exists() || await output.length() == 0) {
      if (await output.exists()) await output.delete();
      return null;
    }
    return start - from;
  }

  /// A 720p MPEG-4 copy with its sound, which every phone can play back.
  static List<String> keepArguments(
    String path,
    Duration from,
    Duration length,
    String output,
  ) => [
    '-y',
    '-ss',
    _seconds(from),
    '-t',
    _seconds(length),
    '-i',
    path,
    '-vf',
    "scale='if(gt(iw,ih),min(720,iw),-2)':'if(gt(iw,ih),-2,min(720,ih))'",
    '-c:v',
    'mpeg4',
    '-q:v',
    '4',
    '-c:a',
    'aac',
    '-b:a',
    '96k',
    output,
  ];

  /// Mirror first, then turn clockwise, as the editor shows it. Each filter
  /// ends with a comma so it can sit in front of the next one.
  static String orientFilters(Framing framing) => [
    if (framing.flip) 'hflip,',
    switch (framing.turns) {
      1 => 'transpose=1,',
      2 => 'hflip,vflip,',
      3 => 'transpose=2,',
      _ => '',
    },
  ].join();

  static List<String> clipArguments(
    ClipEdit edit,
    String output,
    AnimatedAttempt attempt, {
    String? overlay,
  }) {
    const side = PackRules.stickerSize;
    final rect = edit.framing.rectFor(edit.pictureSize, side.toDouble());
    int even(double v) => (v / 2).round() * 2;
    final speed = speedFor(edit.length);
    // The picture is scaled and placed on a clear square, so zooming out
    // leaves transparent space and zooming in crops, exactly as previewed.
    final graph = [
      'color=c=black@0.0:s=${side}x$side:r=${attempt.fps},format=rgba[bg]',
      '[0:v]setpts=(PTS-STARTPTS)/${speed.toStringAsFixed(4)},'
          'fps=${attempt.fps},'
          '${orientFilters(edit.framing)}'
          'scale=${even(rect.width).clamp(2, 8192)}:${even(rect.height).clamp(2, 8192)},'
          'format=rgba[fg]',
      '[bg][fg]overlay=${rect.left.round()}:${rect.top.round()}:shortest=1'
          '${overlay == null ? '[v]' : '[base];[base][1:v]overlay=0:0[v]'}',
    ].join(';');
    return [
      '-y',
      '-ss',
      _seconds(edit.start),
      '-t',
      _seconds(edit.length),
      '-i',
      edit.path,
      if (overlay != null) ...['-i', overlay],
      '-filter_complex',
      graph,
      '-map',
      '[v]',
      '-t',
      _seconds(maxClip),
      '-c:v',
      'libwebp',
      '-lossless',
      '0',
      '-q:v',
      '${attempt.quality}',
      '-loop',
      '0',
      '-an',
      output,
    ];
  }

  Future<bool> _firstThatFits({
    required File output,
    required int limit,
    required List<List<String>> attempts,
  }) async {
    var producedAny = false;
    for (final arguments in attempts) {
      if (!await run(arguments) || !await output.exists()) continue;
      producedAny = true;
      if (await output.length() <= limit) return true;
    }
    if (await output.exists()) await output.delete();
    if (!producedAny) {
      throw const StickerEncodeException(
        EncodeProblem.unreadable,
        "This file couldn't be read. Try another one.",
      );
    }
    return false;
  }

  Future<File> _thumbnailOrCleanUp(
    File webp,
    String input,
    String name, {
    required Duration from,
  }) async {
    final thumb = File('${workDir.path}/${name}_thumb.png');
    final ok = await run(thumbnailArguments(input, thumb.path, from: from));
    if (!ok || !await thumb.exists()) {
      if (await webp.exists()) await webp.delete();
      throw const StickerEncodeException(
        EncodeProblem.unreadable,
        "This file couldn't be read. Try another one.",
      );
    }
    return thumb;
  }

  String _stamp() => DateTime.now().microsecondsSinceEpoch.toString();

  static String squareFilter(int size) =>
      'scale=$size:$size:force_original_aspect_ratio=decrease,'
      'format=rgba,'
      'pad=$size:$size:(ow-iw)/2:(oh-ih)/2:color=black@0';

  static List<String> stillArguments(
    String input,
    String output,
    int quality,
  ) => [
    '-y',
    '-i',
    input,
    '-frames:v',
    '1',
    '-vf',
    squareFilter(PackRules.stickerSize),
    '-c:v',
    'libwebp',
    '-q:v',
    '$quality',
    output,
  ];

  static List<String> animatedArguments(
    String input,
    String output,
    AnimatedAttempt attempt, {
    required Duration start,
    required Duration length,
  }) => [
    '-y',
    '-ss',
    _seconds(start),
    '-t',
    _seconds(length),
    '-i',
    input,
    '-vf',
    'fps=${attempt.fps},${squareFilter(PackRules.stickerSize)}',
    '-c:v',
    'libwebp',
    '-lossless',
    '0',
    '-q:v',
    '${attempt.quality}',
    '-loop',
    '0',
    '-an',
    output,
  ];

  static List<String> thumbnailArguments(
    String input,
    String output, {
    required Duration from,
  }) => [
    '-y',
    '-ss',
    _seconds(from),
    '-i',
    input,
    '-frames:v',
    '1',
    '-vf',
    squareFilter(PackRules.trayIconSize),
    output,
  ];

  static String _seconds(Duration d) =>
      (d.inMilliseconds / 1000).toStringAsFixed(3);
}

/// Decodes a photo (honouring its EXIF rotation, which FFmpeg ignores) and
/// returns PNG bytes no larger than the sticker size.
Future<Uint8List> normalizePhoto(String path) async {
  final buffer = await ui.ImmutableBuffer.fromFilePath(path);
  final codec = await PaintingBinding.instance.instantiateImageCodecWithSize(
    buffer,
    getTargetSize: (w, h) {
      final scale = PackRules.stickerSize / (w > h ? w : h);
      return scale >= 1
          ? ui.TargetImageSize(width: w, height: h)
          : ui.TargetImageSize(
              width: (w * scale).round(),
              height: (h * scale).round(),
            );
    },
  );
  final frame = await codec.getNextFrame();
  final bytes = await frame.image.toByteData(format: ui.ImageByteFormat.png);
  frame.image.dispose();
  codec.dispose();
  if (bytes == null) {
    throw const StickerEncodeException(
      EncodeProblem.unreadable,
      "This photo couldn't be read. Try another one.",
    );
  }
  return bytes.buffer.asUint8List();
}
