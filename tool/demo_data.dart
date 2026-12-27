// Uydurma verilerle çalışan depo: ekran görüntüleri, tanıtım filmi ve emülatör denemesi için.
// Uygulamanın kendisi bu dosyayı kullanmaz.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:konsul/data/models.dart';
import 'package:konsul/data/repo.dart';
import 'package:konsul/util.dart';

const _names = <(String, String, String?)>[
  ('Acil Tıp', 'Dahili', null),
  ('İç Hastalıkları (Genel Dahiliye)', 'Dahili', null),
  ('Endokrinoloji ve Metabolizma', 'Dahili', 'İç Hastalıkları (Genel Dahiliye)'),
  ('Gastroenteroloji', 'Dahili', 'İç Hastalıkları (Genel Dahiliye)'),
  ('Hematoloji', 'Dahili', 'İç Hastalıkları (Genel Dahiliye)'),
  ('Nefroloji', 'Dahili', 'İç Hastalıkları (Genel Dahiliye)'),
  ('Romatoloji', 'Dahili', 'İç Hastalıkları (Genel Dahiliye)'),
  ('Tıbbi Onkoloji', 'Dahili', 'İç Hastalıkları (Genel Dahiliye)'),
  ('Geriatri', 'Dahili', 'İç Hastalıkları (Genel Dahiliye)'),
  ('İmmünoloji ve Alerji Hastalıkları', 'Dahili', 'İç Hastalıkları (Genel Dahiliye)'),
  ('Dahiliye Yoğun Bakım', 'Dahili', 'İç Hastalıkları (Genel Dahiliye)'),
  ('Kardiyoloji', 'Dahili', null),
  ('Göğüs Hastalıkları', 'Dahili', null),
  ('Nöroloji', 'Dahili', null),
  ('Enfeksiyon Hastalıkları ve Klinik Mikrobiyoloji', 'Dahili', null),
  ('Deri ve Zührevi Hastalıkları (Dermatoloji)', 'Dahili', null),
  ('Ruh Sağlığı ve Hastalıkları (Psikiyatri)', 'Dahili', null),
  ('Fiziksel Tıp ve Rehabilitasyon', 'Dahili', null),
  ('Aile Hekimliği', 'Dahili', null),
  ('Çocuk Sağlığı ve Hastalıkları (Genel Pediatri)', 'Dahili', null),
  ('Çocuk Acil', 'Dahili', 'Çocuk Sağlığı ve Hastalıkları (Genel Pediatri)'),
  ('Yenidoğan (Neonatoloji)', 'Dahili', 'Çocuk Sağlığı ve Hastalıkları (Genel Pediatri)'),
  ('Çocuk Yoğun Bakım', 'Dahili', 'Çocuk Sağlığı ve Hastalıkları (Genel Pediatri)'),
  ('Çocuk Kardiyolojisi', 'Dahili', 'Çocuk Sağlığı ve Hastalıkları (Genel Pediatri)'),
  ('Çocuk Nefrolojisi', 'Dahili', 'Çocuk Sağlığı ve Hastalıkları (Genel Pediatri)'),
  ('Çocuk Gastroenterolojisi, Hepatolojisi ve Beslenme', 'Dahili', 'Çocuk Sağlığı ve Hastalıkları (Genel Pediatri)'),
  ('Çocuk Nörolojisi', 'Dahili', 'Çocuk Sağlığı ve Hastalıkları (Genel Pediatri)'),
  ('Çocuk Hematolojisi ve Onkolojisi', 'Dahili', 'Çocuk Sağlığı ve Hastalıkları (Genel Pediatri)'),
  ('Çocuk Endokrinolojisi', 'Dahili', 'Çocuk Sağlığı ve Hastalıkları (Genel Pediatri)'),
  ('Çocuk Enfeksiyon Hastalıkları', 'Dahili', 'Çocuk Sağlığı ve Hastalıkları (Genel Pediatri)'),
  ('Çocuk Göğüs Hastalıkları', 'Dahili', 'Çocuk Sağlığı ve Hastalıkları (Genel Pediatri)'),
  ('Çocuk Alerji ve İmmünolojisi', 'Dahili', 'Çocuk Sağlığı ve Hastalıkları (Genel Pediatri)'),
  ('Çocuk Romatolojisi', 'Dahili', 'Çocuk Sağlığı ve Hastalıkları (Genel Pediatri)'),
  ('Çocuk Metabolizma Hastalıkları', 'Dahili', 'Çocuk Sağlığı ve Hastalıkları (Genel Pediatri)'),
  ('Çocuk ve Ergen Ruh Sağlığı ve Hastalıkları', 'Dahili', null),
  ('Radyoloji', 'Dahili', null),
  ('Girişimsel Radyoloji', 'Dahili', 'Radyoloji'),
  ('Nükleer Tıp', 'Dahili', null),
  ('Radyasyon Onkolojisi', 'Dahili', null),
  ('Tıbbi Genetik', 'Dahili', null),
  ('Palyatif Bakım', 'Dahili', null),
  ('Anesteziyoloji ve Reanimasyon', 'Cerrahi', null),
  ('Anestezi / Reanimasyon Yoğun Bakım', 'Cerrahi', 'Anesteziyoloji ve Reanimasyon'),
  ('Algoloji (Ağrı)', 'Cerrahi', 'Anesteziyoloji ve Reanimasyon'),
  ('Genel Cerrahi', 'Cerrahi', null),
  ('Cerrahi Onkoloji', 'Cerrahi', 'Genel Cerrahi'),
  ('Gastroenteroloji Cerrahisi', 'Cerrahi', 'Genel Cerrahi'),
  ('Beyin ve Sinir Cerrahisi', 'Cerrahi', null),
  ('Ortopedi ve Travmatoloji', 'Cerrahi', null),
  ('El Cerrahisi', 'Cerrahi', 'Ortopedi ve Travmatoloji'),
  ('Kalp ve Damar Cerrahisi', 'Cerrahi', null),
  ('Göğüs Cerrahisi', 'Cerrahi', null),
  ('Plastik, Rekonstrüktif ve Estetik Cerrahi', 'Cerrahi', null),
  ('Üroloji', 'Cerrahi', null),
  ('Çocuk Cerrahisi', 'Cerrahi', null),
  ('Çocuk Ürolojisi', 'Cerrahi', 'Çocuk Cerrahisi'),
  ('Kadın Hastalıkları ve Doğum', 'Cerrahi', null),
  ('Perinatoloji', 'Cerrahi', 'Kadın Hastalıkları ve Doğum'),
  ('Jinekolojik Onkoloji', 'Cerrahi', 'Kadın Hastalıkları ve Doğum'),
  ('Kulak Burun Boğaz', 'Cerrahi', null),
  ('Göz Hastalıkları', 'Cerrahi', null),
  ('Ağız, Diş ve Çene Cerrahisi', 'Cerrahi', null),
  ('Tıbbi Biyokimya (Laboratuvar)', 'Destek', null),
  ('Tıbbi Mikrobiyoloji (Laboratuvar)', 'Destek', null),
  ('Tıbbi Patoloji', 'Destek', null),
  ('Kan Merkezi / Transfüzyon', 'Destek', null),
  ('Adli Tıp', 'Destek', null),
  ('Enfeksiyon Kontrol Komitesi', 'Destek', null),
  ('Diyetisyen / Klinik Beslenme', 'Destek', null),
  ('Sosyal Hizmet', 'Destek', null),
];

final deps = [
  for (final (i, (name, cat, parent)) in _names.indexed)
    Department(id: name, name: name, category: cat, sort: i, parentId: parent),
];
Department dep(String name) => deps.firstWhere((d) => d.name.startsWith(name));

/// (bölüm, unvan, ad, nöbet, dahili, not)
const _people = [
  ('Acil Tıp', 'Uzm. Dr.', 'Kerem Aksu', '24 Saat', '4100', ''),
  ('Kardiyoloji', 'Asistan Dr.', 'Elif Kaya', '24 Saat', '4412', ''),
  ('Kardiyoloji', 'Dr. Öğr. Üyesi', 'Murat Karaca', 'İcap', '', ''),
  ('İç Hastalıkları', 'Asistan Dr.', 'Zeynep Ağaoğlu', '24 Saat', '4230', ''),
  ('Gastroenteroloji', 'Uzm. Dr.', 'Selim Şahin', 'Gece', '', ''),
  ('Nefroloji', 'Doç. Dr.', 'Selin Işık', 'İcap', '', 'Önce diyaliz servisini arayın'),
  ('Dahiliye Yoğun', 'Asistan Dr.', 'Burak Tan', '24 Saat', '4255', ''),
  ('Nöroloji', 'Uzm. Dr.', 'Derya Aydın', '24 Saat', '', 'Önce servisi arayın'),
  ('Göğüs Hastalıkları', 'Asistan Dr.', 'Onur Çelik', 'Gündüz', '4318', ''),
  ('Enfeksiyon Hastalıkları', 'Asistan Dr.', 'Ece Koç', 'Mesai Dışı', '4090', ''),
  ('Çocuk Sağlığı', 'Asistan Dr.', 'Can Yıldız', '24 Saat', '4601', ''),
  ('Yenidoğan', 'Uzm. Dr.', 'Aslı Demir', '24 Saat', '', ''),
  ('Çocuk Kardiyolojisi', 'Doç. Dr.', 'Hakan Uzunsoyadlıoğlu', 'İcap', '', ''),
  ('Radyoloji', 'Asistan Dr.', 'Pelin Arslan', '24 Saat', '4700', ''),
  ('Anesteziyoloji', 'Uzm. Dr.', 'Tolga Er', '24 Saat', '4050', ''),
  ('Genel Cerrahi', 'Asistan Dr.', 'Deniz Özer', '24 Saat', '4520', ''),
  ('Beyin ve Sinir', 'Uzm. Dr.', 'Mert Polat', 'Gece', '', ''),
  ('Ortopedi', 'Asistan Dr.', 'Emre Güneş', 'Gündüz', '4551', ''),
  ('Kadın Hastalıkları', 'Asistan Dr.', 'İrem Doğan', '24 Saat', '4580', ''),
  ('Üroloji', 'Uzm. Dr.', 'Kaan Bulut', 'İcap', '', ''),
  ('Kulak Burun Boğaz', 'Asistan Dr.', 'Seda Kurt', 'Mesai Dışı', '4533', ''),
  ('Tıbbi Biyokimya', 'Uzm. Dr.', 'Nil Şen', '24 Saat', '4710', ''),
  ('Kan Merkezi', 'Uzm. Dr.', 'Ozan Tekin', '24 Saat', '4720', ''),
];

final me = Profile(
    id: 'u',
    email: 'deneme@example.com',
    fullName: 'Deneme Kişi',
    title: 'Asistan Dr.',
    department: 'Acil Tıp',
    phone: '05000000000',
    status: 'approved',
    isAdmin: true);

class DemoRepo extends Repo {
  DemoRepo({this.loading = false, this.offline = false, this.delay = Duration.zero});
  final bool loading, offline;

  /// Kaydetme süresi: düğmenin bekleme ve bitti hali görülsün.
  final Duration delay;
  final _changed = StreamController<void>.broadcast();
  int _id = 0;
  late final List<Consultant> _all = [
    for (var ago = 0; ago < 14; ago++)
      for (final (i, (d, title, name, shift, ext, note)) in _people.indexed)
        if (ago == 0 || (i * 7 + ago * 5) % 11 > ago % 4)
          Consultant(
            id: '${_id++}',
            departmentId: dep(d).id,
            name: name,
            title: title,
            phone: '05000000${(100 + i).toString().padLeft(3, '0')}',
            extension: ext,
            shiftDate: DateTime(currentShiftDate().year, currentShiftDate().month, currentShiftDate().day - ago),
            shiftType: shift,
            note: note,
            updatedBy: const ['Asistan Dr. Deneme Kişi', 'Uzm. Dr. Kerem Aksu', 'Asistan Dr. Ece Koç'][i % 3],
            updatedAt: clock().subtract(Duration(days: ago, hours: 3, minutes: 7 * i)),
          ),
  ];

  List<Consultant> _on(DateTime d) => _all.where((c) => sameDay(c.shiftDate, d)).toList();

  @override
  Stream<List<Department>> departments() => Stream.value(deps);

  @override
  Stream<List<Consultant>> consultantsForDate(DateTime date, {ValueChanged<DateTime?>? onStale}) {
    if (loading) return StreamController<List<Consultant>>().stream;
    if (offline) {
      Timer(const Duration(milliseconds: 200), () => onStale?.call(clock().subtract(const Duration(minutes: 12))));
    }
    late final StreamController<List<Consultant>> out;
    StreamSubscription<void>? sub;
    out = StreamController(
      onListen: () {
        out.add(_on(date));
        sub = _changed.stream.listen((_) => out.add(_on(date)));
      },
      onCancel: () => sub?.cancel(),
    );
    return out.stream;
  }

  @override
  Future<List<Consultant>> consultantsBetween(DateTime from, DateTime to) async => [..._all];

  @override
  Future<List<Consultant>> recentConsultants(String departmentId) async {
    final seen = <String>{};
    final own = [for (final c in _all) if (c.departmentId == departmentId && seen.add(c.name)) c];
    return [
      ...own,
      for (final (i, (t, n)) in const [('Uzm. Dr.', 'Defne Yalçın'), ('Asistan Dr.', 'Arda Çakır')].indexed)
        Consultant(
            departmentId: departmentId,
            name: n,
            title: t,
            phone: '0500000020$i',
            extension: i == 0 ? '' : '4660',
            shiftDate: currentShiftDate(),
            shiftType: i == 0 ? 'İcap' : '24 Saat',
            note: ''),
    ];
  }

  @override
  Future<void> saveConsultant(Consultant c) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final m = Consultant(
        id: c.id ?? '${_id++}',
        departmentId: c.departmentId,
        name: c.name,
        title: c.title,
        phone: c.phone,
        extension: c.extension,
        shiftDate: c.shiftDate,
        shiftType: c.shiftType,
        note: c.note,
        updatedBy: 'Asistan Dr. Deneme Kişi',
        updatedAt: clock());
    final i = _all.indexWhere((x) => x.id == m.id);
    i < 0 ? _all.add(m) : _all[i] = m;
    _changed.add(null);
  }

  @override
  Future<List<Consultant>> laterRows(Consultant c, DateTime from) async => [
        for (final x in _all)
          if (x.departmentId == c.departmentId &&
              x.name == c.name.trim() &&
              x.shiftType == c.shiftType &&
              !x.shiftDate.isBefore(from))
            x,
      ]..sort((a, b) => a.shiftDate.compareTo(b.shiftDate));

  @override
  Future<void> insertMany(List<Consultant> list) async {
    for (final c in list) {
      await saveConsultant(c);
    }
  }

  @override
  Future<void> updateMany(List<String> ids, Consultant c) async {
    for (final x in _all.where((x) => ids.contains(x.id)).toList()) {
      await saveConsultant(Consultant(
          id: x.id,
          departmentId: c.departmentId,
          name: c.name,
          title: c.title,
          phone: c.phone,
          extension: c.extension,
          shiftDate: x.shiftDate,
          shiftType: c.shiftType,
          note: c.note));
    }
  }

  @override
  Future<void> deleteMany(List<String> ids) async {
    _all.removeWhere((c) => ids.contains(c.id));
    _changed.add(null);
  }

  @override
  Future<void> deleteConsultant(String id) async {
    _all.removeWhere((c) => c.id == id);
    _changed.add(null);
  }

  @override
  Future<int> copyFromPreviousDay(String departmentId, DateTime target) async => 0;

  @override
  Stream<List<Profile>> allProfiles() => Stream.value([
        me,
        for (final (i, n) in const ['Ayşe Örnek', 'Mehmet Deneme'].indexed)
          Profile(
              id: 'p$i',
              email: 'uye$i@example.com',
              fullName: n,
              title: 'Asistan Dr.',
              department: 'Nöroloji',
              phone: '0500000030$i',
              status: 'pending',
              isAdmin: false,
              createdAt: clock().subtract(Duration(hours: 5 + i))),
      ]);

  @override
  Future<List<HistoryEntry>> history({int limit = 200}) async => [
        for (final (i, a) in ['UPDATE', 'INSERT', 'DELETE', 'INSERT'].indexed)
          HistoryEntry(
            id: i,
            action: a,
            at: clock().subtract(Duration(minutes: 20 * i)),
            oldRow: a == 'INSERT' ? null : {..._all[i].toMap(), 'updated_by': 'Asistan Dr. Deneme Kişi'},
            newRow: a == 'DELETE'
                ? null
                : {..._all[i].toMap(), 'phone': '05000000999', 'updated_by': 'Asistan Dr. Deneme Kişi'},
          ),
      ];

  @override
  Future<void> signOut() async {}
}
