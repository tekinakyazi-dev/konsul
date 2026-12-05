class Department {
  final String id;
  final String name;
  final String category; // Dahili | Cerrahi | Destek
  final int sort;

  Department({required this.id, required this.name, required this.category, required this.sort});

  factory Department.fromMap(Map<String, dynamic> m) => Department(
        id: m['id'] as String,
        name: m['name'] as String,
        category: (m['category'] ?? 'Diğer') as String,
        sort: (m['sort'] ?? 999) as int,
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
    required this.updatedBy,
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
        'updated_by': updatedBy.trim(),
      };
}

String ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

const titles = ['Asistan Dr.', 'Uzm. Dr.', 'Dr. Öğr. Üyesi', 'Doç. Dr.', 'Prof. Dr.'];
const shiftTypes = ['24 Saat', 'Gündüz', 'Gece', 'Mesai Dışı', 'İcap'];
const categories = ['Dahili', 'Cerrahi', 'Destek'];
