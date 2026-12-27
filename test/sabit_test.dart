import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:konsul/data/models.dart';
import 'package:konsul/data/repo.dart';
import 'package:konsul/screens/department_screen.dart';
import 'package:konsul/theme.dart';
import 'package:konsul/util.dart';
import 'package:konsul/widgets/scene.dart';

import '../tool/demo_data.dart';

Consultant person(DateTime d, {String phone = ''}) => Consultant(
    departmentId: dep('Hematoloji').id,
    name: 'Defne Yalçın',
    title: 'Uzm. Dr.',
    phone: phone,
    extension: '',
    shiftDate: d,
    shiftType: 'Gündüz',
    note: '');

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR'));
  final sat = DateTime(2026, 12, 26); // cumartesi
  setUp(() => clock = () => DateTime(2026, 12, 26, 14));
  tearDown(() => clock = DateTime.now);

  test('günler: hafta sonu atlanır ama başlangıç günü hep girilir', () {
    final d = pinDates(sat, DateTime(2027, 1, 4), weekends: false).map(ymd).toList();
    expect(d, ['2026-12-26', '2026-12-28', '2026-12-29', '2026-12-30', '2026-12-31', '2027-01-01', '2027-01-04']);
    expect(pinDates(sat, DateTime(2027, 1, 25), weekends: true).length, 31);
  });

  test('zaten girili günler ikinci kez yazılmaz, seri araya boşluk girince biter', () async {
    final repo = DemoRepo();
    expect(await repo.pinConsultant(person(sat), DateTime(2027, 1, 4), weekends: false), 7);
    expect(await repo.pinConsultant(person(sat), DateTime(2027, 1, 8), weekends: false), 4);
    await repo.insertMany([person(DateTime(2027, 3, 1))]);
    final first = (await repo.laterRows(person(sat), sat)).first;
    expect((await repo.seriesOf(first)).length, 11);
  });

  test('geçmişte tek işlemin günleri tek satır olur', () {
    final at = DateTime(2026, 12, 26, 10);
    HistoryEntry h(int i, String name, DateTime t) =>
        HistoryEntry(id: i, action: 'INSERT', at: t, newRow: {'name': name, 'shift_date': '2026-12-2$i'});
    final g = groupHistory([h(1, 'A', at), h(2, 'A', at), h(3, 'B', at), h(4, 'A', at.add(const Duration(hours: 1)))]);
    expect(g.map((e) => e.length), [2, 1, 1]);
  });

  testWidgets('telefonsuz kişi 1 ay sabitlenir, toplu düzeltilir, bitirilir, geri alınır', (t) async {
    final repo = Repo.instance = DemoRepo();
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(412, 1500);
    addTearDown(t.view.reset);
    Future<void> settle() async {
      for (var i = 0; i < 14; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<List<Consultant>> rows() => repo.laterRows(person(sat), sat);
    await t.pumpWidget(MaterialApp(
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: buildTheme(Brightness.light),
      builder: (_, child) => SceneHost(opening: false, child: child!),
      home: DepartmentScreen(dep: dep('Hematoloji'), initialDate: sat),
    ));
    await settle();
    await t.tap(find.text('Konsültan ekle'));
    await settle();
    await t.enterText(find.widgetWithText(TextFormField, 'Ad soyad'), 'Defne Yalçın');
    await t.tap(find.text('Gündüz'));
    await t.tap(find.text('Sabit konsültan'));
    await settle();
    await t.tap(find.text('Kaydet'));
    await settle();
    final n = (await rows()).length;
    expect(n, pinDates(sat, DateTime(2027, 1, 25), weekends: false).length);
    expect((await rows()).every((c) => c.phone.isEmpty), isTrue);
    expect(find.text('25 Ocak gününe kadar sabit'), findsOneWidget);

    await t.tap(find.textContaining('Defne Yalçın', findRichText: true).first);
    await settle();
    await t.enterText(find.widgetWithText(TextFormField, 'Telefon (isteğe bağlı)'), '05000000001');
    await t.tap(find.text('Kaydet'));
    await settle();
    expect((await rows()).where((c) => c.phone == '05000000001').length, n);

    await t.tap(find.byIcon(Icons.delete_rounded));
    await settle();
    await t.tap(find.text('Bu ve sonraki ${n - 1} günden sil'));
    await settle();
    expect(await rows(), isEmpty);
    await t.tap(find.text('Geri al'));
    await settle();
    expect((await rows()).length, n);
    await t.pump(const Duration(seconds: 10));
  });
}
