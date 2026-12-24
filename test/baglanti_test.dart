import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:konsul/data/repo.dart';

void main() {
  late StreamController<int> rt;
  late List<DateTime?> stale;
  late List<int> got;
  late List<Object> errors;
  late Future<int> Function() fetch;
  late StreamSubscription<int> sub;

  void start({bool verify = true}) {
    rt = StreamController<int>.broadcast();
    stale = [];
    got = [];
    errors = [];
    sub = liveStream<int>(() => rt.stream, () => fetch(), onStale: stale.add, verify: verify)
        .listen(got.add, onError: errors.add);
  }

  testWidgets('sessiz kopma bir dakikada bildirilir, bağlantı gelince uyarı kalkar', (t) async {
    fetch = () async => throw Exception('ağ yok');
    start();
    rt.add(1);
    await t.pump();
    expect(stale, isEmpty);
    await t.pump(const Duration(seconds: 61));
    expect(stale.single, isNotNull);
    expect(got, [1]); // eski veri ekranda kalır
    expect(errors, isEmpty);
    fetch = () async => 2;
    await t.pump(const Duration(seconds: 16));
    expect(stale.last, isNull);
    expect(got, [1, 2]);
    unawaited(sub.cancel());
  });

  testWidgets('canlı bağlantı kopunca sunucuya ulaşılıyorsa uyarı çıkmaz', (t) async {
    fetch = () async => 5;
    start();
    rt.add(1);
    await t.pump();
    rt.addError(Exception('websocket'));
    await t.pump(const Duration(seconds: 1));
    expect(stale, isEmpty);
    expect(got, [1, 5]);
    unawaited(sub.cancel());
  });

  testWidgets('cevap vermeyen sunucu da kopma sayılır', (t) async {
    fetch = () => Completer<int>().future;
    start();
    rt.add(1);
    await t.pump();
    await t.pump(const Duration(seconds: 60));
    await t.pump(const Duration(seconds: 11));
    expect(stale.single, isNotNull);
    unawaited(sub.cancel());
  });

  testWidgets('uygulamaya dönünce hemen doğrulanır', (t) async {
    fetch = () async => throw Exception('ağ yok');
    start();
    rt.add(1);
    await t.pump();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump(const Duration(milliseconds: 10));
    expect(stale.single, isNotNull);
    unawaited(sub.cancel());
  });

  testWidgets('hiç veri gelmediyse hata gösterilir', (t) async {
    fetch = () async => throw Exception('ağ yok');
    start();
    rt.addError(Exception('ağ yok'));
    await t.pump(const Duration(seconds: 1));
    expect(errors, isNotEmpty);
    expect(stale, isEmpty);
    unawaited(sub.cancel());
  });
}
