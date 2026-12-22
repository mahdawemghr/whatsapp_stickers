import 'dart:io';
import 'dart:typed_data';

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:whatsapp_stickers/data/services/sticker_encoder.dart';
import 'package:whatsapp_stickers/domain/models/sticker_edit.dart';
import 'package:whatsapp_stickers/domain/models/sticker_pack.dart';

/// Pretends to be FFmpeg: writes the output file with the next size in [sizes].
class FakeFfmpeg {
  FakeFfmpeg(this.sizes);

  final List<int> sizes;
  final calls = <List<String>>[];

  Future<bool> call(List<String> arguments) async {
    calls.add(arguments);
    final output = File(arguments.last);
    final isThumb = output.path.endsWith('_thumb.png');
    final size = isThumb
        ? 10
        : sizes[calls.where((c) => !c.last.endsWith('_thumb.png')).length - 1];
    if (size < 0) return false;
    await output.writeAsBytes(Uint8List(size));
    return true;
  }
}

void main() {
  late Directory work;

  setUp(() async => work = await Directory.systemTemp.createTemp('encode'));
  tearDown(() async => work.delete(recursive: true));

  const kb = 1024;

  test('animated: stops at the first attempt under 500 KB', () async {
    final ffmpeg = FakeFfmpeg([900 * kb, 600 * kb, 480 * kb, 100 * kb]);
    final encoder = StickerEncoder(workDir: work, run: ffmpeg.call);

    final result = await encoder.encodeAnimated('/in.mp4');

    expect(result.kind, StickerKind.animated);
    expect(await result.webp.length(), 480 * kb);
    expect(ffmpeg.calls.where((c) => c.last.endsWith('.webp')), hasLength(3));
  });

  test(
    'animated: explains when nothing fits and leaves no file behind',
    () async {
      final ffmpeg = FakeFfmpeg(
        List.filled(StickerEncoder.animatedAttempts.length, 700 * kb),
      );
      final encoder = StickerEncoder(workDir: work, run: ffmpeg.call);

      await expectLater(
        encoder.encodeAnimated('/in.mp4'),
        throwsA(
          isA<StickerEncodeException>().having(
            (e) => e.message,
            'message',
            contains('500 KB'),
          ),
        ),
      );
      expect(
        work.listSync().whereType<File>().where(
          (f) => f.path.endsWith('.webp'),
        ),
        isEmpty,
      );
    },
  );

  test('unreadable input says so instead of blaming the size', () async {
    final ffmpeg = FakeFfmpeg(
      List.filled(StickerEncoder.animatedAttempts.length, -1),
    );
    final encoder = StickerEncoder(workDir: work, run: ffmpeg.call);

    await expectLater(
      encoder.encodeAnimated('/broken.mp4'),
      throwsA(
        isA<StickerEncodeException>().having(
          (e) => e.message,
          'message',
          contains("couldn't be read"),
        ),
      ),
    );
  });

  test('still: fits under 100 KB and removes the temporary PNG', () async {
    final ffmpeg = FakeFfmpeg([150 * kb, 90 * kb]);
    final encoder = StickerEncoder(workDir: work, run: ffmpeg.call);

    final result = await encoder.encodeStill(Uint8List(4));

    expect(result.kind, StickerKind.still);
    expect(await result.webp.length(), 90 * kb);
    expect(await result.thumbnail.exists(), isTrue);
    expect(
      work.listSync().where(
        (f) => f.path.endsWith('.png') && !f.path.endsWith('_thumb.png'),
      ),
      isEmpty,
    );
  });

  test('clips longer than 6 s are cut to 6 s', () async {
    final ffmpeg = FakeFfmpeg([10 * kb]);
    final encoder = StickerEncoder(workDir: work, run: ffmpeg.call);

    await encoder.encodeAnimated(
      '/in.mp4',
      length: const Duration(seconds: 20),
    );

    final args = ffmpeg.calls.first;
    expect(args[args.indexOf('-t') + 1], '6.000');
  });

  test('every encode pads to a transparent 512 square', () {
    final args = StickerEncoder.stillArguments('in.png', 'out.webp', 80);
    final filter = args[args.indexOf('-vf') + 1];

    expect(
      filter,
      contains('scale=512:512:force_original_aspect_ratio=decrease'),
    );
    expect(filter, contains('color=black@0'));
  });

  group('edited clips', () {
    ClipEdit clip({
      Duration length = const Duration(seconds: 4),
      Framing framing = const Framing(),
      Uint8List? overlay,
    }) => ClipEdit(
      path: '/in.mp4',
      start: const Duration(seconds: 2),
      length: length,
      pictureSize: const Size(1080, 1920),
      framing: framing,
      overlayPng: overlay,
      thumbnailPng: Uint8List(4),
    );

    test('a pick longer than 6 seconds plays faster instead of being cut', () {
      final args = StickerEncoder.clipArguments(
        clip(length: const Duration(seconds: 12)),
        '/out.webp',
        StickerEncoder.animatedAttempts.first,
      );
      expect(args[args.indexOf('-t') + 1], '12.000');
      expect(args[args.lastIndexOf('-t') + 1], '6.000');
      expect(args[args.indexOf('-filter_complex') + 1], contains('/2.0000'));
      expect(args, contains('-an'));
    });

    test('framing places the video exactly as the preview showed', () {
      final args = StickerEncoder.clipArguments(
        clip(framing: const Framing(scale: 2, offset: Offset(0.1, 0))),
        '/out.webp',
        StickerEncoder.animatedAttempts.first,
      );
      final graph = args[args.indexOf('-filter_complex') + 1];
      // Tall video at 2x: 576 x 1024, centre moved right by 51 px.
      expect(graph, contains('scale=576:1024'));
      expect(graph, contains('overlay=19:-256'));
      expect(graph, isNot(contains('[1:v]')));
    });

    test('a turned and mirrored video is turned the same way, then fitted', () {
      final args = StickerEncoder.clipArguments(
        clip(framing: const Framing(turns: 1, flip: true)),
        '/out.webp',
        StickerEncoder.animatedAttempts.first,
      );
      final graph = args[args.indexOf('-filter_complex') + 1];
      // Mirror first, then a quarter turn clockwise, as the preview does.
      expect(graph, contains('hflip,transpose=1,scale='));
      // Tall 1080x1920 turned is wide: 512 x 288, centred.
      expect(graph, contains('scale=512:288'));
      expect(graph, contains('overlay=0:112'));
    });

    test('the sound keeps the sticker speed and meets WhatsApp\'s rules', () {
      final args = StickerEncoder.soundArguments(
        clip(length: const Duration(seconds: 12)),
        '/out.opus',
        opus: true,
      );
      final filters = args[args.indexOf('-af') + 1];
      // 12 s squeezed into 6 s: twice as fast, like the picture.
      expect(filters, startsWith('atempo=2.0000,loudnorm'));
      expect(filters, contains('aresample=48000:async=1:first_pts=0'));
      expect(args, containsAllInOrder(['-c:a', 'opus', '-strict', '-2']));
      expect(args[args.indexOf('-ac') + 1], '1');
      expect(args[args.lastIndexOf('-t') + 1], '6.000');
      expect(args, contains('-vn'));

      final m4a = StickerEncoder.soundArguments(
        clip(length: const Duration(seconds: 3)),
        '/out.m4a',
        opus: false,
      );
      expect(m4a, containsAllInOrder(['-c:a', 'aac']));
      expect(m4a, containsAllInOrder(['-use_editlist', '0']));
      expect(m4a[m4a.indexOf('-af') + 1], startsWith('loudnorm'));
    });

    test(
      'a clip with sound gets a sound file; a silent one does not',
      () async {
        final ffmpeg = FakeFfmpeg([300 * kb, 20 * kb]);
        final encoder = StickerEncoder(workDir: work, run: ffmpeg.call);
        final edit = ClipEdit(
          path: '/in.mp4',
          start: Duration.zero,
          length: const Duration(seconds: 3),
          pictureSize: const Size(1080, 1920),
          framing: const Framing(),
          thumbnailPng: Uint8List(4),
          keepSound: true,
        );

        final withSound = await encoder.encodeClip(edit);
        expect(withSound.sound, isNotNull);
        expect(withSound.sound!.path, endsWith('.opus'));

        // A video without sound: FFmpeg finds no audio and fails both tries.
        final silent = FakeFfmpeg([300 * kb, -1, -1]);
        final quiet = await StickerEncoder(
          workDir: work,
          run: silent.call,
        ).encodeClip(edit);
        expect(quiet.sound, isNull);
        expect(
          silent.calls.last.last,
          endsWith('.m4a'),
          reason: 'AAC fallback',
        );
      },
    );

    test('make smaller tries lower quality and fewer frames', () async {
      final ffmpeg = FakeFfmpeg([400 * kb]);
      final encoder = StickerEncoder(workDir: work, run: ffmpeg.call);
      await encoder.encodeClip(
        clip(length: const Duration(seconds: 3)),
        smaller: true,
      );
      final graph =
          ffmpeg.calls.first[ffmpeg.calls.first.indexOf('-filter_complex') + 1];
      expect(graph, contains('fps=8'));
      expect(ffmpeg.calls.first, containsAllInOrder(['-q:v', '12']));
    });

    test('a caption is drawn over every frame', () async {
      final ffmpeg = FakeFfmpeg([300 * kb]);
      final encoder = StickerEncoder(workDir: work, run: ffmpeg.call);

      final result = await encoder.encodeClip(clip(overlay: Uint8List(8)));

      final args = ffmpeg.calls.single;
      expect(args.where((a) => a == '-i'), hasLength(2));
      expect(
        args[args.indexOf('-filter_complex') + 1],
        contains('[1:v]overlay'),
      );
      expect(await result.thumbnail.length(), 4);
      // The caption file is only needed while encoding.
      expect(work.listSync().where((f) => f.path.contains('caption')), isEmpty);
    });
  });
}
