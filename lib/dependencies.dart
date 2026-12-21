import 'data/repositories/pack_repository.dart';
import 'data/services/background_remover.dart';
import 'data/services/settings.dart';
import 'data/services/sticker_encoder.dart';
import 'data/services/whatsapp_service.dart';

/// The app's long-lived services, built once in main().
class Dependencies {
  Dependencies({
    required this.repository,
    required this.encoder,
    required this.whatsApp,
    required this.settings,
    required this.backgroundRemover,
  }) : whatsAppStatus = WhatsAppStatus(whatsApp);

  final PackRepository repository;
  final StickerEncoder encoder;
  final WhatsAppService whatsApp;
  final Settings settings;
  final BackgroundRemover backgroundRemover;
  final WhatsAppStatus whatsAppStatus;
}
