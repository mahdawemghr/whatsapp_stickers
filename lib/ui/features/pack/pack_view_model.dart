import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../../data/repositories/pack_repository.dart';
import '../../../data/services/background_remover.dart';
import '../../../data/services/sticker_encoder.dart';
import '../../../data/services/whatsapp_service.dart';
import '../../../dependencies.dart';
import '../../../domain/models/failure.dart';
import '../../../domain/models/sticker_edit.dart';
import '../../../domain/models/sticker_pack.dart';

enum PackTask { idle, makingSticker, addingToWhatsApp }

/// Actions return null when they worked, or a [Failure] to show the user.
class PackViewModel extends ChangeNotifier {
  PackViewModel({required Dependencies dependencies, required this.packId})
    : _deps = dependencies {
    _deps.repository.packs.addListener(notifyListeners);
    _deps.whatsAppStatus.addListener(notifyListeners);
  }

  final Dependencies _deps;
  final String packId;

  PackTask _task = PackTask.idle;
  PackTask get task => _task;
  bool get isBusy => _task != PackTask.idle;

  /// Null once the pack has been deleted.
  StickerPack? get pack =>
      _deps.repository.packs.value.where((p) => p.id == packId).firstOrNull;

  /// WhatsApp already has this pack. New stickers reach it on their own,
  /// because WhatsApp reads them from our ContentProvider.
  bool get isInWhatsApp => _deps.whatsAppStatus.isAdded(packId);

  File stickerFile(Sticker sticker) =>
      _deps.repository.stickerFile(packId, sticker);

  /// The sound WhatsApp plays for [sticker], or null if it is silent.
  File? soundFile(Sticker sticker) => switch (sticker.sound) {
    final name? => File('${_deps.repository.packDir(packId).path}/$name'),
    null => null,
  };

  StickerEncoder get encoder => _deps.encoder;
  BackgroundRemover get remover => _deps.backgroundRemover;

  /// Encodes what the editor made and adds it to the pack, or puts it where
  /// [replacing] was.
  /// Makes [edited] into a sticker (in [replacing]'s place, if given).
  /// [smaller] lowers quality and frame rate, for a sticker that came out
  /// over WhatsApp's size limit.
  Future<Failure?> addEdited(
    EditedSticker edited, {
    Sticker? replacing,
    bool smaller = false,
  }) => switch (edited) {
    EditedPhoto(:final png) => _makeSticker(
      StickerKind.still,
      () => _deps.encoder.encodeStill(png, smaller: smaller),
      edited.emojis,
      replacing,
      () async => edited.recipe,
    ),
    EditedClip(:final clip) => _makeSticker(
      StickerKind.animated,
      () => _deps.encoder.encodeClip(clip, smaller: smaller),
      edited.emojis,
      replacing,
      () => _keepClipSource(edited.recipe),
    ),
  };

  /// A small copy of the picked part of the video, so the sticker can be
  /// edited again even if the original is deleted from the phone.
  Future<StickerRecipe?> _keepClipSource(StickerRecipe? recipe) async {
    if (recipe == null) return null;
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/source_${DateTime.now().microsecondsSinceEpoch}.mp4',
    );
    final offset = await _deps.encoder.keepSource(
      recipe.source,
      recipe.start,
      recipe.length,
      file,
    );
    if (offset == null) return null;
    return StickerRecipe(
      video: true,
      source: file.path,
      framing: recipe.framing,
      caption: recipe.caption,
      start: offset,
      length: recipe.length,
    );
  }

  /// How [sticker] was made, or null if it can't be opened in the editor.
  Future<StickerRecipe?> recipeFor(Sticker sticker) =>
      _deps.repository.recipe(packId, sticker);

  /// Checks the pack can take a sticker of [kind] before the user spends
  /// time editing one.
  Failure? canTake(StickerKind kind) {
    final current = pack;
    if (current == null) return null;
    if (current.isFull) return const Failure(Problem.packFull);
    if (!current.accepts(kind)) return const Failure(Problem.mixedKinds);
    return null;
  }

  Future<Failure?> _makeSticker(
    StickerKind kind,
    Future<EncodedSticker> Function() encode,
    List<String> emojis,
    Sticker? replacing,
    Future<StickerRecipe?> Function() recipe,
  ) async {
    final current = pack;
    if (current == null || isBusy) return null;
    // Check before the slow encode, so the user isn't kept waiting for a "no".
    if (replacing == null && current.isFull) {
      return const Failure(Problem.packFull);
    }
    if (!current.accepts(kind)) {
      return const Failure(Problem.mixedKinds);
    }
    _setTask(PackTask.makingSticker);
    EncodedSticker? encoded;
    try {
      encoded = await encode();
      final kept = await recipe();
      if (replacing == null) {
        await _deps.repository.addSticker(
          packId,
          encoded,
          emojis: emojis,
          recipe: kept,
        );
      } else {
        await _deps.repository.replaceSticker(
          packId,
          replacing.id,
          encoded,
          emojis: emojis,
          recipe: kept,
        );
      }
      return null;
    } on StickerEncodeException catch (e) {
      return Failure(switch (e.problem) {
        EncodeProblem.photoTooDetailed => Problem.photoTooDetailed,
        EncodeProblem.clipTooBusy => Problem.clipTooBusy,
        EncodeProblem.unreadable => Problem.unreadable,
      });
    } on FileSystemException {
      await _discard(encoded);
      return const Failure(Problem.noSpace);
    } on Object catch (error) {
      // The pack was deleted meanwhile, or the codec failed in a way we
      // can't name. Either way the user can simply try again.
      debugPrint('Sticker failed: $error');
      await _discard(encoded);
      return const Failure(Problem.stickerFailed);
    } finally {
      _setTask(PackTask.idle);
    }
  }

  Future<void> _discard(EncodedSticker? encoded) async {
    if (encoded == null) return;
    for (final file in [encoded.webp, encoded.thumbnail, ?encoded.sound]) {
      if (await file.exists()) await file.delete();
    }
  }

  /// [added] is true only when the user confirmed in WhatsApp; cancelling
  /// there needs no message.
  Future<({bool added, Failure? failure})> addToWhatsApp() async {
    final current = pack;
    if (current == null || !current.canAddToWhatsApp || isBusy) {
      return (added: false, failure: null);
    }
    _setTask(PackTask.addingToWhatsApp);
    try {
      final outcome = await _deps.whatsApp.addPack(
        id: current.id,
        name: current.name,
      );
      if (outcome != AddPackOutcome.added) return (added: false, failure: null);
      _deps.whatsAppStatus.markAdded(current.id);
      return (added: true, failure: null);
    } on AddPackException catch (e) {
      final problem = switch (e.failure) {
        AddPackFailure.notInstalled => Problem.whatsAppMissing,
        AddPackFailure.outdated => Problem.whatsAppOld,
        AddPackFailure.rejected => Problem.whatsAppRejected,
        AddPackFailure.androidOnly => Problem.whatsAppAndroidOnly,
        AddPackFailure.other => Problem.whatsAppFailed,
      };
      return (added: false, failure: Failure(problem, e.detail));
    } finally {
      _setTask(PackTask.idle);
    }
  }

  Future<void> rename(String name) => _deps.repository.renamePack(packId, name);

  Future<void> setEmojis(Sticker sticker, List<String> emojis) =>
      _deps.repository.setEmojis(packId, sticker.id, emojis);

  Future<void> deleteSticker(Sticker sticker) =>
      _deps.repository.deleteSticker(packId, sticker.id);

  /// The first sticker is the pack's icon in WhatsApp.
  Future<void> useAsIcon(Sticker sticker) async {
    final from = pack?.stickers.indexOf(sticker) ?? -1;
    if (from <= 0) return;
    await _deps.repository.moveSticker(packId, from, 0);
  }

  Future<Failure?> deletePack() async {
    try {
      await _deps.repository.deletePack(packId);
      return null;
    } on FileSystemException {
      return const Failure(Problem.deleteFailed);
    }
  }

  // Encoding can finish after the user has left the screen.
  bool _disposed = false;

  void _setTask(PackTask task) {
    _task = task;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _deps.repository.packs.removeListener(notifyListeners);
    _deps.whatsAppStatus.removeListener(notifyListeners);
    super.dispose();
  }
}
