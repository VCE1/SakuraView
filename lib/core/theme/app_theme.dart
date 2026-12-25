import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

enum SakuraColorSeed {
  sakuraRose('樱花绯粉', Color(0xFFA55269)),
  oceanIndigo('蔚蓝深海', Color(0xFF406B9F)),
  violetDusk('暮色紫晶', Color(0xFF76549B)),
  mintEmerald('薄荷青翠', Color(0xFF297D73)),
  amberSunset('琥珀暖阳', Color(0xFFA9572C));

  final String label;
  final Color seedColor;
  const SakuraColorSeed(this.label, this.seedColor);
}

/// Keep image surrounds neutral, even when the user changes the accent.
class AppTheme {
  static ThemeData buildLightTheme(
          [SakuraColorSeed seed = SakuraColorSeed.sakuraRose]) =>
      _build(seed, Brightness.light);

  static ThemeData buildDarkTheme({
    SakuraColorSeed seed = SakuraColorSeed.sakuraRose,
    bool pureBlack = false,
  }) =>
      _build(seed, Brightness.dark, black: pureBlack);

  static ThemeData _build(SakuraColorSeed seed, Brightness brightness,
      {bool black = false}) {
    final dark = brightness == Brightness.dark;
    Color tone(int light, int night) => Color(dark ? night : light);
    final surface = black ? Colors.black : tone(0xFFFBFBFA, 0xFF191A1D);
    final raised = tone(0xFFFFFFFF, 0xFF25262A);
    final rule = tone(0xFFE3E3E1, 0xFF35363B);
    final ink = tone(0xFF232427, 0xFFE8E8E9);
    final muted = tone(0xFF626369, 0xFFB2B3B9);
    final base =
        ColorScheme.fromSeed(seedColor: seed.seedColor, brightness: brightness);
    final accent = seed == SakuraColorSeed.sakuraRose
        ? tone(0xFF99465E, 0xFFEAA6B8)
        : base.primary;
    final tint = Color.alphaBlend(accent.withAlpha(dark ? 35 : 24), surface);
    final cs = base.copyWith(
      surface: surface,
      onSurface: ink,
      onSurfaceVariant: muted,
      surfaceContainerLowest:
          black ? Colors.black : tone(0xFFFFFFFF, 0xFF121315),
      surfaceContainerLow:
          black ? const Color(0xFF0D0D0D) : tone(0xFFF3F3F2, 0xFF202125),
      surfaceContainer: raised,
      surfaceContainerHigh: tone(0xFFF0F0EF, 0xFF2B2C30),
      surfaceContainerHighest: tone(0xFFECECEB, 0xFF303136),
      surfaceTint: Colors.transparent,
      outlineVariant: rule,
      primary: accent,
      primaryContainer: tint,
      onPrimaryContainer: accent,
      secondaryContainer: tint,
      onSecondaryContainer: accent,
    );
    const shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(8)));
    final input = OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: rule));
    final desktop = switch (defaultTargetPlatform) {
      TargetPlatform.windows ||
      TargetPlatform.linux ||
      TargetPlatform.macOS =>
        true,
      _ => false,
    };

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: cs,
      scaffoldBackgroundColor: surface,
      cardColor: raised,
      fontFamily:
          defaultTargetPlatform == TargetPlatform.windows ? 'Segoe UI' : null,
      fontFamilyFallback: const [
        'Microsoft YaHei UI',
        'PingFang SC',
        'Noto Sans CJK SC'
      ],
      splashFactory: desktop ? NoSplash.splashFactory : InkRipple.splashFactory,
      hoverColor: ink.withAlpha(15),
      iconTheme: IconThemeData(color: muted, size: 21),
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle:
            TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: ink),
        shape: Border(bottom: BorderSide(color: rule, width: 0.7)),
      ),
      dividerTheme: DividerThemeData(color: rule, thickness: 0.8, space: 1),
      listTileTheme: ListTileThemeData(
        iconColor: muted,
        textColor: ink,
        selectedColor: accent,
        selectedTileColor: tint,
        titleTextStyle:
            TextStyle(fontSize: 14, color: ink, fontWeight: FontWeight.w500),
        subtitleTextStyle: TextStyle(fontSize: 12.5, color: muted, height: 1.5),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: shape.copyWith(side: BorderSide(color: rule)),
        color: raised,
        clipBehavior: Clip.antiAlias,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: raised,
        border: input,
        enabledBorder: input,
        focusedBorder:
            input.copyWith(borderSide: BorderSide(color: accent, width: 1.4)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        hintStyle: TextStyle(color: muted, fontSize: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
        shape: shape,
        elevation: 0,
      )),
      filledButtonTheme:
          FilledButtonThemeData(style: FilledButton.styleFrom(shape: shape)),
      outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
        shape: shape,
        side: BorderSide(color: cs.outlineVariant),
      )),
      textButtonTheme:
          TextButtonThemeData(style: TextButton.styleFrom(shape: shape)),
      segmentedButtonTheme: SegmentedButtonThemeData(
          style: SegmentedButton.styleFrom(
        shape: shape,
        side: BorderSide(color: rule),
      )),
      chipTheme: ChipThemeData(
        side: BorderSide(color: rule),
        shape: shape,
        selectedColor: tint,
        backgroundColor: raised,
        labelStyle: TextStyle(fontSize: 13, color: ink),
      ),
      iconButtonTheme:
          IconButtonThemeData(style: IconButton.styleFrom(shape: shape)),
      popupMenuTheme:
          PopupMenuThemeData(color: raised, elevation: 4, shape: shape),
      dialogTheme: DialogThemeData(
          backgroundColor: raised,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      drawerTheme: DrawerThemeData(
          backgroundColor: surface, shape: const RoundedRectangleBorder()),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: raised,
        modalBackgroundColor: raised,
        constraints: const BoxConstraints(maxWidth: 600),
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      ),
      snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating, shape: shape),
      tooltipTheme:
          const TooltipThemeData(waitDuration: Duration(milliseconds: 450)),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        elevation: 0,
        height: 62,
        indicatorColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: states.contains(WidgetState.selected) ? accent : muted,
            )),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              size: 22,
              color: states.contains(WidgetState.selected) ? accent : muted,
            )),
      ),
    );
  }

  static ThemeData get lightTheme => buildLightTheme();
  static ThemeData get darkTheme => buildDarkTheme();
  static ThemeData get pureBlackTheme => buildDarkTheme(pureBlack: true);
}
