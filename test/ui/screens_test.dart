import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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
import 'package:whatsapp_stickers/domain/models/failure.dart';
import 'package:whatsapp_stickers/domain/models/sticker_edit.dart';
import 'package:whatsapp_stickers/l10n/app_localizations.dart';
import 'package:whatsapp_stickers/ui/core/theme.dart';
import 'package:whatsapp_stickers/ui/features/pack/make_sticker_flow.dart';
import 'package:whatsapp_stickers/ui/features/pack/pack_view_model.dart';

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
  testWidgets('a sticker over the size limit offers smaller, edit or cancel', (
    tester,
  ) async {
    final pack = await tester.runAsync(() => deps.repository.createPack('Big'));
    // An encoder whose output never fits, like a very detailed photo.
    final bigDeps = Dependencies(
      repository: deps.repository,
      encoder: StickerEncoder(
        workDir: root,
        run: (args) async {
          await File(args.last).writeAsBytes(Uint8List(200 * 1024));
          return true;
        },
      ),
      whatsApp: const WhatsAppService(),
      settings: deps.settings,
      backgroundRemover: deps.backgroundRemover,
    );
    final viewModel = PackViewModel(dependencies: bigDeps, packId: pack!.id);
    var editAgainCalls = 0;
    ({bool made, Failure? failure})? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await makeStickerFlow(
              context,
              viewModel,
              EditedPhoto(tinyPng, emojis: const ['😀']),
              editAgain: (_) async {
                editAgainCalls++;
                return null;
              },
            ),
            child: const Text('make'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('make'));
    await settleUntil(
      tester,
      () => find.byType(AlertDialog).evaluate().isNotEmpty || result != null,
    );
    expect(find.text('Too big for WhatsApp'), findsOneWidget);
    expect(find.text('Make smaller'), findsOneWidget);
    expect(find.text('Edit again'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);

    await tester.tap(find.text('Make smaller'));
    await tester.pumpAndSettle(); // let the first dialog close
    await settleUntil(
      tester,
      () => find.byType(AlertDialog).evaluate().isNotEmpty || result != null,
    );
    expect(find.text('Too big for WhatsApp'), findsOneWidget);
    expect(find.text('Make smaller'), findsNothing, reason: 'already tried');
    expect(find.textContaining('Even at lower quality'), findsOneWidget);

    await tester.tap(find.text('Edit again'));
    await settleUntil(tester, () => result != null);
    expect(editAgainCalls, 1);
    expect(result?.made, isFalse);
    expect(result?.failure, isNull, reason: 'backing out needs no message');
    expect(viewModel.pack!.stickers, isEmpty);
    viewModel.dispose();
  });
}

/// Saving touches real files. Each file step finishes in real time and then
/// continues in the test's fake time, so alternate the two until it is done.
/// Lets real file work run until [done], for flows with many file steps.
Future<void> settleUntil(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 200 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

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
