import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'data/repositories/pack_repository.dart';
import 'data/services/background_remover.dart';
import 'data/services/settings.dart';
import 'data/services/sticker_encoder.dart';
import 'data/services/whatsapp_service.dart';
import 'dependencies.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Application support is filesDir on Android, where the sticker
  // ContentProvider looks for packs. Keep the folder names in sync with it.
  final support = await getApplicationSupportDirectory();
  final temp = await getTemporaryDirectory();

  final repository = PackRepository(Directory('${support.path}/stickers'));
  final settings = Settings(File('${support.path}/settings.json'));
  await Future.wait([repository.load(), settings.load()]);

  runApp(
    StikrApp(
      dependencies: Dependencies(
        repository: repository,
        encoder: StickerEncoder(workDir: Directory('${temp.path}/encode')),
        whatsApp: const WhatsAppService(),
        settings: settings,
        backgroundRemover: BackgroundRemover(
          workDir: Directory('${temp.path}/cutout'),
        ),
      ),
    ),
  );
}
