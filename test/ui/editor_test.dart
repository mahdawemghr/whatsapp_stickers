import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:whatsapp_stickers/data/services/background_remover.dart';
import 'package:whatsapp_stickers/data/services/sticker_encoder.dart';
import 'package:whatsapp_stickers/l10n/app_localizations.dart';
import 'package:whatsapp_stickers/ui/core/theme.dart';
import 'package:whatsapp_stickers/ui/features/editor/editor_screen.dart';

void main() {
  late Directory work;
  late File photo;

  setUp(() async {
    work = await Directory.systemTemp.createTemp('editor');
    photo = File('${work.path}/photo.png')..writeAsBytesSync(_tinyPng);
  });

  tearDown(() => work.delete(recursive: true));

  Future<void> openEditor(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => StickerEditorScreen(
                      path: photo.path,
                      isVideo: false,
                      encoder: StickerEncoder(
                        workDir: work,
                        run: (_) async => false,
                      ),
                      remover: BackgroundRemover(workDir: work),
                      sheet: SheetColor.all.first,
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  testWidgets('make sticker sits in the top bar, away from the tools', (
    tester,
  ) async {
    await openEditor(tester);

    final make = find.widgetWithText(FilledButton, 'Make sticker');
    expect(make, findsOneWidget);
    expect(find.ancestor(of: make, matching: find.byType(AppBar)), findsOne);
    for (final tool in ['Crop', 'Text', 'Background', 'Emoji']) {
      expect(find.text(tool), findsOneWidget);
    }
    // Crop is open first, with its one-tap actions.
    expect(find.text('Rotate'), findsOneWidget);
    expect(find.text('Flip'), findsOneWidget);
  });

  testWidgets('leaving with changes asks first; untouched leaves at once', (
    tester,
  ) async {
    await openEditor(tester);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget, reason: 'nothing changed');

    await openEditor(tester);
    await tester.tap(find.text('Rotate'));
    await tester.pump();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Discard this sticker?'), findsOneWidget);

    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('Make sticker'), findsOneWidget);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('the text tool shows size and turn once there is text', (
    tester,
  ) async {
    await openEditor(tester);
    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    expect(find.text('Size'), findsNothing);

    await tester.enterText(find.byType(TextField), 'Hello');
    await tester.pumpAndSettle();
    expect(find.text('Size'), findsOneWidget);
    expect(find.text('Turn'), findsOneWidget);
  });
}

final _tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);
