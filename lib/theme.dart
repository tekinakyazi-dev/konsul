import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Konsül tema v2
/// Renk: derin petrol yeşili zemin + nane vurgusu; kategori renkleri renk körlüğü
/// testinden geçmiş üçlü (Dahili turkuaz, Cerrahi turuncu, Destek mor).
/// Yazı: Plus Jakarta Sans (yuvarlak, modern, Türkçe karakterleri tam).
const brandSeed = Color(0xFF0B6E69);
const brandDeep = Color(0xFF053F3C);
const brandMint = Color(0xFF5EEAD4);
const callGreen = Color(0xFF16A34A);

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
  final cs = ColorScheme.fromSeed(
    seedColor: brandSeed,
    brightness: b,
    dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
  ).copyWith(
    surface: light ? const Color(0xFFF3F7F6) : const Color(0xFF0E1615),
    surfaceContainerLowest: light ? Colors.white : const Color(0xFF121B1A),
    surfaceContainerLow: light ? Colors.white : const Color(0xFF162120),
    surfaceContainer: light ? const Color(0xFFF7FAF9) : const Color(0xFF1B2524),
    surfaceContainerHigh: light ? Colors.white : const Color(0xFF1B2524),
    surfaceContainerHighest: light ? const Color(0xFFE9F0EE) : const Color(0xFF26312F),
    primaryContainer: light ? const Color(0xFFCDF3EC) : const Color(0xFF134B47),
    onPrimaryContainer: light ? const Color(0xFF053F3C) : const Color(0xFFB8F3EA),
  );
  final card = cs.surfaceContainerHigh;
  final radius = BorderRadius.circular(16);

  final base = ThemeData(useMaterial3: true, colorScheme: cs, brightness: b, fontFamily: 'PlusJakartaSans');
  final text = base.textTheme;

  return base.copyWith(
    textTheme: text,
    scaffoldBackgroundColor: cs.surface,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.fuchsia: FadeForwardsPageTransitionsBuilder(),
    }),
    appBarTheme: AppBarTheme(
      backgroundColor: cs.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: cs.onSurface),
    ),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shadowColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: cs.outlineVariant.withValues(alpha: light ? 0.35 : 0.18)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: cs.surfaceContainerHighest.withValues(alpha: light ? 0.55 : 0.8),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: cs.primary, width: 2)),
      errorBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: cs.error)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 52),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w800, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 50),
        shape: RoundedRectangleBorder(borderRadius: radius),
        side: BorderSide(color: cs.outlineVariant),
        textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: cs.primary,
        selectedForegroundColor: cs.onPrimary,
        side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6)),
        textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: cs.primary,
      foregroundColor: cs.onPrimary,
      elevation: 2,
      highlightElevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      extendedTextStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w800),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5)),
      backgroundColor: card,
      selectedColor: cs.primary,
      secondarySelectedColor: cs.primary,
      checkmarkColor: cs.onPrimary,
      labelStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      secondaryLabelStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700, color: cs.onPrimary),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: cs.primaryContainer,
      indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 0,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? cs.onPrimaryContainer : cs.onSurfaceVariant,
          )),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => text.labelMedium?.copyWith(
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
          )),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: card,
      indicatorColor: cs.primaryContainer,
      indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      selectedIconTheme: IconThemeData(color: cs.onPrimaryContainer),
      unselectedIconTheme: IconThemeData(color: cs.onSurfaceVariant),
      selectedLabelTextStyle: text.labelMedium?.copyWith(fontWeight: FontWeight.w800, color: cs.onSurface),
      unselectedLabelTextStyle: text.labelMedium?.copyWith(fontWeight: FontWeight.w600, color: cs.onSurfaceVariant),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: card,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    listTileTheme: ListTileThemeData(shape: RoundedRectangleBorder(borderRadius: radius)),
    dividerTheme: DividerThemeData(color: cs.outlineVariant.withValues(alpha: 0.35), space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: cs.primary),
  );
}

/// Sayfa başlarındaki degrade alan.
BoxDecoration headerDecoration(ColorScheme cs) => BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: cs.brightness == Brightness.light
            ? const [Color(0xFF0E7C75), brandSeed, brandDeep]
            : const [Color(0xFF0F5652), Color(0xFF0A3B38), Color(0xFF06211F)],
        stops: const [0, 0.45, 1],
      ),
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
    );

/// Kategori renkleri (renk körlüğü ve kontrast testinden geçmiş; açık/koyu ayrı).
Color categoryColor(ColorScheme cs, String category) {
  final light = cs.brightness == Brightness.light;
  return switch (category) {
    'Cerrahi' => light ? const Color(0xFFC96A12) : const Color(0xFFD9822B),
    'Destek' => light ? const Color(0xFF6C5CE0) : const Color(0xFF8E7DF5),
    _ => light ? const Color(0xFF008A7E) : const Color(0xFF14A99B),
  };
}

/// Kişiye özel, isimden türeyen sabit avatar rengi.
const _personHues = [
  Color(0xFF0EA5A4), Color(0xFF6366F1), Color(0xFFF59E0B), Color(0xFFEC4899),
  Color(0xFF10B981), Color(0xFF3B82F6), Color(0xFFEF6C3C), Color(0xFF8B5CF6),
];

Color personColor(String name) {
  var h = 0;
  for (final c in name.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return _personHues[h % _personHues.length];
}
