// ignore_for_file: invalid_use_of_visible_for_testing_member
// Ekran görüntüsü üretir (uydurma verilerle):
//   flutter test tool/ekran_test.dart --update-goldens
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:konsul/data/favorites.dart';
import 'package:konsul/data/models.dart';
import 'package:konsul/data/repo.dart';
import 'package:konsul/screens/department_screen.dart';
import 'package:konsul/screens/history_screen.dart';
import 'package:konsul/screens/login_screen.dart';
import 'package:konsul/screens/shell.dart';
import 'package:konsul/theme.dart';
import 'package:konsul/util.dart';
import 'package:konsul/widgets/scene.dart';
import 'package:shared_preferences/shared_preferences.dart';

Department d(String id, String name, String cat, [String? parent]) =>
    Department(id: id, name: name, category: cat, sort: 1, parentId: parent);

final deps = [
  d('kar', 'Kardiyoloji', 'Dahili'),
  d('noro', 'Nöroloji', 'Dahili'),
  d('dah', 'İç Hastalıkları', 'Dahili'),
  d('gas', 'Gastroenteroloji', 'Dahili', 'dah'),
  d('nef', 'Nefroloji', 'Dahili', 'dah'),
  d('coc', 'Çocuk Sağlığı ve Hastalıkları', 'Dahili'),
  d('cka', 'Çocuk Kardiyolojisi', 'Dahili', 'coc'),
  d('enf', 'Enfeksiyon Hastalıkları ve Klinik Mikrobiyoloji', 'Dahili'),
  d('gog', 'Göğüs Hastalıkları', 'Dahili'),
  d('psi', 'Ruh Sağlığı ve Hastalıkları', 'Dahili'),
  d('gen', 'Genel Cerrahi', 'Cerrahi'),
  d('ort', 'Ortopedi ve Travmatoloji', 'Cerrahi'),
  d('bey', 'Beyin ve Sinir Cerrahisi', 'Cerrahi'),
  d('uro', 'Üroloji', 'Cerrahi'),
  d('kbb', 'Kulak Burun Boğaz', 'Cerrahi'),
  d('rad', 'Radyoloji', 'Destek'),
  d('bio', 'Tıbbi Biyokimya', 'Destek'),
];

Consultant k(String dep, String title, String name, String phone, String shift,
        {String ext = '', String note = '', int ago = 0}) =>
    Consultant(
      id: '$dep$name$ago',
      departmentId: dep,
      name: name,
      title: title,
      phone: phone,
      extension: ext,
      shiftDate: currentShiftDate().subtract(Duration(days: ago)),
      shiftType: shift,
      note: note,
      updatedBy: 'Asistan Dr. Deneme Kişi',
      updatedAt: DateTime(2026, 12, 24, 8, 12),
    );

final cons = [
  k('kar', 'Asistan Dr.', 'Örnek Yılmaz', '05000000001', '24 Saat', ext: '4412'),
  k('kar', 'Dr. Öğr. Üyesi', 'Deneme Karaca', '0500 000 00 02', 'İcap'),
  k('noro', 'Uzm. Dr.', 'Test Aydın', '05000000003', '24 Saat', note: 'Önce servisi arayın'),
  k('gas', 'Asistan Dr.', 'Örnek Şahin', '05000000004', 'Gece'),
  k('cka', 'Doç. Dr.', 'Deneme Uzunsoyadlıoğlu', '05000000005', 'İcap'),
  k('enf', 'Asistan Dr.', 'Test Koç', '05000000006', 'Mesai Dışı', ext: '4090'),
  k('gen', 'Asistan Dr.', 'Örnek Demir', '05000000007', '24 Saat'),
  k('ort', 'Asistan Dr.', 'Deneme Çelik', '', 'Gündüz', ext: '4551'),
  k('rad', 'Uzm. Dr.', 'Test Arslan', '05000000008', '24 Saat'),
];

class FakeRepo extends Repo {
  FakeRepo({this.loading = false, this.offline = false});
  final bool loading;
  final bool offline;
  @override
  Stream<List<Department>> departments() => Stream.value(deps);
  @override
  Stream<List<Consultant>> consultantsForDate(DateTime date, {ValueChanged<DateTime?>? onStale}) {
    if (loading) return StreamController<List<Consultant>>().stream;
    if (offline) Timer(const Duration(milliseconds: 200), () => onStale?.call(DateTime(2026, 12, 24, 8, 12)));
    return Stream.value(cons);
  }
  @override
  Future<List<Consultant>> consultantsBetween(DateTime from, DateTime to) async => [
        for (var i = 0; i < 14; i++)
          for (final c in cons.take(4 + (i * 5) % 6)) k(c.departmentId, c.title, c.name, c.phone, c.shiftType, ago: i),
      ];
  @override
  Future<List<Consultant>> recentConsultants(String departmentId) async => [
        for (final c in cons.where((c) => c.departmentId == departmentId)) c,
        k(departmentId, 'Uzm. Dr.', 'Deneme Yıldız', '05000000021', 'İcap', ago: 1),
        k(departmentId, 'Asistan Dr.', 'Örnek Çakır', '05000000022', '24 Saat', ago: 2),
      ];
  @override
  Stream<List<Profile>> allProfiles() => Stream.value([me]);
  @override
  Future<List<HistoryEntry>> history({int limit = 200}) async => [
        for (final (i, a) in ['UPDATE', 'INSERT', 'DELETE', 'INSERT'].indexed)
          HistoryEntry(
            id: i,
            action: a,
            at: DateTime(2026, 12, 24, 8, 12 - i),
            oldRow: a == 'INSERT' ? null : {...cons[i].toMap(), 'updated_by': 'Asistan Dr. Deneme Kişi'},
            newRow: a == 'DELETE'
                ? null
                : {...cons[i].toMap(), 'phone': '05000000099', 'updated_by': 'Asistan Dr. Deneme Kişi'},
          ),
      ];
}

final me = Profile(
    id: 'u', email: 'deneme@example.com', fullName: 'Deneme Kişi', title: 'Asistan Dr.', department: 'Acil Tıp',
    phone: '05000000000', status: 'approved', isAdmin: true);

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
      Set<String> favs = const {'kar', 'uro'},
      int hour = 14,
      Future<void> Function(WidgetTester)? act}) {
    testWidgets(name, (t) async {
      clock = () => DateTime(2026, 12, 26, hour, 30);
      Repo.instance = FakeRepo(loading: loading, offline: offline);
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
            child: SceneHost(opening: false, child: child!)),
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
    });
  }

  Future<void> tab(WidgetTester t, String s) => t.tap(find.text(s).last);

  final today = DateTime(2026, 12, 26);
  Finder rich(String s) => find.textContaining(s, findRichText: true).first;

  shot('01-guncel', Shell(me: me));
  shot('02-guncel-koyu', Shell(me: me), dark: true, hour: 22);
  shot('03-guncel-buyuk-yazi', Shell(me: me), scale: 2);
  shot('04-iletisim', Shell(me: me), hour: 18, act: (t) => t.tap(rich('Örnek Yılmaz')));
  shot('05-giris', Shell(me: me), hour: 18, act: (t) => tab(t, 'Giriş'));
  shot('06-pano', Shell(me: me), act: (t) => tab(t, 'Pano'));
  shot('07-profil', Shell(me: me), hour: 6, act: (t) => tab(t, 'Profil'));
  shot('08-bolum', DepartmentScreen(dep: deps.first, initialDate: today));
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
  shot('19-baglanti-yok-bolum', DepartmentScreen(dep: deps.first, initialDate: today), offline: true);
  shot('20-form', Shell(me: me), hour: 18, act: (t) async {
    await tab(t, 'Giriş');
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    await t.tap(rich('Sıradaki eksik'));
  });
  shot('21-kaydirilmis', Shell(me: me), act: (t) => t.drag(find.byType(CustomScrollView).first, const Offset(0, -420)));
  shot('22-yarin', Shell(me: me), act: (t) => t.tap(find.byIcon(Icons.chevron_right_rounded).first));
  shot('23-bolum-koyu-bos', DepartmentScreen(dep: deps[13], initialDate: today), dark: true, hour: 22);
}
