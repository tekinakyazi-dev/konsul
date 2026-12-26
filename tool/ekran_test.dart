// ignore_for_file: invalid_use_of_visible_for_testing_member
// Ekran görüntüsü üretir (uydurma verilerle):
//   flutter test tool/ekran_test.dart --update-goldens
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:konsul/data/favorites.dart';
import 'package:konsul/data/repo.dart';
import 'package:konsul/screens/admin_screen.dart';
import 'package:konsul/screens/department_screen.dart';
import 'package:konsul/screens/history_screen.dart';
import 'package:konsul/screens/import_screen.dart';
import 'package:konsul/screens/invite_screen.dart';
import 'package:konsul/screens/login_screen.dart';
import 'package:konsul/screens/shell.dart';
import 'package:konsul/theme.dart';
import 'package:konsul/util.dart';
import 'package:konsul/widgets/scene.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'demo_data.dart';

Future<void> loadFonts() async {
  final manifest = json.decode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final f in manifest) {
    final l = FontLoader(f['family'] as String);
    for (final a in f['fonts'] as List) {
      l.addFont(rootBundle.load(a['asset'] as String));
    }
    await l.load();
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('tr_TR');
    await loadFonts();
  });

  void shot(String name, Widget page,
      {bool dark = false,
      double scale = 1,
      Size size = const Size(412, 915),
      bool loading = false,
      bool offline = false,
      bool opening = false,
      Set<String> favs = const {'Kardiyoloji', 'Göz Hastalıkları'},
      int hour = 14,
      Future<void> Function(WidgetTester)? act}) {
    testWidgets(name, (t) async {
      debugDisableShadows = false;
      addTearDown(() => debugDisableShadows = true);
      clock = () => DateTime(2026, 12, 26, hour, 30);
      Repo.instance = DemoRepo(loading: loading, offline: offline);
      favorites.value = favs;
      t.view.devicePixelRatio = 2;
      t.view.physicalSize = size * 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('tr', 'TR'),
        supportedLocales: const [Locale('tr', 'TR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: buildTheme(dark ? Brightness.dark : Brightness.light),
        builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(
                textScaler: TextScaler.linear(scale), padding: EdgeInsets.only(top: size.width < 900 ? 28 : 0)),
            child: SceneHost(opening: opening, child: child!)),
        home: page,
      ));
      Future<void> settle() async {
        for (var i = 0; i < 12; i++) {
          await t.pump(const Duration(milliseconds: 120));
        }
      }

      await settle();
      if (act != null) {
        await act(t);
        await settle();
      }
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('../ekran/$name.png'));
      debugDisableShadows = true;
    });
  }

  Future<void> tab(WidgetTester t, String s) => t.tap(find.text(s).last);

  final today = DateTime(2026, 12, 26);
  Finder rich(String s) => find.textContaining(s, findRichText: true).first;

  shot('01-guncel', Shell(me: me));
  shot('02-guncel-koyu', Shell(me: me), dark: true, hour: 22);
  shot('03-guncel-buyuk-yazi', Shell(me: me), scale: 2);
  shot('04-iletisim', Shell(me: me), hour: 18, act: (t) => t.tap(rich('Elif Kaya')));
  shot('05-giris', Shell(me: me), hour: 18, act: (t) => tab(t, 'Giriş'));
  shot('06-pano', Shell(me: me), act: (t) => tab(t, 'Pano'));
  shot('07-profil', Shell(me: me), hour: 6, act: (t) => tab(t, 'Profil'));
  shot('08-bolum', Shell(me: me), act: (t) async {
    await tab(t, 'Giriş');
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    await t.drag(find.byType(CustomScrollView).last, const Offset(0, -900));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Kardiyoloji').last);
  });
  shot('09-uye-girisi', const LoginScreen(), hour: 20);
  shot('10-yukleniyor', Shell(me: me), loading: true, hour: 10);
  shot('11-genis-ekran', Shell(me: me), size: const Size(1280, 800));
  shot('12-gecmis', const HistoryScreen());
  shot('13-giris-koyu', Shell(me: me), dark: true, hour: 3, act: (t) => tab(t, 'Giriş'));
  shot('14-pano-alt', Shell(me: me), size: const Size(412, 1900), act: (t) => tab(t, 'Pano'));
  shot('15-guncel-uzun', Shell(me: me), size: const Size(412, 1900));
  shot('16-baglanti-yok', Shell(me: me), offline: true);
  shot('17-baglanti-yok-giris', Shell(me: me), offline: true, dark: true, act: (t) => tab(t, 'Giriş'));
  shot('18-baglanti-yok-buyuk', Shell(me: me), offline: true, scale: 2);
  shot('19-baglanti-yok-bolum', DepartmentScreen(dep: dep('Kardiyoloji'), initialDate: today), offline: true);
  shot('20-form', Shell(me: me), hour: 18, act: (t) async {
    await tab(t, 'Giriş');
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    await t.tap(rich('Sıradaki eksik'));
  });
  // Sunucu cevap vermezken: pencereler nöbetleşe yanar
  shot('24-acilis-bekleme', const Scaffold(), opening: true, hour: 23);
  shot('25-kayit', const LoginScreen(), size: const Size(412, 1100), act: (t) => t.tap(find.text('Kayıt ol')));
  shot('26-davet', const InviteScreen());
  shot('27-uyeler', AdminScreen(me: me));
  shot('28-excel', ImportScreen(departments: deps));
  shot('21-kaydirilmis', Shell(me: me), act: (t) => t.drag(find.byType(CustomScrollView).first, const Offset(0, -420)));
  shot('22-yarin', Shell(me: me), act: (t) => t.tap(find.byIcon(Icons.chevron_right_rounded).first));
  shot('23-bolum-koyu-bos', DepartmentScreen(dep: dep('Enfeksiyon Hast'), initialDate: today.add(const Duration(days: 1))), dark: true, hour: 22);
}
