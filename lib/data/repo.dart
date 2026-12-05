import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'models.dart';

/// Tüm veri işlemleri. Supabase Realtime sayesinde biri bir kayıt
/// eklediğinde/değiştirdiğinde herkesin ekranı anında güncellenir.
class Repo {
  Repo._();
  static final instance = Repo._();

  SupabaseClient get _db => Supabase.instance.client;

  Stream<List<Department>> departments() => _db
      .from('departments')
      .stream(primaryKey: ['id'])
      .order('sort', ascending: true)
      .map((rows) => rows.map(Department.fromMap).toList());

  /// Seçilen nöbet gününün tüm konsültanları (tüm bölümler).
  Stream<List<Consultant>> consultantsForDate(DateTime date) => _db
      .from('consultants')
      .stream(primaryKey: ['id'])
      .eq('shift_date', ymd(date))
      .map((rows) => rows.map(Consultant.fromMap).toList());

  Future<void> addDepartment(String name, String category) async {
    await _db.from('departments').insert({'name': name.trim(), 'category': category, 'sort': 500});
  }

  Future<void> saveConsultant(Consultant c) async {
    if (c.id == null) {
      await _db.from('consultants').insert(c.toMap());
    } else {
      await _db.from('consultants').update(c.toMap()).eq('id', c.id!);
    }
  }

  Future<void> deleteConsultant(String id) async {
    await _db.from('consultants').delete().eq('id', id);
  }

  /// Önceki günün listesini seçilen güne kopyalar (rotasyon değişmediyse hızlı giriş).
  Future<int> copyFromPreviousDay(String departmentId, DateTime target, String by) async {
    final prev = target.subtract(const Duration(days: 1));
    final rows = await _db
        .from('consultants')
        .select()
        .eq('department_id', departmentId)
        .eq('shift_date', ymd(prev));
    final list = (rows as List).map((r) => Consultant.fromMap(r)).toList();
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
              updatedBy: by,
            ).toMap())
        .toList());
    return list.length;
  }

  // --- Kullanıcının adı (kim güncelledi bilgisi için, cihazda saklanır) ---
  Future<String> myName() async =>
      (await SharedPreferences.getInstance()).getString('my_name') ?? '';
  Future<void> setMyName(String v) async =>
      (await SharedPreferences.getInstance()).setString('my_name', v.trim());
}
