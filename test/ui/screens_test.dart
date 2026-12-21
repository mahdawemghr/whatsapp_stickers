import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:whatsapp_stickers/app.dart';
import 'package:whatsapp_stickers/dependencies.dart';
import 'package:whatsapp_stickers/data/repositories/pack_repository.dart';
import 'package:whatsapp_stickers/data/services/background_remover.dart';
import 'package:whatsapp_stickers/data/services/settings.dart';
import 'package:whatsapp_stickers/data/services/sticker_encoder.dart';
import 'package:whatsapp_stickers/data/services/whatsapp_service.dart';
import 'package:whatsapp_stickers/domain/models/sticker_pack.dart';

void main() {
  late Directory root;
  late Dependencies deps;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('screens');
    final repository = PackRepository(root);
    final settings = Settings(File('${root.path}/settings.json'));
    deps = Dependencies(
      repository: repository,
      encoder: StickerEncoder(workDir: root, run: (_) async => false),
      whatsApp: const WhatsAppService(),
      settings: settings,
      backgroundRemover: BackgroundRemover(workDir: root),
    );
  });

  tearDown(() async => root.delete(recursive: true));

  testWidgets('first launch shows one clear next step', (tester) async {
    await tester.pumpWidget(PeelyApp(dependencies: deps));

    expect(find.text('Make your first pack'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'New pack'), findsOneWidget);
  });

  testWidgets('a new pack explains why it cannot go to WhatsApp yet', (
    tester,
  ) async {
    await tester.runAsync(() => deps.repository.createPack('Cats'));
    await tester.pumpWidget(PeelyApp(dependencies: deps));

    expect(find.text('No stickers yet'), findsOneWidget);
    await tester.tap(find.text('Cats'));
    await tester.pumpAndSettle();

    expect(
      find.text('Add 3 more stickers. WhatsApp needs at least 3.'),
      findsOneWidget,
    );
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Add to WhatsApp'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('add sticker offers photo, camera and video for an empty pack', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.runAsync(() => deps.repository.createPack('Cats'));
    await tester.pumpWidget(PeelyApp(dependencies: deps));
    await tester.tap(find.text('Cats'));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Add sticker'));
    await tester.pumpAndSettle();

    expect(find.text('Photo'), findsOneWidget);
    expect(find.text('Take photo'), findsOneWidget);
    expect(find.text('Record video'), findsOneWidget);
    expect(find.text('Video'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the language button switches the app to Arabic, right to left', (
    tester,
  ) async {
    await tester.pumpWidget(PeelyApp(dependencies: deps));
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    expect(find.text('اصنع أول حزمة'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text('اصنع أول حزمة'))),
      TextDirection.rtl,
    );
    expect(deps.settings.language, 'ar');

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Make your first pack'), findsOneWidget);
  });

  testWidgets('rename happens in a sheet and saves the new name', (
    tester,
  ) async {
    await tester.runAsync(() => deps.repository.createPack('Cats'));
    await tester.pumpWidget(PeelyApp(dependencies: deps));
    await tester.tap(find.text('Cats'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Rename pack'));
    await tester.pumpAndSettle();
    expect(find.text('Pack name'), findsOneWidget);
    // No character counter: the name limit is enforced quietly.
    expect(find.textContaining('/128'), findsNothing);

    await tester.enterText(find.byType(TextField), 'Dogs');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    await settleFileWork(tester);
    expect(deps.repository.packs.value.single.name, 'Dogs');
  });

  testWidgets('the trash button deletes the pack after asking', (tester) async {
    await tester.runAsync(() => deps.repository.createPack('Cats'));
    await tester.pumpWidget(PeelyApp(dependencies: deps));
    await tester.tap(find.text('Cats'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Delete pack'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this pack?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    await settleFileWork(tester);
    expect(deps.repository.packs.value, isEmpty);
    expect(find.text('Make your first pack'), findsOneWidget);
  });
  testWidgets('tapping a sticker opens it with edit, emoji and delete', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final pack = await deps.repository.createPack('Cats');
      for (var i = 0; i < 2; i++) {
        final webp = File('${root.path}/in$i.webp')..writeAsBytesSync(tinyPng);
        final thumb = File('${root.path}/in$i.png')..writeAsBytesSync(tinyPng);
        await deps.repository.addSticker(
          pack.id,
          EncodedSticker(webp: webp, thumbnail: thumb, kind: StickerKind.still),
        );
      }
    });
    await tester.pumpWidget(PeelyApp(dependencies: deps));
    await tester.tap(find.text('Cats'));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Sticker 2 of 2, open'));
    await tester.pumpAndSettle();
    expect(find.text('2 of 2'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Emoji'), findsOneWidget);
    expect(find.text('Make icon'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this sticker?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    await settleFileWork(tester);

    expect(deps.repository.packs.value.single.stickers, hasLength(1));
    expect(find.text('1 of 1'), findsOneWidget);
  });
}

/// Saving touches real files. Each file step finishes in real time and then
/// continues in the test's fake time, so alternate the two until it is done.
Future<void> settleFileWork(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// A 1×1 PNG; Flutter reads it whatever the file is called.
final tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);
