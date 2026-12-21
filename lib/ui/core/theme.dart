import 'package:flutter/material.dart';

import '../../domain/models/sticker_pack.dart';

/// Spacing on a 4 pt grid. See .squad/DESIGN.md.
abstract final class Space {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 20;
  static const double xl = 28;
  static const double xxl = 40;
}

/// Smallest touch target (Material and Apple both ask for 48).
const double minTapTarget = 48;

abstract final class Radii {
  static const control = BorderRadius.all(Radius.circular(14));
  static const sheet = BorderRadius.all(Radius.circular(28));
}

abstract final class Motion {
  static const press = Duration(milliseconds: 120);
  static const small = Duration(milliseconds: 220);
  static const slap = Duration(milliseconds: 520);

  /// The home sheets dealing in, end to end across all of them.
  static const entrance = Duration(milliseconds: 900);
}

abstract final class Fonts {
  static const display = 'BricolageGrotesque';
  static const text = 'Manrope';
  static const arabicDisplay = 'Lalezar';
  static const arabicText = 'ReadexPro';
}

final _arabicLetters = RegExp(
  r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]',
);

/// True when [text] holds Arabic letters, which need their own fonts and must
/// never get letter-spacing (it breaks the joins between letters).
bool hasArabic(String text) => _arabicLetters.hasMatch(text);

/// A pack's cover colour and the ink that reads on it.
@immutable
class SheetColor {
  const SheetColor(this.fill, this.ink);

  final Color fill;
  final Color ink;

  static const _ink = Color(0xFF14163A);
  static const all = [
    SheetColor(Color(0xFFC9F25B), _ink), // lime
    SheetColor(Color(0xFFFF5FA2), _ink), // bubblegum (white only reaches 2.9:1)
    SheetColor(Color(0xFF2D5BFF), Colors.white), // cobalt
    SheetColor(Color(0xFFFFD23F), _ink), // sun
    SheetColor(Color(0xFF7CE0C3), _ink), // mint
    SheetColor(Color(0xFFB9A4FF), _ink), // lilac
  ];

  /// The pack's saved cover colour, wrapped to the colours there are; older packs fall back to one derived
  /// from the id, so they still keep a stable colour.
  static SheetColor forPack(StickerPack pack) =>
      all[(pack.cover ?? pack.id.codeUnits.fold<int>(0, (sum, c) => sum + c)) %
          all.length];
}

/// Chrome colours the Material scheme has no slot for.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.page,
    required this.surface,
    required this.ink,
    required this.slate,
    required this.line,
  });

  final Color page;
  final Color surface;
  final Color ink;
  final Color slate;
  final Color line;

  static const light = Palette(
    page: Color(0xFFEEF0F6),
    surface: Colors.white,
    ink: Color(0xFF14163A),
    slate: Color(0xFF5A5F86),
    line: Color(0xFFD9DCEA),
  );

  static const dark = Palette(
    page: Color(0xFF0F1130),
    surface: Color(0xFF1A1D45),
    ink: Color(0xFFF2F3FF),
    slate: Color(0xFFA3A7D0),
    line: Color(0xFF2C3066),
  );

  static Palette of(BuildContext context) =>
      Theme.of(context).extension<Palette>()!;

  @override
  Palette copyWith({
    Color? page,
    Color? surface,
    Color? ink,
    Color? slate,
    Color? line,
  }) => Palette(
    page: page ?? this.page,
    surface: surface ?? this.surface,
    ink: ink ?? this.ink,
    slate: slate ?? this.slate,
    line: line ?? this.line,
  );

  @override
  Palette lerp(Palette? other, double t) {
    if (other == null) return this;
    return Palette(
      page: Color.lerp(page, other.page, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      slate: Color.lerp(slate, other.slate, t)!,
      line: Color.lerp(line, other.line, t)!,
    );
  }
}

/// Both bundled fonts are variable, so weights are set on the 'wght' axis.
/// Without this the engine fakes bold from the default master.
List<FontVariation> weight(double w) => [FontVariation.weight(w)];

/// Display styles, picked by the text they show: Bricolage Grotesque for
/// Latin, Lalezar for Arabic (a single heavy weight, so no faux bold).
abstract final class Display {
  static TextStyle _style(
    String text,
    Color color, {
    required double size,
    required double height,
    required double tracking,
  }) {
    if (hasArabic(text)) {
      return TextStyle(
        fontFamily: Fonts.arabicDisplay,
        fontFamilyFallback: const [Fonts.display],
        fontSize: size * 0.92,
        height: 1.35,
        color: color,
      );
    }
    return TextStyle(
      fontFamily: Fonts.display,
      fontFamilyFallback: const [Fonts.arabicDisplay],
      fontSize: size,
      height: height,
      fontWeight: FontWeight.w800,
      fontVariations: weight(800),
      letterSpacing: tracking,
      color: color,
    );
  }

  static TextStyle hero(Color color, String text) =>
      _style(text, color, size: 44, height: 0.98, tracking: -1.6);

  static TextStyle title(Color color, String text) =>
      _style(text, color, size: 32, height: 1.0, tracking: -1.0);

  static TextStyle packName(Color color, String text) =>
      _style(text, color, size: 22, height: 1.05, tracking: -0.5);
}

ThemeData buildTheme(Brightness brightness, {bool arabic = false}) {
  final isDark = brightness == Brightness.dark;
  final p = isDark ? Palette.dark : Palette.light;
  // The primary pill inverts with the mode: ink on light, white on dark.
  final pill = p.ink;
  final onPill = isDark ? const Color(0xFF14163A) : Colors.white;

  final scheme = ColorScheme(
    brightness: brightness,
    primary: pill,
    onPrimary: onPill,
    secondary: p.slate,
    onSecondary: p.surface,
    error: const Color(0xFFD6304A),
    onError: Colors.white,
    surface: p.surface,
    onSurface: p.ink,
    onSurfaceVariant: p.slate,
    outline: p.line,
    outlineVariant: p.line,
  );

  const tabular = [FontFeature.tabularFigures()];
  // Arabic screens lead with the Arabic faces; Latin words inside them (pack
  // names, "WhatsApp") fall back to the Latin ones, and the other way round.
  final textFont = arabic ? Fonts.arabicText : Fonts.text;
  final textFallback = [arabic ? Fonts.text : Fonts.arabicText];
  final text = TextTheme(
    titleLarge: arabic
        ? const TextStyle(
            fontFamily: Fonts.arabicDisplay,
            fontFamilyFallback: [Fonts.display],
            fontSize: 24,
            height: 1.3,
          )
        : TextStyle(
            fontFamily: Fonts.display,
            fontFamilyFallback: const [Fonts.arabicDisplay],
            fontSize: 24,
            fontWeight: FontWeight.w800,
            fontVariations: weight(800),
            letterSpacing: -0.6,
          ),
    titleMedium: TextStyle(
      fontFamily: textFont,
      fontFamilyFallback: textFallback,
      fontSize: 16,
      fontWeight: FontWeight.w700,
      fontVariations: weight(700),
    ),
    bodyLarge: TextStyle(
      fontFamily: textFont,
      fontFamilyFallback: textFallback,
      fontSize: 16,
      fontWeight: FontWeight.w500,
      fontVariations: weight(500),
      height: 1.4,
    ),
    bodyMedium: TextStyle(
      fontFamily: textFont,
      fontFamilyFallback: textFallback,
      fontSize: 15,
      fontWeight: FontWeight.w500,
      fontVariations: weight(500),
      height: 1.4,
    ),
    labelLarge: TextStyle(
      fontFamily: textFont,
      fontFamilyFallback: textFallback,
      fontSize: 16,
      fontWeight: FontWeight.w700,
      fontVariations: weight(700),
    ),
    bodySmall: TextStyle(
      fontFamily: textFont,
      fontFamilyFallback: textFallback,
      fontSize: 13,
      fontWeight: FontWeight.w600,
      fontVariations: weight(600),
      color: p.slate,
      fontFeatures: tabular,
    ),
  ).apply(bodyColor: p.ink, displayColor: p.ink);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: textFont,
    fontFamilyFallback: textFallback,
    textTheme: text,
    scaffoldBackgroundColor: p.page,
    extensions: [p],
    splashFactory: InkRipple.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: p.page,
      surfaceTintColor: Colors.transparent,
      foregroundColor: p.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: pill,
        foregroundColor: onPill,
        disabledBackgroundColor: p.line,
        disabledForegroundColor: p.slate,
        minimumSize: const Size(64, 58),
        padding: const EdgeInsets.symmetric(horizontal: Space.xl),
        shape: const StadiumBorder(),
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.ink,
        minimumSize: const Size(minTapTarget, minTapTarget),
        textStyle: text.labelLarge?.copyWith(fontSize: 15),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: p.line,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: Radii.sheet),
      titleTextStyle: text.titleLarge,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: Radii.control),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.page,
      border: const OutlineInputBorder(
        borderRadius: Radii.control,
        borderSide: BorderSide.none,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.ink,
      contentTextStyle: text.bodyMedium?.copyWith(color: p.page),
      shape: const RoundedRectangleBorder(borderRadius: Radii.control),
    ),
  );
}
