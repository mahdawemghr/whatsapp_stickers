import 'package:flutter/foundation.dart';

import '../../../data/repositories/pack_repository.dart';
import '../../../data/services/whatsapp_service.dart';
import '../../../domain/models/sticker_pack.dart';

class PacksViewModel extends ChangeNotifier {
  PacksViewModel({required this.repository, required this.whatsAppStatus}) {
    repository.packs.addListener(notifyListeners);
    whatsAppStatus.addListener(notifyListeners);
    refreshWhatsApp();
  }

  final PackRepository repository;
  final WhatsAppStatus whatsAppStatus;

  List<StickerPack> get packs => repository.packs.value;

  bool isInWhatsApp(StickerPack pack) => whatsAppStatus.isAdded(pack.id);

  /// WhatsApp can drop a pack while we're away, so ask again on every return.
  Future<void> refreshWhatsApp() =>
      whatsAppStatus.refresh(packs.map((p) => p.id));

  /// Creates a pack with a name that isn't taken yet: "My stickers",
  /// "My stickers 2", ... [base] comes in the user's language.
  Future<StickerPack> createPack(String base) {
    final taken = packs.map((p) => p.name).toSet();
    var name = base;
    for (var n = 2; taken.contains(name); n++) {
      name = '$base $n';
    }
    return repository.createPack(name);
  }

  @override
  void dispose() {
    repository.packs.removeListener(notifyListeners);
    whatsAppStatus.removeListener(notifyListeners);
    super.dispose();
  }
}
