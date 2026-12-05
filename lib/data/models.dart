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
