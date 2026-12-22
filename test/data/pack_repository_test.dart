import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:whatsapp_stickers/data/repositories/pack_repository.dart';
import 'package:whatsapp_stickers/domain/models/sticker_edit.dart';
import 'package:whatsapp_stickers/domain/models/sticker_pack.dart';

void main() {
  late Directory root;
  late Directory scratch;
  late PackRepository repo;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('packs');
    scratch = await Directory.systemTemp.createTemp('encoded');
    repo = PackRepository(root);
  });

  tearDown(() async {
    await root.delete(recursive: true);
    await scratch.delete(recursive: true);
  });

  var counter = 0;
  Future<EncodedSticker> encoded(
    StickerKind kind, {
    String thumb = 'thumb',
  }) async {
    counter++;
    final webp = File('${scratch.path}/$counter.webp')
      ..writeAsStringSync('webp');
    final png = File('${scratch.path}/$counter.png')..writeAsStringSync(thumb);
    return EncodedSticker(webp: webp, thumbnail: png, kind: kind);
  }

  test('creates a pack and reloads it from disk', () async {
    final pack = await repo.createPack('  Cats  ');

    final reloaded = PackRepository(root);
    await reloaded.load();

    expect(reloaded.packs.value.single.name, 'Cats');
    expect(reloaded.packs.value.single.id, pack.id);
    expect(RegExp(r'^[a-z0-9]+$').hasMatch(pack.id), isTrue);
  });

  test('new packs take the next cover colour and keep it', () async {
    final a = await repo.createPack('A');
    final b = await repo.createPack('B');
    final c = await repo.createPack('C');
    expect([a.cover, b.cover, c.cover], [0, 1, 2]);

    final reloaded = PackRepository(root);
    await reloaded.load();
    expect(reloaded.packs.value.map((p) => p.cover), [0, 1, 2]);
  });

  test('first sticker sets the kind, writes files and the tray icon', () async {
    final pack = await repo.createPack('Cats');
    final sticker = await repo.addSticker(
      pack.id,
      await encoded(StickerKind.still, thumb: 'first'),
    );

    final saved = repo.byId(pack.id);
    expect(saved.kind, StickerKind.still);
    expect(saved.imageDataVersion, greaterThan(pack.imageDataVersion));
    expect(repo.stickerFile(pack.id, sticker).existsSync(), isTrue);
    expect(repo.trayFile(pack.id).readAsStringSync(), 'first');
  });

  test('refuses to mix still and animated stickers', () async {
    final pack = await repo.createPack('Cats');
    await repo.addSticker(pack.id, await encoded(StickerKind.still));

    expect(
      () async => repo.addSticker(pack.id, await encoded(StickerKind.animated)),
      throwsStateError,
    );
  });

  test('deleting the last sticker clears the kind and the tray', () async {
    final pack = await repo.createPack('Cats');
    final sticker = await repo.addSticker(
      pack.id,
      await encoded(StickerKind.animated),
    );

    await repo.deleteSticker(pack.id, sticker.id);

    expect(repo.byId(pack.id).kind, isNull);
    expect(repo.trayFile(pack.id).existsSync(), isFalse);
    expect(repo.stickerFile(pack.id, sticker).existsSync(), isFalse);
  });

  test('moving a sticker to the front makes it the tray icon', () async {
    final pack = await repo.createPack('Cats');
    await repo.addSticker(
      pack.id,
      await encoded(StickerKind.still, thumb: 'a'),
    );
    await repo.addSticker(
      pack.id,
      await encoded(StickerKind.still, thumb: 'b'),
    );

    await repo.moveSticker(pack.id, 1, 0);

    expect(repo.trayFile(pack.id).readAsStringSync(), 'b');
  });

  test('deletePack removes its folder', () async {
    final pack = await repo.createPack('Cats');
    await repo.deletePack(pack.id);

    expect(repo.packs.value, isEmpty);
    expect(repo.packDir(pack.id).existsSync(), isFalse);
  });

  test('two adds at the same time both survive', () async {
    final pack = await repo.createPack('Cats');
    final first = await encoded(StickerKind.still);
    final second = await encoded(StickerKind.still);

    await Future.wait([
      repo.addSticker(pack.id, first),
      repo.addSticker(pack.id, second),
    ]);

    final reloaded = PackRepository(root);
    await reloaded.load();
    expect(reloaded.byId(pack.id).stickers, hasLength(2));
  });

  test('a damaged index is set aside instead of crashing', () async {
    File('${root.path}/packs.json').writeAsStringSync('{not json');

    await repo.load();

    expect(repo.packs.value, isEmpty);
    expect(File('${root.path}/packs.json.bak').existsSync(), isTrue);
  });

  test('rejects empty names and wrong emoji counts', () async {
    final pack = await repo.createPack('Cats');

    expect(() => repo.createPack('   '), throwsArgumentError);
    expect(
      () async => repo.addSticker(
        pack.id,
        await encoded(StickerKind.still),
        emojis: const [],
      ),
      throwsArgumentError,
    );
    expect(repo.byId(pack.id).stickers, isEmpty);
  });

  test('deleting the first sticker moves the tray to the new first', () async {
    final pack = await repo.createPack('Cats');
    final a = await repo.addSticker(
      pack.id,
      await encoded(StickerKind.still, thumb: 'a'),
    );
    await repo.addSticker(
      pack.id,
      await encoded(StickerKind.still, thumb: 'b'),
    );

    await repo.deleteSticker(pack.id, a.id);

    expect(repo.trayFile(pack.id).readAsStringSync(), 'b');
  });

  test('pack rules: needs 3 stickers, full at 30', () {
    const sticker = Sticker(id: 'a', emojis: ['😀']);
    const two = StickerPack(id: 'p', name: 'p', stickers: [sticker, sticker]);
    final thirty = two.copyWith(
      stickers: List.filled(30, sticker),
      kind: StickerKind.still,
    );

    expect(two.missingForWhatsApp, 1);
    expect(two.canAddToWhatsApp, isFalse);
    expect(thirty.accepts(StickerKind.still), isFalse);
  });

  test('an edited sticker takes the old one\'s place and files', () async {
    final pack = await repo.createPack('Cats');
    final first = await repo.addSticker(
      pack.id,
      await encoded(StickerKind.still),
    );
    final second = await repo.addSticker(
      pack.id,
      await encoded(StickerKind.still),
    );
    final version = repo.byId(pack.id).imageDataVersion;

    final fresh = await repo.replaceSticker(
      pack.id,
      first.id,
      await encoded(StickerKind.still, thumb: 'new'),
      emojis: ['😂', '🔥'],
    );

    final now = repo.byId(pack.id);
    expect(now.stickers.map((s) => s.id), [fresh.id, second.id]);
    expect(now.stickers.first.emojis, ['😂', '🔥']);
    expect(now.imageDataVersion, greaterThan(version));
    expect(repo.stickerFile(pack.id, first).existsSync(), isFalse);
    // The first sticker is the tray icon, so the tray follows the edit.
    expect(repo.trayFile(pack.id).readAsStringSync(), 'new');
  });

  test('keeps how a sticker was made, and drops it with the sticker', () async {
    final pack = await repo.createPack('Clips');
    final source = File('${scratch.path}/picked.mp4')..writeAsStringSync('mp4');
    final sticker = await repo.addSticker(
      pack.id,
      await encoded(StickerKind.animated),
      recipe: StickerRecipe(
        video: true,
        source: source.path,
        framing: const Framing(scale: 1.5, turns: 1, flip: true),
        caption: const Caption(text: 'hi', angle: 0.3),
        start: const Duration(milliseconds: 1200),
        length: const Duration(seconds: 3),
      ),
    );

    final reloaded = PackRepository(root);
    await reloaded.load();
    final recipe = await reloaded.recipe(pack.id, sticker);
    expect(recipe, isNotNull);
    expect(recipe!.source, startsWith(reloaded.packDir(pack.id).path));
    expect(File(recipe.source).readAsStringSync(), 'mp4');
    expect(source.existsSync(), isFalse, reason: 'the pack owns it now');
    expect(recipe.framing, const Framing(scale: 1.5, turns: 1, flip: true));
    expect(recipe.caption, const Caption(text: 'hi', angle: 0.3));
    expect(recipe.start, const Duration(milliseconds: 1200));
    expect(recipe.length, const Duration(seconds: 3));
    expect(recipe.framing.offset, Offset.zero);

    await repo.deleteSticker(pack.id, sticker.id);
    expect(repo.packDir(pack.id).listSync().whereType<File>(), isEmpty);
  });

  test('stickers made before recipes have none', () async {
    final pack = await repo.createPack('Old');
    final sticker = await repo.addSticker(
      pack.id,
      await encoded(StickerKind.still),
    );
    expect(await repo.recipe(pack.id, sticker), isNull);
  });

  test(
    'a sticker sound is kept, listed for WhatsApp and deleted with it',
    () async {
      final pack = await repo.createPack('Loud');
      final encodedClip = await encoded(StickerKind.animated);
      final sound = File('${scratch.path}/x_sound.opus')
        ..writeAsStringSync('ogg');
      final sticker = await repo.addSticker(
        pack.id,
        EncodedSticker(
          webp: encodedClip.webp,
          thumbnail: encodedClip.thumbnail,
          kind: StickerKind.animated,
          sound: sound,
        ),
      );

      expect(sticker.sound, '${sticker.id}_sound.opus');
      final index = File('${root.path}/packs.json').readAsStringSync();
      expect(index, contains('"sound":"${sticker.id}_sound.opus"'));
      final reloaded = PackRepository(root);
      await reloaded.load();
      expect(reloaded.byId(pack.id).stickers.single.hasSound, isTrue);

      await repo.deleteSticker(pack.id, sticker.id);
      expect(repo.packDir(pack.id).listSync().whereType<File>(), isEmpty);
    },
  );
}
