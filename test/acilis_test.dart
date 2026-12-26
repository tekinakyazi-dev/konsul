import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:konsul/screens/login_screen.dart';
import 'package:konsul/theme.dart';
import 'package:konsul/widgets/scene.dart';

Widget app({required bool opening}) => MaterialApp(
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: buildTheme(Brightness.light),
      builder: (_, child) => SceneHost(opening: opening, child: child!),
      home: const LoginScreen(),
    );

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR'));

  // Uygulama geri tuşuyla kapanıp yeniden açılınca Android ilk karede ekranı 0x0 bildiriyor.
  for (final opening in [false, true]) {
    testWidgets('ilk karede ekran boyutu sıfırken de gökyüzü yerine oturur (açılış: $opening)', (t) async {
      addTearDown(t.view.reset);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size.zero;
      await t.pumpWidget(app(opening: opening));
      await t.pump(const Duration(milliseconds: 16));
      t.view.physicalSize = const Size(412, 915);
      for (var i = 0; i < 40; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      final header = t.getSize(find.byType(CustomScrollView));
      expect(header, const Size(412, 915));
      expect(t.getTopLeft(find.text('Kayıt ol')).dy, greaterThan(250));
      expect(find.text('Konsül'), findsOneWidget);
    });
  }

  testWidgets('açılış bir saniyeden kısa sürede biter', (t) async {
    addTearDown(t.view.reset);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(412, 915);
    await t.pumpWidget(app(opening: true));
    final before = find.byType(FadeTransition).evaluate().length;
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 95));
    }
    expect(find.byType(FadeTransition).evaluate().length, lessThan(before));
    await t.pump(const Duration(seconds: 8)); // ambulans geçişi bitsin
  });
}
