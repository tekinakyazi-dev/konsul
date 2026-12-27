class Department {
  final String id;
  final String name;
  final String category; // Dahili | Cerrahi | Destek
  final int sort;
  final String? parentId; // yan dal ise bağlı olduğu ana bilim dalı

  Department({required this.id, required this.name, required this.category, required this.sort, this.parentId});

  bool get isSub => parentId != null;

  factory Department.fromMap(Map<String, dynamic> m) => Department(
        id: m['id'] as String,
        name: m['name'] as String,
        category: (m['category'] ?? 'Diğer') as String,
        sort: (m['sort'] ?? 999) as int,
        parentId: m['parent_id'] as String?,
      );
}

/// Ana bilim dalı ve altındaki yan dallar.
class DeptNode {
  DeptNode(this.dep, this.children);
  final Department dep;
  final List<Department> children;
  Iterable<Department> get all => [dep, ...children];
}

List<DeptNode> buildTree(List<Department> deps) {
  final ids = deps.map((d) => d.id).toSet();
  final top = deps.where((d) => d.parentId == null || !ids.contains(d.parentId)).toList();
  return [
    for (final t in top) DeptNode(t, deps.where((d) => d.parentId == t.id).toList()),
  ];
}

class Profile {
  final String id;
  final String email;
  final String fullName;
  final String title;
  final String department;
  final String phone;
  final String status; // pending | approved | rejected
  final bool isAdmin;
  final DateTime? createdAt;

  Profile({
    required this.id,
    required this.email,
    required this.fullName,
    required this.title,
    required this.department,
    required this.phone,
    required this.status,
    required this.isAdmin,
    this.createdAt,
  });

  bool get approved => status == 'approved';
  String get display => '$title $fullName'.trim();

  factory Profile.fromMap(Map<String, dynamic> m) => Profile(
        id: m['id'] as String,
        email: (m['email'] ?? '') as String,
        fullName: (m['full_name'] ?? '') as String,
        title: (m['title'] ?? '') as String,
        department: (m['department'] ?? '') as String,
        phone: (m['phone'] ?? '') as String,
        status: (m['status'] ?? 'pending') as String,
        isAdmin: (m['is_admin'] ?? false) as bool,
        createdAt: m['created_at'] == null ? null : DateTime.parse(m['created_at'] as String).toLocal(),
      );
}

class Consultant {
  final String? id;
  final String departmentId;
  final String name;
  final String title; // Asistan Dr. | Uzm. Dr. | Öğr. Üyesi ...
  final String phone;
  final String extension; // dahili hat
  final DateTime shiftDate;
  final String shiftType; // 24 Saat | Gündüz | Gece | Mesai Dışı
  final String note;
  final String updatedBy;
  final DateTime? updatedAt;

  Consultant({
    this.id,
    required this.departmentId,
    required this.name,
    required this.title,
    required this.phone,
    required this.extension,
    required this.shiftDate,
    required this.shiftType,
    required this.note,
    this.updatedBy = '',
    this.updatedAt,
  });

  /// Aynı kişi, başka günde yeni kayıt.
  Consultant on(DateTime day) => Consultant(
      departmentId: departmentId,
      name: name,
      title: title,
      phone: phone,
      extension: extension,
      shiftDate: day,
      shiftType: shiftType,
      note: note);

  factory Consultant.fromMap(Map<String, dynamic> m) => Consultant(
        id: m['id'] as String?,
        departmentId: m['department_id'] as String,
        name: (m['name'] ?? '') as String,
        title: (m['title'] ?? '') as String,
        phone: (m['phone'] ?? '') as String,
        extension: (m['extension'] ?? '') as String,
        shiftDate: DateTime.parse(m['shift_date'] as String),
        shiftType: (m['shift_type'] ?? '24 Saat') as String,
        note: (m['note'] ?? '') as String,
        updatedBy: (m['updated_by'] ?? '') as String,
        updatedAt: m['updated_at'] == null ? null : DateTime.parse(m['updated_at'] as String).toLocal(),
      );

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'department_id': departmentId,
        'name': name.trim(),
        'title': title,
        'phone': phone.trim(),
        'extension': extension.trim(),
        'shift_date': ymd(shiftDate),
        'shift_type': shiftType,
        'note': note.trim(),
      };
}

String ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

const titles = ['Asistan Dr.', 'Pratisyen Dr.', 'Uzm. Dr.', 'Dr. Öğr. Üyesi', 'Doç. Dr.', 'Prof. Dr.'];
const shiftTypes = ['24 Saat', 'Gündüz', 'Gece', 'Mesai Dışı', 'İcap'];
const categories = ['Dahili', 'Cerrahi', 'Destek'];
const memberTitles = ['Asistan Dr.', 'Pratisyen Dr.', 'Uzm. Dr.', 'Dr. Öğr. Üyesi', 'Doç. Dr.', 'Prof. Dr.', 'İntörn Dr.', 'Hemşire', 'Diğer'];

/// consultant_history tablosundaki bir satır.
class HistoryEntry {
  HistoryEntry({required this.id, required this.action, required this.at, this.oldRow, this.newRow});
  final int id;
  final String action; // INSERT | UPDATE | DELETE
  final DateTime at;
  final Map<String, dynamic>? oldRow;
  final Map<String, dynamic>? newRow;

  Map<String, dynamic> get row => newRow ?? oldRow ?? const {};
  String get name => (row['name'] ?? '') as String;
  String get title => (row['title'] ?? '') as String;
  String get departmentId => (row['department_id'] ?? '') as String;
  String get shiftDate => (row['shift_date'] ?? '') as String;
  String get by => ((newRow ?? oldRow)?['updated_by'] ?? '') as String;

  /// Düzenlemede hangi alanlar değişti (insan okunur).
  List<String> get changes {
    if (action != 'UPDATE' || oldRow == null || newRow == null) return const [];
    const labels = {
      'name': 'Ad', 'title': 'Unvan', 'phone': 'Telefon', 'extension': 'Dahili',
      'shift_type': 'Nöbet', 'shift_date': 'Tarih', 'note': 'Not',
    };
    return [
      for (final e in labels.entries)
        if ('${oldRow![e.key] ?? ''}' != '${newRow![e.key] ?? ''}')
          '${e.value}: ${oldRow![e.key] ?? '-'} » ${newRow![e.key] ?? '-'}',
    ];
  }

  factory HistoryEntry.fromMap(Map<String, dynamic> m) => HistoryEntry(
        id: (m['id'] as num).toInt(),
        action: m['action'] as String,
        at: DateTime.parse(m['at'] as String).toLocal(),
        oldRow: (m['old_row'] as Map?)?.cast<String, dynamic>(),
        newRow: (m['new_row'] as Map?)?.cast<String, dynamic>(),
      );
}

/// Sabit konsültanın girileceği günler. Başlangıç günü hafta sonu olsa da dahildir.
List<DateTime> pinDates(DateTime from, DateTime until, {required bool weekends}) => [
      for (var d = from; !d.isAfter(until); d = DateTime(d.year, d.month, d.day + 1))
        if (weekends || d == from || d.weekday <= DateTime.friday) d,
    ];

/// Tarihe göre sıralı kayıtların baştan kesintisiz kısmı. Hafta sonu atlanmış olabilir (en çok 3 gün ara).
List<Consultant> unbroken(List<Consultant> sorted) {
  final out = <Consultant>[];
  for (final c in sorted) {
    if (out.isNotEmpty) {
      final a = out.last.shiftDate, b = c.shiftDate;
      if (DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays > 3) break;
    }
    out.add(c);
  }
  return out;
}

/// Sabitlemede tek işlemle yazılan günler geçmişte tek satır görünsün.
List<List<HistoryEntry>> groupHistory(List<HistoryEntry> list) {
  final out = <List<HistoryEntry>>[];
  bool same(HistoryEntry a, HistoryEntry b) =>
      a.action == b.action &&
      a.name == b.name &&
      a.by == b.by &&
      a.departmentId == b.departmentId &&
      a.row['shift_type'] == b.row['shift_type'] &&
      a.at.difference(b.at).inSeconds.abs() < 5;
  for (final h in list) {
    out.isNotEmpty && same(out.last.last, h) ? out.last.add(h) : out.add([h]);
  }
  return out;
}
