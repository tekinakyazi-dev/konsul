import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const brandSeed = Color(0xFF0B6E69); // petrol yeşili
const brandDeep = Color(0xFF064A47);

/// Uygulama genelinde tema modu (Sistem / Açık / Koyu), cihazda saklanır.
final themeMode = ValueNotifier<ThemeMode>(ThemeMode.system);

Future<void> loadThemeMode() async {
  try {
    final v = (await SharedPreferences.getInstance()).getString('theme_mode');
    themeMode.value = ThemeMode.values.firstWhere((m) => m.name == v, orElse: () => ThemeMode.system);
  } catch (_) {}
}

Future<void> saveThemeMode(ThemeMode m) async {
  themeMode.value = m;
  try {
    await (await SharedPreferences.getInstance()).setString('theme_mode', m.name);
  } catch (_) {}
}

ThemeData buildTheme(Brightness b) {
  final light = b == Brightness.light;
  final cs = ColorScheme.fromSeed(seedColor: brandSeed, brightness: b);
  final card = light ? Colors.white : cs.surfaceContainerHigh;
  final bg = light ? const Color(0xFFF2F6F5) : cs.surface;
  final radius = BorderRadius.circular(14);

  return ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    scaffoldBackgroundColor: bg,
    visualDensity: VisualDensity.standard,
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: cs.onSurface),
    ),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: cs.outlineVariant.withValues(alpha: light ? 0.45 : 0.25)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: light ? const Color(0xFFF4F7F7) : cs.surfaceContainerHighest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(
          borderRadius: radius, borderSide: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5))),
      focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: cs.primary, width: 2)),
      errorBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: cs.error)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48), shape: RoundedRectangleBorder(borderRadius: radius)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: cs.primary,
      foregroundColor: cs.onPrimary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      extendedTextStyle: const TextStyle(fontWeight: FontWeight.w700),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6)),
      labelStyle: const TextStyle(fontWeight: FontWeight.w600),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 70,
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: cs.primaryContainer,
      elevation: 0,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w500,
          )),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: card,
      indicatorColor: cs.primaryContainer,
      selectedLabelTextStyle: TextStyle(fontWeight: FontWeight.w800, color: cs.onSurface),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: card,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    listTileTheme: ListTileThemeData(shape: RoundedRectangleBorder(borderRadius: radius)),
    dividerTheme: DividerThemeData(color: cs.outlineVariant.withValues(alpha: 0.4), space: 1),
  );
}

/// Sayfa başlarındaki renkli degrade alan.
BoxDecoration headerDecoration(ColorScheme cs) => BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: cs.brightness == Brightness.light
            ? [brandSeed, brandDeep]
            : [const Color(0xFF0E5A56), const Color(0xFF07302E)],
      ),
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
    );

Color categoryColor(ColorScheme cs, String category) => switch (category) {
      'Cerrahi' => const Color(0xFFD9822B),
      'Destek' => const Color(0xFF6C63C7),
      _ => cs.primary,
    };
