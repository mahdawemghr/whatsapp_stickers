import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'dependencies.dart';
import 'l10n/app_localizations.dart';
import 'ui/core/theme.dart';
import 'ui/features/packs/packs_screen.dart';

class PeelyApp extends StatelessWidget {
  const PeelyApp({super.key, required this.dependencies});

  final Dependencies dependencies;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: dependencies.settings,
      builder: (context, _) {
        final code = dependencies.settings.language;
        final arabic =
            (code ?? PlatformDispatcher.instance.locale.languageCode) == 'ar';
        return MaterialApp(
          onGenerateTitle: (context) => L10n.of(context).appTitle,
          debugShowCheckedModeBanner: false,
          locale: code == null ? null : Locale(code),
          supportedLocales: L10n.supportedLocales,
          localizationsDelegates: const [
            L10n.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: buildTheme(Brightness.light, arabic: arabic),
          darkTheme: buildTheme(Brightness.dark, arabic: arabic),
          home: PacksScreen(dependencies: dependencies),
        );
      },
    );
  }
}
