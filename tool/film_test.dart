// ignore_for_file: invalid_use_of_visible_for_testing_member
// Açılışı ve geçişleri kare kare çizer (uydurma verilerle); .github/workflows/onizleme.yml videoya çevirir.
//   flutter test tool/film_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:konsul/data/favorites.dart';
import 'package:konsul/data/repo.dart';
import 'package:konsul/main.dart';
import 'package:konsul/screens/shell.dart';
import 'package:konsul/util.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'demo_data.dart';
import 'ekran_test.dart' show loadFonts;

void main() {
  testWidgets('film', (t) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('tr_TR');
    await loadFonts();
    debugDisableShadows = false;
    final out = Directory('ekran/kare')..createSync(recursive: true);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (_) async => null);

    clock = () => DateTime(2026, 12, 26, 17, 42);
    Repo.instance = DemoRepo(delay: const Duration(milliseconds: 500));
    favorites.value = {'Kardiyoloji'};
    const size = Size(412, 915);
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = size * 2;
    t.view.padding = const FakeViewPadding(top: 56);
    t.view.viewPadding = const FakeViewPadding(top: 56);
    addTearDown(t.view.reset);

    final boundary = GlobalKey();
    final finger = ValueNotifier<(Offset, double)?>(null);
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: boundary,
        child: Stack(children: [
          KonsulApp(home: Shell(me: me)),
          Positioned.fill(
            child: IgnorePointer(
              child: ValueListenableBuilder(
                valueListenable: finger,
                builder: (_, f, _) => CustomPaint(painter: _Finger(f)),
              ),
            ),
          ),
        ]),
      ),
    ));

    var n = 0;
    Future<void> frame() async {
      final b = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final img = await b.toImage(pixelRatio: 1.75);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        File('${out.path}/${(n++).toString().padLeft(5, '0')}.png').writeAsBytesSync(d!.buffer.asUint8List());
        img.dispose();
      });
    }

    Future<void> run(int ms) async {
      for (var i = 0; i < (ms / 33.333).round(); i++) {
        await t.pump(const Duration(microseconds: 33333));
        await frame();
      }
    }

    Future<void> tap(Finder f, {int then = 900}) async {
      final at = t.getCenter(f);
      for (var i = 1; i <= 5; i++) {
        finger.value = (at, i / 5);
        await run(33);
      }
      final g = await t.startGesture(at);
      await run(100);
      await g.up();
      for (var i = 4; i >= 0; i--) {
        finger.value = i == 0 ? null : (at, i / 5);
        await run(33);
      }
      await run(then);
    }

    Finder rich(String s) => find.textContaining(s, findRichText: true).first;
    Finder tab(String s) => find.text(s).last;

    await frame();
    await run(3000); // açılış
    await tap(find.byIcon(Icons.chevron_right_rounded).first, then: 1500); // yarın
    await tap(find.text('Bugüne dön'), then: 1500);
    await tap(rich('Murat Karaca'), then: 1600); // iletişim tepsisi
    await t.tapAt(const Offset(200, 60));
    await run(700);
    await tap(tab('Giriş'), then: 1500);
    await tap(rich('Sıradaki eksik'), then: 1300);
    await tap(find.text('Arda Çakır'), then: 700); // tek dokunuşla dolar
    await tap(find.text('Kaydet ve sıradaki bölüme geç'), then: 2200);
    await t.tapAt(const Offset(200, 60));
    await run(1900); // pencere yanar
    await tap(tab('Pano'), then: 1900);
    await tap(tab('Profil'), then: 1300);
    await tap(find.text('Koyu'), then: 1300);
    await tap(tab('Güncel'), then: 1800);

    debugDisableShadows = true;
    clock = DateTime.now;
  }, timeout: const Timeout(Duration(minutes: 25)));
}

class _Finger extends CustomPainter {
  _Finger(this.f);
  final (Offset, double)? f;
  @override
  void paint(Canvas c, Size s) {
    if (f == null) return;
    final (o, v) = f!;
    c.drawCircle(o, 30 - 8 * v, Paint()..color = Colors.black.withValues(alpha: 0.16 * v));
    c.drawCircle(o, 24 - 6 * v, Paint()..color = Colors.white.withValues(alpha: 0.75 * v));
  }

  @override
  bool shouldRepaint(_Finger o) => o.f != f;
}
