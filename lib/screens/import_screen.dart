import 'dart:convert';

import 'package:excel/excel.dart' as xl;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../data/models.dart';
import '../data/repo.dart';
import '../util.dart';
import '../widgets/common.dart';

/// Excel (.xlsx) veya CSV dosyasından toplu nöbet listesi yükleme.
/// Sütunlar (başlık satırıyla, sırası önemsiz):
///   Tarih | Bölüm | Unvan | Ad Soyad | Telefon | Dahili | Nöbet | Not
class ImportScreen extends StatefulWidget {
  const ImportScreen({super.key, required this.departments});
  final List<Department> departments;

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _Parsed {
  _Parsed(this.line, this.c, this.error, this.deptName);
  final int line;
  final Consultant? c;
  final String? error;
  final String deptName;
}

const sampleCsv = 'Tarih;Bölüm;Unvan;Ad Soyad;Telefon;Dahili;Nöbet;Not\n'
    '24.12.2026;Kardiyoloji;Asistan Dr.;Elif Kaya;0532 111 22 33;4512;24 Saat;\n'
    '24.12.2026;Nefroloji;Uzm. Dr.;Murat Demir;0533 222 44 55;;İcap;Gece icapçı\n';

class _ImportScreenState extends State<ImportScreen> {
  String? _file;
  List<_Parsed> _rows = [];
  bool _busy = false;
  String? _error;

  // ---------- eşleştirme yardımcıları ----------
  late final Map<String, Department> _byNorm = {for (final d in widget.departments) norm(d.name): d};

  Department? _matchDept(String raw) {
    final q = norm(raw.trim());
    if (q.isEmpty) return null;
    final exact = _byNorm[q];
    if (exact != null) return exact;
    final cands = widget.departments.where((d) {
      final n = norm(d.name);
      return n.startsWith(q) || n.contains(q) || q.contains(n);
    }).toList()
      ..sort((a, b) => a.name.length.compareTo(b.name.length));
    return cands.isEmpty ? null : cands.first;
  }

  String _matchFrom(List<String> options, String raw, String fallback) {
    final q = norm(raw.trim());
    if (q.isEmpty) return fallback;
    for (final o in options) {
      if (norm(o) == q || norm(o).replaceAll('.', '') == q.replaceAll('.', '')) return o;
    }
    for (final o in options) {
      if (norm(o).startsWith(q) || q.startsWith(norm(o).replaceAll('.', ''))) return o;
    }
    return fallback;
  }

  DateTime? _parseDate(String s) {
    s = s.trim();
    if (s.isEmpty) return null;
    final serial = double.tryParse(s.replaceAll(',', '.'));
    if (serial != null && serial > 30000 && serial < 80000) {
      return DateTime(1899, 12, 30).add(Duration(days: serial.floor()));
    }
    final m = RegExp(r'^(\d{1,2})[./-](\d{1,2})[./-](\d{2,4})').firstMatch(s);
    if (m != null) {
      var y = int.parse(m[3]!);
      if (y < 100) y += 2000;
      return DateTime(y, int.parse(m[2]!), int.parse(m[1]!));
    }
    final iso = DateTime.tryParse(s.split(' ').first.split('T').first);
    return iso == null ? null : DateTime(iso.year, iso.month, iso.day);
  }

  int? _col(List<String> header, List<String> keys) {
    for (var i = 0; i < header.length; i++) {
      final h = norm(header[i]);
      if (keys.any((k) => h.contains(k))) return i;
    }
    return null;
  }

  // ---------- dosya okuma ----------
  Future<void> _pick() async {
    setState(() => _error = null);
    try {
      final r = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'csv', 'txt'],
        withData: true,
      );
      final f = r?.files.single;
      if (f == null || f.bytes == null) return;
      final table = f.name.toLowerCase().endsWith('.xlsx') ? _readXlsx(f.bytes!) : _readCsv(f.bytes!);
      setState(() {
        _file = f.name;
        _rows = _parse(table);
        if (_rows.isEmpty) _error = 'Dosyada okunabilir satır bulunamadı.';
      });
    } catch (e) {
      setState(() => _error = 'Dosya okunamadı: $e');
    }
  }

  List<List<String>> _readXlsx(List<int> bytes) {
    final book = xl.Excel.decodeBytes(bytes);
    final sheet = book.tables.values.first;
    String cell(xl.Data? d) {
      final v = d?.value;
      if (v == null) return '';
      if (v is xl.DateCellValue) return '${v.day}.${v.month}.${v.year}';
      if (v is xl.DateTimeCellValue) return '${v.day}.${v.month}.${v.year}';
      return v.toString().trim();
    }

    return [for (final row in sheet.rows) row.map(cell).toList()];
  }

  List<List<String>> _readCsv(List<int> bytes) {
    var text = utf8.decode(bytes, allowMalformed: true);
    if (text.startsWith('\uFEFF')) text = text.substring(1);
    final lines = const LineSplitter().convert(text).where((l) => l.trim().isNotEmpty).toList();
    if (lines.isEmpty) return [];
    final sep = ';'.allMatches(lines.first).length >= ','.allMatches(lines.first).length ? ';' : ',';
    List<String> split(String l) {
      final out = <String>[];
      final b = StringBuffer();
      var q = false;
      for (var i = 0; i < l.length; i++) {
        final ch = l[i];
        if (ch == '"') {
          if (q && i + 1 < l.length && l[i + 1] == '"') {
            b.write('"');
            i++;
          } else {
            q = !q;
          }
        } else if (ch == sep && !q) {
          out.add(b.toString().trim());
          b.clear();
        } else {
          b.write(ch);
        }
      }
      out.add(b.toString().trim());
      return out;
    }

    return lines.map(split).toList();
  }

  List<_Parsed> _parse(List<List<String>> t) {
    if (t.isEmpty) return [];
    final header = t.first;
    final cDate = _col(header, ['tarih', 'gun', 'date']);
    final cDept = _col(header, ['bolum', 'klinik', 'anabilim', 'brans']);
    final cTitle = _col(header, ['unvan']);
    final cName = _col(header, ['ad soyad', 'adsoyad', 'hekim', 'isim', 'ad']);
    final cPhone = _col(header, ['telefon', 'tel', 'gsm', 'cep']);
    final cExt = _col(header, ['dahili', 'bip', 'ic hat']);
    final cShift = _col(header, ['nobet', 'vardiya', 'tur']);
    final cNote = _col(header, ['not', 'aciklama']);
    if (cDate == null || cDept == null || cName == null) {
      _error = 'Başlık satırında en az "Tarih", "Bölüm" ve "Ad Soyad" sütunları olmalı.';
      return [];
    }
    String at(List<String> r, int? i) => (i == null || i >= r.length) ? '' : r[i];

    final out = <_Parsed>[];
    for (var i = 1; i < t.length; i++) {
      final r = t[i];
      if (r.every((x) => x.trim().isEmpty)) continue;
      final date = _parseDate(at(r, cDate));
      final dept = _matchDept(at(r, cDept));
      final name = at(r, cName).trim();
      final phone = at(r, cPhone).trim();
      final ext = at(r, cExt).trim();
      String? err;
      if (date == null) {
        err = 'Tarih okunamadı';
      } else if (dept == null) {
        err = '"${at(r, cDept)}" bölümü bulunamadı';
      } else if (name.length < 3) {
        err = 'Ad soyad eksik';
      } else if (phone.isEmpty && ext.isEmpty) {
        err = 'Telefon veya dahili yok';
      }
      out.add(_Parsed(
        i + 1,
        err != null
            ? null
            : Consultant(
                departmentId: dept!.id,
                name: name,
                title: _matchFrom(titles, at(r, cTitle), 'Asistan Dr.'),
                phone: phone,
                extension: ext,
                shiftDate: date!,
                shiftType: _matchFrom(shiftTypes, at(r, cShift), '24 Saat'),
                note: at(r, cNote).trim(),
              ),
        err,
        dept?.name ?? at(r, cDept),
      ));
    }
    return out;
  }

  Future<void> _upload() async {
    final ok = _rows.where((r) => r.c != null).map((r) => r.c!).toList();
    if (ok.isEmpty) return;
    setState(() => _busy = true);
    try {
      await Repo.instance.insertMany(ok);
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${ok.length} nöbet kaydı yüklendi')));
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(trError(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final good = _rows.where((r) => r.c != null).length;
    final bad = _rows.length - good;
    final df = DateFormat('d MMM', 'tr_TR');

    return Scaffold(
      appBar: AppBar(title: const Text('Toplu nöbet yükle')),
      bottomNavigationBar: good == 0
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  onPressed: _busy ? null : _upload,
                  icon: const Icon(Icons.cloud_upload_rounded),
                  label: Text(_busy ? 'Yükleniyor…' : '$good kaydı yükle${bad > 0 ? ' ($bad hatalı atlanacak)' : ''}'),
                ),
              ),
            ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                  Row(spacing: 12, children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(color: const Color(0xFF1D6F42), borderRadius: BorderRadius.circular(14)),
                      child: const Icon(Icons.table_view_rounded, color: Colors.white),
                    ),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Excel veya CSV dosyası',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                        Text('Aylık nöbet çizelgesini tek seferde yükleyin.',
                            style: TextStyle(color: cs.onSurfaceVariant)),
                      ]),
                    ),
                  ]),
                  Text('İlk satır başlık olmalı. Sütunlar (sırası önemsiz):',
                      style: TextStyle(color: cs.onSurfaceVariant)),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final c in ['Tarih *', 'Bölüm *', 'Ad Soyad *', 'Unvan', 'Telefon', 'Dahili', 'Nöbet', 'Not'])
                      Chip(label: Text(c), visualDensity: VisualDensity.compact),
                  ]),
                  Text(
                    'Tarih: 24.12.2026 gibi. Bölüm adı listedeki gibi ya da kısaltılmış olabilir (ör. "Nefro"). '
                    'Nöbet: 24 Saat, Gündüz, Gece, Mesai Dışı, İcap. Boş bırakılırsa 24 Saat.',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                  ),
                  Row(spacing: 10, children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _pick,
                        icon: const Icon(Icons.upload_file_rounded),
                        label: Text(_file == null ? 'Dosya seç' : 'Başka dosya seç'),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(const ClipboardData(text: sampleCsv));
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Örnek tablo kopyalandı; Excel\'e yapıştırabilirsiniz')));
                      },
                      icon: const Icon(Icons.content_copy_rounded),
                      label: const Text('Örnek'),
                    ),
                  ]),
                ]),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(_error!, style: TextStyle(color: cs.error, fontWeight: FontWeight.w700)),
              ),
            if (_rows.isNotEmpty) ...[
              SectionLabel(_file ?? 'Önizleme',
                  trailing: Text('$good hazır · $bad hatalı',
                      style: TextStyle(color: bad > 0 ? cs.error : cs.onSurfaceVariant, fontWeight: FontWeight.w700))),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(children: [
                  for (var i = 0; i < _rows.length && i < 300; i++) ...[
                    if (i > 0) const Divider(),
                    Builder(builder: (_) {
                      final r = _rows[i];
                      final c = r.c;
                      return ListTile(
                        dense: true,
                        leading: Icon(c == null ? Icons.error_rounded : Icons.check_circle_rounded,
                            color: c == null ? cs.error : const Color(0xFF16A34A)),
                        title: Text(c == null ? 'Satır ${r.line}: ${r.error}' : '${c.title} ${c.name}',
                            style: TextStyle(fontWeight: FontWeight.w700, color: c == null ? cs.error : null)),
                        subtitle: Text(c == null
                            ? r.deptName
                            : '${df.format(c.shiftDate)} · ${r.deptName} · ${c.shiftType}'
                                '${c.phone.isEmpty ? '' : ' · ${c.phone}'}'),
                      );
                    }),
                  ],
                ]),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}
