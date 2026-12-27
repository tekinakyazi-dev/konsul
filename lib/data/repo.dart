import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../util.dart';
import 'models.dart';

/// Tüm veri işlemleri. Supabase Realtime sayesinde biri bir kayıt
/// eklediğinde/değiştirdiğinde herkesin ekranı anında güncellenir.
class Repo {
  Repo();

  /// Ekran görüntüsü testleri sahte veri verebilsin diye değiştirilebilir.
  static Repo instance = Repo();

  SupabaseClient get _db => Supabase.instance.client;
  GoTrueClient get auth => _db.auth;

  // ---------------- Hesap ----------------
  Future<void> signIn(String email, String password) =>
      auth.signInWithPassword(email: email.trim(), password: password);

  /// Kayıt. E-posta onayı açıksa oturum açılmaz; true döner.
  Future<bool> signUp({
    required String email,
    required String password,
    required String fullName,
    required String title,
    required String department,
    required String phone,
  }) async {
    final res = await auth.signUp(email: email.trim(), password: password, data: {
      'full_name': fullName.trim(),
      'title': title,
      'department': department.trim(),
      'phone': phone.trim(),
    });
    return res.session == null;
  }

  Future<void> signOut() => auth.signOut();

  /// Giriş yapan kişinin profili (onay durumu canlı izlenir).
  Stream<Profile?> myProfile() {
    final uid = auth.currentUser?.id;
    if (uid == null) return Stream.value(null);
    Profile? pick(List<Map<String, dynamic>> rows) => rows.isEmpty ? null : Profile.fromMap(rows.first);
    return liveStream(
      () => _db.from('profiles').stream(primaryKey: ['id']).eq('id', uid).map(pick),
      () async => pick(await _db.from('profiles').select().eq('id', uid)),
    );
  }

  /// Yönetici: tüm üyeler.
  Stream<List<Profile>> allProfiles() => liveStream(
        () => _db
            .from('profiles')
            .stream(primaryKey: ['id'])
            .order('created_at', ascending: false)
            .map((rows) => rows.map(Profile.fromMap).toList()),
        () async => (await _db.from('profiles').select().order('created_at', ascending: false))
            .map(Profile.fromMap)
            .toList(),
      );

  Future<void> setMemberStatus(String userId, String status, {bool? makeAdmin}) async {
    await _db.rpc('set_member_status', params: {
      'target': userId,
      'new_status': status,
      'make_admin': makeAdmin,
    });
  }

  // ---------------- Bölüm ve konsültan ----------------
  Stream<List<Department>> departments() => liveStream(
        () => _db
            .from('departments')
            .stream(primaryKey: ['id'])
            .order('sort', ascending: true)
            .map((rows) => rows.map(Department.fromMap).toList()),
        () async => (await _db.from('departments').select().order('sort', ascending: true))
            .map(Department.fromMap)
            .toList(),
      );

  /// Seçilen nöbet gününün tüm konsültanları (tüm bölümler).
  /// [onStale]: sunucuya ulaşılamıyorsa listenin en son doğrulandığı an, bağlantı gelince null.
  Stream<List<Consultant>> consultantsForDate(DateTime date, {ValueChanged<DateTime?>? onStale}) => liveStream(
        () => _db
            .from('consultants')
            .stream(primaryKey: ['id'])
            .eq('shift_date', ymd(date))
            .map((rows) => rows.map(Consultant.fromMap).toList()),
        () async => (await _db.from('consultants').select().eq('shift_date', ymd(date)))
            .map(Consultant.fromMap)
            .toList(),
        onStale: onStale,
        verify: true,
      );

  /// İstatistikler için tarih aralığındaki tüm kayıtlar (tek seferlik okuma).
  Future<List<Consultant>> consultantsBetween(DateTime from, DateTime to) async {
    // Sunucu bir seferde en çok 1000 satır verir.
    final rows = <Map<String, dynamic>>[];
    while (true) {
      final page = await _db
          .from('consultants')
          .select()
          .gte('shift_date', ymd(from))
          .lte('shift_date', ymd(to))
          .order('id', ascending: true)
          .range(rows.length, rows.length + 999);
      rows.addAll(page);
      if (page.length < 1000) break;
    }
    return rows.map(Consultant.fromMap).toList();
  }

  /// Bölümün son nöbetçileri, yeniden eskiye ve kişi başına bir kez: formu tek dokunuşla doldurmak için.
  Future<List<Consultant>> recentConsultants(String departmentId) async {
    final rows = await _db
        .from('consultants')
        .select()
        .eq('department_id', departmentId)
        .lte('shift_date', ymd(currentShiftDate()))
        .order('shift_date', ascending: false)
        .limit(200);
    final seen = <String>{};
    return [
      for (final c in rows.map(Consultant.fromMap))
        if (seen.add(norm(c.name.trim()))) c,
    ];
  }

  // ---------------- Değişiklik geçmişi (yönetici) ----------------
  Future<List<HistoryEntry>> history({int limit = 1000}) async {
    final rows = await _db.from('consultant_history').select().order('at', ascending: false).limit(limit);
    return rows.map(HistoryEntry.fromMap).toList();
  }

  Future<String> restore(int historyId) async {
    final r = await _db.rpc('restore_consultant', params: {'history_id': historyId});
    return '$r';
  }

  // ---------------- Toplu yükleme ----------------
  Future<void> insertMany(List<Consultant> list) async {
    for (var i = 0; i < list.length; i += 200) {
      final chunk = list.sublist(i, i + 200 > list.length ? list.length : i + 200);
      await _db.from('consultants').insert(chunk.map((c) => c.toMap()).toList());
    }
  }

  Future<void> addDepartment(String name, String category, {String? parentId}) async {
    await _db.from('departments').insert({
      'name': name.trim(),
      'category': category,
      'sort': 500,
      'parent_id': parentId,
    });
  }

  Future<void> saveConsultant(Consultant c) async {
    if (c.id == null) {
      await _db.from('consultants').insert(c.toMap());
    } else {
      await _db.from('consultants').update(c.toMap()).eq('id', c.id!);
    }
  }

  /// Aynı kişinin aynı bölümde, aynı nöbet türüyle [from] gününden sonraki bütün kayıtları (tarih sırasıyla).
  Future<List<Consultant>> laterRows(Consultant c, DateTime from) async {
    final rows = await _db
        .from('consultants')
        .select()
        .eq('department_id', c.departmentId)
        .eq('name', c.name.trim())
        .eq('shift_type', c.shiftType)
        .gte('shift_date', ymd(from))
        .order('shift_date', ascending: true) // kütüphanenin varsayılanı azalan sıradır
        .limit(800);
    return rows.map(Consultant.fromMap).toList();
  }

  /// Bu kayıtla başlayan kesintisiz seri; sabit değilse yalnızca kendisi.
  Future<List<Consultant>> seriesOf(Consultant c) async {
    final l = unbroken([
      c,
      for (final x in await laterRows(c, c.shiftDate))
        if (x.shiftDate.isAfter(c.shiftDate)) x,
    ]);
    return l;
  }

  /// Konsültanı [until] gününe kadar girer; zaten girili günleri atlar. Eklenen gün sayısını döndürür.
  Future<int> pinConsultant(Consultant c, DateTime until, {required bool weekends}) async {
    final have = {for (final x in await laterRows(c, c.shiftDate)) ymd(x.shiftDate)};
    final add = [
      for (final d in pinDates(c.shiftDate, until, weekends: weekends))
        if (!have.contains(ymd(d))) c.on(d),
    ];
    if (add.isNotEmpty) await insertMany(add);
    return add.length;
  }

  /// Serinin bütün günlerinde bilgileri düzeltir; tarihler değişmez.
  Future<void> updateMany(List<String> ids, Consultant c) async {
    final m = c.toMap()
      ..remove('id')
      ..remove('shift_date');
    for (var i = 0; i < ids.length; i += 80) {
      await _db.from('consultants').update(m).inFilter('id', ids.skip(i).take(80).toList());
    }
  }

  Future<void> deleteMany(List<String> ids) async {
    for (var i = 0; i < ids.length; i += 80) {
      await _db.from('consultants').delete().inFilter('id', ids.skip(i).take(80).toList());
    }
  }

  Future<void> deleteConsultant(String id) async {
    await _db.from('consultants').delete().eq('id', id);
  }

  /// Önceki günün listesini seçilen güne kopyalar (rotasyon değişmediyse hızlı giriş).
  Future<int> copyFromPreviousDay(String departmentId, DateTime target) async {
    final prev = target.subtract(const Duration(days: 1));
    final rows = await _db
        .from('consultants')
        .select()
        .eq('department_id', departmentId)
        .eq('shift_date', ymd(prev));
    final list = (rows as List).map((r) => Consultant.fromMap(r)).toList();
    // Sabit konsültan o güne zaten girilmişse ikinci kez eklenmez.
    final now = await _db.from('consultants').select().eq('department_id', departmentId).eq('shift_date', ymd(target));
    String key(Consultant c) => '${norm(c.name.trim())}|${c.shiftType}';
    final have = now.map((r) => key(Consultant.fromMap(r))).toSet();
    list.removeWhere((c) => have.contains(key(c)));
    if (list.isEmpty) return 0;
    await _db.from('consultants').insert(list
        .map((c) => Consultant(
              departmentId: c.departmentId,
              name: c.name,
              title: c.title,
              phone: c.phone,
              extension: c.extension,
              shiftDate: target,
              shiftType: c.shiftType,
              note: c.note,
            ).toMap())
        .toList());
    return list.length;
  }
}

/// Canlı (realtime) akış; bağlantı koparsa ya da ağ websocket'i engellerse
/// 15 sn'de bir yeniden çekerek çalışmaya devam eder, 30 sn sonra canlıya tekrar bağlanır.
/// Daha önce veri geldiyse ağ hatası veriyi silmez; bunun yerine [onStale] ile bildirilir.
/// [verify] true ise bağlantı sağlam görünse de dakikada bir ve uygulamaya dönünce doğrular;
/// böylece sessiz kopmalar da fark edilir.
Stream<T> liveStream<T>(
  Stream<T> Function() realtime,
  Future<T> Function() fetch, {
  ValueChanged<DateTime?>? onStale,
  bool verify = false,
}) {
  late final StreamController<T> ctrl;
  StreamSubscription<T>? sub;
  Timer? check;
  Timer? retry;
  AppLifecycleListener? life;
  var hasData = false;
  var live = true; // canlı bağlantı hata vermedi
  var stale = false;
  var active = false;
  var pulling = false;
  var version = 0;
  var confirmed = DateTime.now();

  void emit(T v) {
    if (!active) return;
    hasData = true;
    version++;
    confirmed = DateTime.now();
    if (stale) {
      stale = false;
      onStale?.call(null);
    }
    ctrl.add(v);
  }

  void fail(Object e) {
    if (!active) return;
    if (!hasData) {
      ctrl.addError(e);
    } else if (!stale) {
      stale = true;
      onStale?.call(confirmed);
    }
  }

  late final Future<void> Function() pull;

  void schedule() {
    check?.cancel();
    if (!active) return;
    if (live && !stale) {
      if (verify) check = Timer(const Duration(seconds: 60), pull);
    } else {
      check = Timer(const Duration(seconds: 15), pull);
    }
  }

  pull = () async {
    if (pulling || !active) return;
    pulling = true;
    final before = version;
    try {
      final v = await fetch().timeout(const Duration(seconds: 10));
      // Bu sırada canlıdan daha yeni veri geldiyse eskisiyle ezme.
      if (version == before) emit(v);
    } catch (e) {
      if (version == before) fail(e);
    } finally {
      pulling = false;
      schedule();
    }
  };

  void connect() {
    sub?.cancel();
    sub = realtime().listen((v) {
      live = true;
      emit(v);
      schedule();
    }, onError: (Object e) {
      sub?.cancel();
      sub = null;
      live = false;
      pull();
      retry?.cancel();
      retry = Timer(const Duration(seconds: 30), connect);
    });
  }

  ctrl = StreamController<T>(
    onListen: () {
      active = true;
      connect();
      schedule();
      if (verify) life = AppLifecycleListener(onResume: pull);
    },
    onCancel: () {
      active = false;
      sub?.cancel();
      check?.cancel();
      retry?.cancel();
      life?.dispose();
    },
  );
  return ctrl.stream;
}

/// Supabase hata mesajlarını Türkçeleştirir.
String trError(Object e) {
  final m = e is AuthException
      ? e.message
      : e is PostgrestException
          ? e.message
          : e.toString();
  final l = m.toLowerCase();
  if (l.contains('invalid login')) return 'E-posta veya şifre hatalı.';
  if (l.contains('already registered') || l.contains('already been registered')) {
    return 'Bu e-posta ile zaten kayıt olunmuş. Giriş yapın.';
  }
  if (l.contains('email not confirmed')) return 'E-postanızı onaylamanız gerekiyor. Gelen kutunuzu kontrol edin.';
  if (l.contains('password should be')) return 'Şifre en az 6 karakter olmalı.';
  if (l.contains('invalid') && l.contains('email')) return 'Geçerli bir e-posta adresi girin.';
  if (l.contains('rate limit') || l.contains('too many')) return 'Çok fazla deneme yapıldı. Biraz sonra tekrar deneyin.';
  if (l.contains('network') || l.contains('socket') || l.contains('failed host lookup')) {
    return 'İnternet bağlantısı yok.';
  }
  return m;
}
