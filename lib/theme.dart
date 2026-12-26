import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Konsül teması: "ışığı yanan hastane".
/// Renklerin anlamı sabittir:
///   petrol  = marka ve asıl işlem
///   lamp    = yanan pencere: girilmiş bölüm, bulunduğunuz sekme
///   yeşil   = aramak (başka hiçbir yerde kullanılmaz)
///   kırmızı = hata ve silme
const petrol = Color(0xFF086570);
const petrolDeep = Color(0xFF0A3440); // gece duvarı; açılış ekranının zemini
const petrolInk = Color(0xFF06303A); // menü ve başlık zemini
const lamp = Color(0xFFFFC95C);
const lampHot = Color(0xFFFFEFC2);
const lampInk = Color(0xFF2F2100);

/// Geniş, yuvarlak başlık yazısı.
const wide = 'KonsulWide';

/// Numaralar alt alta hizalansın diye eş genişlikli rakamlar.
const phoneFigures = [FontFeature.tabularFigures()];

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

extension KonsulColors on ColorScheme {
  bool get isLight => brightness == Brightness.light;

  /// Liste satırları ve panellerin zemini.
  Color get card => surfaceContainerLow;

  /// Seçili olmayan düğme parçaları.
  Color get soft => surfaceContainerHighest;

  /// Ara düğmesi (beyaz simgeyle).
  Color get call => isLight ? const Color(0xFF12803C) : const Color(0xFF178A44);

  /// "Tamam" anlamındaki yeşil yazı/simge.
  Color get good => isLight ? const Color(0xFF12803C) : const Color(0xFF5FD48A);

  /// Sabitlenen bölümün yıldızı.
  Color get star => isLight ? const Color(0xFFE09A00) : lamp;
}

/// Etiketi kutunun içinde kalan, dolgulu ve yuvarlak alan çerçevesi.
class SoftBorder extends OutlineInputBorder {
  const SoftBorder({super.borderSide = BorderSide.none, super.borderRadius = const BorderRadius.all(Radius.circular(16))});

  @override
  bool get isOutline => false;

  @override
  SoftBorder copyWith({BorderSide? borderSide, BorderRadius? borderRadius, double? gapPadding}) =>
      SoftBorder(borderSide: borderSide ?? this.borderSide, borderRadius: borderRadius ?? this.borderRadius);

  @override
  SoftBorder scale(double t) => SoftBorder(borderSide: borderSide.scale(t), borderRadius: borderRadius * t);

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a is OutlineInputBorder ? _mix(a, this, t) : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => b is OutlineInputBorder ? _mix(this, b, t) : super.lerpTo(b, t);

  static SoftBorder _mix(OutlineInputBorder a, OutlineInputBorder b, double t) => SoftBorder(
      borderSide: BorderSide.lerp(a.borderSide, b.borderSide, t),
      borderRadius: BorderRadius.lerp(a.borderRadius, b.borderRadius, t)!);

  /// Etiket çerçevenin üstünde değil içinde durduğu için çerçevede boşluk bırakılmaz.
  @override
  void paint(Canvas canvas, Rect rect,
          {double? gapStart, double gapExtent = 0, double gapPercentage = 0, TextDirection? textDirection}) =>
      super.paint(canvas, rect, textDirection: textDirection);
}

ThemeData buildTheme(Brightness b) {
  final light = b == Brightness.light;
  final cs = ColorScheme.fromSeed(
    seedColor: petrol,
    brightness: b,
    dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
  ).copyWith(
    primary: light ? petrol : const Color(0xFF86D9DE),
    onPrimary: light ? Colors.white : const Color(0xFF00343B),
    primaryContainer: light ? const Color(0xFFCFE9EA) : const Color(0xFF17434B),
    onPrimaryContainer: light ? const Color(0xFF063E46) : const Color(0xFFC5F0F2),
    secondaryContainer: light ? const Color(0xFFCFE9EA) : const Color(0xFF17434B),
    onSecondaryContainer: light ? const Color(0xFF063E46) : const Color(0xFFC5F0F2),
    surface: light ? const Color(0xFFEAF1F1) : const Color(0xFF07161A),
    onSurface: light ? const Color(0xFF06262D) : const Color(0xFFE6F1F1),
    onSurfaceVariant: light ? const Color(0xFF48626A) : const Color(0xFF9DB6BA),
    surfaceContainerLowest: light ? Colors.white : const Color(0xFF0B1D22),
    surfaceContainerLow: light ? Colors.white : const Color(0xFF10242A),
    surfaceContainer: light ? const Color(0xFFF6FAFA) : const Color(0xFF142A31),
    surfaceContainerHigh: light ? Colors.white : const Color(0xFF142A31),
    surfaceContainerHighest: light ? const Color(0xFFD9E6E7) : const Color(0xFF17313A),
    outlineVariant: light ? const Color(0xFFC6D6D8) : const Color(0xFF26424A),
    error: light ? const Color(0xFFB8322A) : const Color(0xFFFFB4AB),
  );
  final radius = BorderRadius.circular(16);

  final base = ThemeData(useMaterial3: true, colorScheme: cs, brightness: b, fontFamily: 'KonsulText');
  TextStyle? w(TextStyle? s, double size) => s?.copyWith(
      fontFamily: wide, fontWeight: FontWeight.w700, fontSize: size, height: 1.2, letterSpacing: -0.2, color: cs.onSurface);
  final text = base.textTheme.copyWith(
    displaySmall: w(base.textTheme.displaySmall, 38),
    headlineMedium: w(base.textTheme.headlineMedium, 28),
    headlineSmall: w(base.textTheme.headlineSmall, 24),
    titleLarge: w(base.textTheme.titleLarge, 21),
    titleMedium: w(base.textTheme.titleMedium, 18),
  );

  return base.copyWith(
    textTheme: text,
    scaffoldBackgroundColor: cs.surface,
    splashFactory: InkSparkle.splashFactory,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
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
      titleTextStyle: text.titleLarge,
    ),
    cardTheme: CardThemeData(
      color: cs.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: light ? const Color(0xFFEAF2F2) : const Color(0xFF17313A),
      contentPadding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
      labelStyle: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w500),
      floatingLabelStyle: TextStyle(color: cs.primary, fontWeight: FontWeight.w700),
      border: const SoftBorder(),
      enabledBorder: const SoftBorder(),
      focusedBorder: SoftBorder(borderSide: BorderSide(color: cs.primary, width: 2)),
      errorBorder: SoftBorder(borderSide: BorderSide(color: cs.error, width: 1.5)),
      focusedErrorBorder: SoftBorder(borderSide: BorderSide(color: cs.error, width: 2)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        side: BorderSide(color: cs.outlineVariant, width: 1.5),
        textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 48),
        textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      side: BorderSide.none,
      backgroundColor: cs.soft,
      selectedColor: cs.primary,
      labelStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w600, color: cs.onSurface),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: cs.onSurface,
      unselectedLabelColor: cs.onSurfaceVariant,
      indicatorColor: cs.primary,
      dividerColor: cs.outlineVariant,
      labelStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 15),
      unselectedLabelStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 15),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: cs.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: text.titleLarge,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: light ? petrolInk : const Color(0xFFD7E9EA),
      contentTextStyle: TextStyle(
          fontFamily: 'KonsulText', fontSize: 15, fontWeight: FontWeight.w600, color: light ? Colors.white : petrolInk),
      actionTextColor: light ? lamp : petrol,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    listTileTheme: ListTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: radius),
      titleTextStyle: text.bodyLarge?.copyWith(fontWeight: FontWeight.w700, color: cs.onSurface),
      subtitleTextStyle: text.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
    ),
    dividerTheme: DividerThemeData(color: cs.outlineVariant.withValues(alpha: 0.6), space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: cs.primary),
  );
}

/// Pano grafiklerindeki kategori renkleri (renk körlüğü ve kontrast testinden geçmiş; açık/koyu ayrı).
Color categoryColor(ColorScheme cs, String category) {
  final light = cs.brightness == Brightness.light;
  return switch (category) {
    'Cerrahi' => light ? const Color(0xFFC96A12) : const Color(0xFFD9822B),
    'Destek' => light ? const Color(0xFF6C5CE0) : const Color(0xFF8E7DF5),
    _ => light ? const Color(0xFF008A7E) : const Color(0xFF14A99B),
  };
}
