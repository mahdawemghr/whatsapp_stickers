import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../domain/models/sticker_edit.dart';
import '../../domain/models/sticker_pack.dart';

/// A sticker the encoder has produced but no pack owns yet.
class EncodedSticker {
  const EncodedSticker({
    required this.webp,
    required this.thumbnail,
    required this.kind,
    this.sound,
  });

  final File webp;
  final File thumbnail;
  final StickerKind kind;

  /// Opus or M4A that WhatsApp plays when the sticker is tapped.
  final File? sound;
}

/// Packs live on disk as `<root>/packs.json` plus one folder per pack.
/// The Android ContentProvider reads the same layout, so keep them in sync.
class PackRepository {
  PackRepository(this.root);

  final Directory root;
  final _packs = ValueNotifier<List<StickerPack>>(const []);
  final _random = Random();

  /// Every change runs after the previous one finished, so two quick taps
  /// never both start from the same old copy of a pack.
  Future<void> _queue = Future.value();

  Future<T> _serial<T>(Future<T> Function() change) {
    final result = _queue.then((_) => change());
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  ValueListenable<List<StickerPack>> get packs => _packs;

  File get _index => File('${root.path}/packs.json');

  Directory packDir(String packId) => Directory('${root.path}/$packId');

  File stickerFile(String packId, Sticker sticker) =>
      File('${packDir(packId).path}/${sticker.fileName}');

  /// A small still frame; cheaper than the WebP for lists.
  File thumbnailFile(String packId, Sticker sticker) =>
      File('${packDir(packId).path}/${sticker.thumbnailName}');

  File _recipeFile(String packId, String stickerId) =>
      File('${packDir(packId).path}/${stickerId}_recipe.json');

  /// How [sticker] was made, so it can be opened in the editor again. Null
  /// for stickers made before recipes were kept, or if its files are gone.
  Future<StickerRecipe?> recipe(String packId, Sticker sticker) async {
    final file = _recipeFile(packId, sticker.id);
    try {
      if (!await file.exists()) return null;
      final json =
          jsonDecode(await file.readAsString()) as Map<String, Object?>;
      final recipe = StickerRecipe.fromJson(json, packDir(packId).path);
      if (!await File(recipe.source).exists()) return null;
      if (recipe.cutout case final cutout? when !await File(cutout).exists()) {
        return null;
      }
      return recipe;
    } on Object catch (error) {
      debugPrint('Unreadable recipe for ${sticker.id}: $error');
      return null;
    }
  }

  /// Moves the recipe's files into the pack under [stickerId]'s name.
  Future<void> _keepRecipe(
    String packId,
    String stickerId,
    StickerRecipe recipe,
  ) async {
    final dir = packDir(packId).path;
    String ext(String path) {
      final name = path.split('/').last;
      final dot = name.lastIndexOf('.');
      return dot < 0 ? '' : name.substring(dot);
    }

    final source = '$dir/${stickerId}_source${ext(recipe.source)}';
    await _move(File(recipe.source), source);
    String? cutout;
    if (recipe.cutout case final from?) {
      cutout = '$dir/${stickerId}_cutout.png';
      await _move(File(from), cutout);
    }
    final kept = recipe.withFiles(source: source, cutout: cutout);
    await _recipeFile(
      packId,
      stickerId,
    ).writeAsString(jsonEncode(kept.toJson()), flush: true);
  }

  /// Moves the encoded sound (if any) into the pack; returns its file name.
  Future<String?> _keepSound(
    String packId,
    String stickerId,
    File? sound,
  ) async {
    if (sound == null) return null;
    final ext = sound.path.endsWith('.m4a') ? 'm4a' : 'opus';
    final name = '${stickerId}_sound.$ext';
    await _move(sound, '${packDir(packId).path}/$name');
    return name;
  }

  /// Every file that belongs to [stickerId]: the WebP, thumbnail and recipe.
  Future<void> _deleteStickerFiles(String packId, String stickerId) async {
    final dir = packDir(packId);
    if (!await dir.exists()) return;
    await for (final entry in dir.list()) {
      final name = entry.uri.pathSegments.last;
      if (entry is File &&
          (name == '$stickerId.webp' || name.startsWith('${stickerId}_'))) {
        await entry.delete();
      }
    }
  }

  File trayFile(String packId) =>
      File('${packDir(packId).path}/${StickerPack.trayFileName}');

  StickerPack byId(String packId) =>
      _packs.value.firstWhere((p) => p.id == packId);

  /// Loads the index. A damaged index is kept as `packs.json.bak` and the
  /// app starts empty rather than failing to open.
  Future<void> load() async {
    if (!await _index.exists()) return;
    try {
      final json =
          jsonDecode(await _index.readAsString()) as Map<String, Object?>;
      _packs.value = [
        for (final p in json['packs']! as List)
          StickerPack.fromJson((p as Map).cast<String, Object?>()),
      ];
    } on Object catch (error) {
      debugPrint('packs.json unreadable, moved aside: $error');
      await _index.rename('${_index.path}.bak');
      _packs.value = const [];
    }
  }

  Future<StickerPack> createPack(String name) => _serial(() async {
    // Next colour after the newest pack's, so neighbours never match.
    final last = _packs.value.lastOrNull?.cover;
    final pack = StickerPack(
      id: _newId(),
      name: _validName(name),
      stickers: const [],
      cover: last == null
          ? _packs.value.length % PackRules.coverColors
          : (last + 1) % PackRules.coverColors,
    );
    await packDir(pack.id).create(recursive: true);
    await _save([..._packs.value, pack]);
    return pack;
  });

  Future<void> renamePack(String packId, String name) =>
      _serial(() => _update(byId(packId).copyWith(name: _validName(name))));

  Future<void> deletePack(String packId) => _serial(() async {
    await _save([
      for (final p in _packs.value)
        if (p.id != packId) p,
    ]);
    final dir = packDir(packId);
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  /// Moves the encoded files into the pack. Throws [StateError] if the pack
  /// is full or holds the other kind of sticker.
  Future<Sticker> addSticker(
    String packId,
    EncodedSticker encoded, {
    List<String> emojis = const [PackRules.defaultEmoji],
    StickerRecipe? recipe,
  }) => _serial(() async {
    final pack = byId(packId);
    if (!pack.accepts(encoded.kind)) {
      throw StateError(
        'Pack $packId cannot take a ${encoded.kind.name} sticker',
      );
    }
    final id = _newId();
    final dir = packDir(packId).path;
    final webp = File('$dir/$id.webp');
    final thumb = File('$dir/${id}_thumb.png');
    late final Sticker sticker;
    try {
      await _move(encoded.webp, webp.path);
      await _move(encoded.thumbnail, thumb.path);
      sticker = Sticker(
        id: id,
        emojis: _validEmojis(emojis),
        sound: await _keepSound(packId, id, encoded.sound),
      );
      if (recipe != null) await _keepRecipeSafely(packId, id, recipe);
      await _update(
        pack.copyWith(
          stickers: [...pack.stickers, sticker],
          kind: encoded.kind,
        ),
      );
    } on Object {
      await _deleteStickerFiles(packId, id);
      rethrow;
    }
    return sticker;
  });

  /// Puts [encoded] where [stickerId] was. The new version gets a new id, so
  /// no cache (ours or WhatsApp's) can show the old picture under it.
  Future<Sticker> replaceSticker(
    String packId,
    String stickerId,
    EncodedSticker encoded, {
    required List<String> emojis,
    StickerRecipe? recipe,
  }) => _serial(() async {
    final pack = byId(packId);
    final index = pack.stickers.indexWhere((s) => s.id == stickerId);
    if (index < 0) throw StateError('No sticker $stickerId in $packId');
    if (encoded.kind != pack.kind) {
      throw StateError(
        'Pack $packId cannot take a ${encoded.kind.name} sticker',
      );
    }
    final old = pack.stickers[index];
    final id = _newId();
    final dir = packDir(packId).path;
    final webp = File('$dir/$id.webp');
    final thumb = File('$dir/${id}_thumb.png');
    late final Sticker sticker;
    try {
      await _move(encoded.webp, webp.path);
      await _move(encoded.thumbnail, thumb.path);
      sticker = Sticker(
        id: id,
        emojis: _validEmojis(emojis),
        sound: await _keepSound(packId, id, encoded.sound),
      );
      if (recipe != null) await _keepRecipeSafely(packId, id, recipe);
      await _update(
        pack.copyWith(stickers: [...pack.stickers]..[index] = sticker),
      );
    } on Object {
      await _deleteStickerFiles(packId, id);
      rethrow;
    }
    await _deleteStickerFiles(packId, old.id);
    return sticker;
  });

  Future<void> deleteSticker(String packId, String stickerId) =>
      _serial(() async {
        final pack = byId(packId);
        final sticker = pack.stickers.firstWhere((s) => s.id == stickerId);
        final remaining = [...pack.stickers]..remove(sticker);
        await _update(
          pack.copyWith(stickers: remaining, clearKind: remaining.isEmpty),
        );
        await _deleteStickerFiles(packId, sticker.id);
      });

  /// [to] is the index in the list after the sticker was removed.
  Future<void> moveSticker(String packId, int from, int to) =>
      _serial(() async {
        final pack = byId(packId);
        RangeError.checkValidIndex(from, pack.stickers, 'from');
        RangeError.checkValueInInterval(to, 0, pack.stickers.length - 1, 'to');
        final stickers = [...pack.stickers];
        stickers.insert(to, stickers.removeAt(from));
        await _update(pack.copyWith(stickers: stickers));
      });

  Future<void> setEmojis(
    String packId,
    String stickerId,
    List<String> emojis,
  ) => _serial(() {
    final pack = byId(packId);
    final valid = _validEmojis(emojis);
    return _update(
      pack.copyWith(
        stickers: [
          for (final s in pack.stickers)
            s.id == stickerId ? s.copyWith(emojis: valid) : s,
        ],
      ),
    );
  });

  /// Saves [pack] with a new data version and a fresh tray icon. If the tray
  /// copy fails nothing is saved, so the version never runs ahead of the files.
  Future<void> _update(StickerPack pack) async {
    final next = pack.copyWith(imageDataVersion: pack.imageDataVersion + 1);
    await _syncTray(next);
    await _save([for (final p in _packs.value) p.id == next.id ? next : p]);
  }

  Future<void> _syncTray(StickerPack pack) async {
    final tray = trayFile(pack.id);
    if (pack.stickers.isEmpty) {
      if (await tray.exists()) await tray.delete();
      return;
    }
    final thumb = File(
      '${packDir(pack.id).path}/${pack.stickers.first.thumbnailName}',
    );
    await thumb.copy(tray.path);
  }

  Future<void> _save(List<StickerPack> packs) async {
    await root.create(recursive: true);
    final tmp = File('${_index.path}.tmp');
    await tmp.writeAsString(
      jsonEncode({
        'packs': [for (final p in packs) p.toJson()],
      }),
      flush: true,
    );
    await tmp.rename(_index.path);
    _packs.value = List.unmodifiable(packs);
  }

  /// A sticker without its recipe still works, so a failure here only means
  /// it can't be edited later.
  Future<void> _keepRecipeSafely(
    String packId,
    String stickerId,
    StickerRecipe recipe,
  ) async {
    try {
      await _keepRecipe(packId, stickerId, recipe);
    } on Object catch (error) {
      debugPrint('Could not keep recipe for $stickerId: $error');
      for (final suffix in ['_recipe.json', '_cutout.png']) {
        final file = File('${packDir(packId).path}/$stickerId$suffix');
        if (await file.exists()) await file.delete();
      }
    }
  }

  Future<void> _move(File from, String to) async {
    try {
      await from.rename(to);
    } on FileSystemException {
      // rename fails across file systems (cache dir -> files dir on some phones).
      await from.copy(to);
      await from.delete();
    }
  }

  String _validName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > PackRules.maxNameLength) {
      throw ArgumentError.value(
        name,
        'name',
        'must be 1 to ${PackRules.maxNameLength} characters',
      );
    }
    return trimmed;
  }

  List<String> _validEmojis(List<String> emojis) {
    if (emojis.isEmpty || emojis.length > PackRules.maxEmojis) {
      throw ArgumentError.value(
        emojis,
        'emojis',
        'must hold 1 to ${PackRules.maxEmojis}',
      );
    }
    return List.unmodifiable(emojis);
  }

  String _newId() =>
      '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
      '${_random.nextInt(1 << 20).toRadixString(36)}';
}
