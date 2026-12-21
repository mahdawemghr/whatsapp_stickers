import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum AddPackOutcome { added, cancelled }

enum AddPackFailure { notInstalled, outdated, rejected, androidOnly, other }

class AddPackException implements Exception {
  const AddPackException(this.failure, [this.detail]);

  final AddPackFailure failure;

  /// WhatsApp's own reason when it rejects a pack (English, from WhatsApp).
  final String? detail;

  @override
  String toString() => 'AddPackException($failure, $detail)';
}

/// Hands packs to WhatsApp through the native side (MainActivity on Android).
class WhatsAppService {
  const WhatsAppService();

  static const _channel = MethodChannel('peely/whatsapp');

  Future<AddPackOutcome> addPack({
    required String id,
    required String name,
  }) async {
    try {
      final outcome = await _channel.invokeMethod<String>('addPack', {
        'id': id,
        'name': name,
      });
      return outcome == 'added'
          ? AddPackOutcome.added
          : AddPackOutcome.cancelled;
    } on PlatformException catch (e) {
      throw AddPackException(switch (e.code) {
        'not_installed' => AddPackFailure.notInstalled,
        'not_supported' => AddPackFailure.outdated,
        'rejected' => AddPackFailure.rejected,
        _ => AddPackFailure.other,
      }, e.message);
    } on MissingPluginException {
      throw const AddPackException(AddPackFailure.androidOnly);
    }
  }

  /// Asks WhatsApp which of [ids] it already has. Unknown counts as not added,
  /// so a failed check never hides the Add button.
  Future<Set<String>> addedPacks(Iterable<String> ids) async {
    if (ids.isEmpty) return const {};
    try {
      final added = await _channel.invokeListMethod<String>('addedPacks', {
        'ids': ids.toList(),
      });
      return {...?added};
    } on PlatformException catch (e) {
      debugPrint('WhatsApp status check failed: ${e.message}');
      return const {};
    } on MissingPluginException {
      return const {};
    }
  }
}

/// Which packs WhatsApp already has, shared by every screen.
class WhatsAppStatus extends ValueNotifier<Set<String>> {
  WhatsAppStatus(this._service) : super(const {});

  final WhatsAppService _service;

  bool isAdded(String packId) => value.contains(packId);

  Future<void> refresh(Iterable<String> packIds) async {
    value = await _service.addedPacks(packIds);
  }

  void markAdded(String packId) => value = {...value, packId};
}
