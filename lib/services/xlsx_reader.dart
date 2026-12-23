import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// Basit ve dayanıklı .xlsx okuyucu: ilk çalışma sayfasının hücrelerini metin olarak döndürür.
/// Tarih hücreleri Excel seri sayısı olarak gelir (ör. 46385); çağıran taraf çevirir.
List<List<String>> readXlsx(List<int> bytes) {
  final zip = ZipDecoder().decodeBytes(bytes);
  String? text(String name) {
    final f = zip.findFile(name);
    if (f == null) return null;
    return utf8.decode(f.content as List<int>, allowMalformed: true);
  }

  // Paylaşılan metinler
  final shared = <String>[];
  final ss = text('xl/sharedStrings.xml');
  if (ss != null) {
    for (final si in XmlDocument.parse(ss).findAllElements('si')) {
      shared.add(si.findAllElements('t').map((t) => t.innerText).join());
    }
  }

  // Sayfaların yolları (workbook sırasıyla)
  final paths = <String>[];
  final wb = text('xl/workbook.xml');
  final rels = text('xl/_rels/workbook.xml.rels');
  if (wb != null && rels != null) {
    final relDoc = XmlDocument.parse(rels);
    for (final sh in XmlDocument.parse(wb).findAllElements('sheet')) {
      final rid = sh.attributes.where((a) => a.name.local == 'id').firstOrNull?.value;
      final target = relDoc
          .findAllElements('Relationship')
          .where((r) => r.getAttribute('Id') == rid)
          .firstOrNull
          ?.getAttribute('Target');
      if (target != null) {
        paths.add(target.startsWith('/') ? target.substring(1) : 'xl/${target.replaceFirst('./', '')}');
      }
    }
  }
  if (paths.isEmpty) paths.add('xl/worksheets/sheet1.xml');

  int colIndex(String ref) {
    var n = 0;
    for (final ch in ref.codeUnits) {
      if (ch < 65 || ch > 90) break;
      n = n * 26 + (ch - 64);
    }
    return n - 1;
  }

  List<List<String>> parseSheet(String xmlText) {
    final out = <List<String>>[];
    for (final row in XmlDocument.parse(xmlText).findAllElements('row')) {
      final cells = <int, String>{};
      var next = 0;
      for (final c in row.findElements('c')) {
        final ref = c.getAttribute('r');
        final idx = ref == null ? next : colIndex(ref);
        next = idx + 1;
        final t = c.getAttribute('t');
        String v;
        if (t == 'inlineStr') {
          v = c.findAllElements('t').map((e) => e.innerText).join();
        } else {
          final raw = c.findElements('v').firstOrNull?.innerText ?? '';
          if (t == 's') {
            final i = int.tryParse(raw);
            v = (i != null && i < shared.length) ? shared[i] : '';
          } else {
            v = raw;
          }
        }
        cells[idx] = v.trim();
      }
      if (cells.isEmpty) {
        out.add(const []);
        continue;
      }
      final maxI = cells.keys.reduce((a, b) => a > b ? a : b);
      out.add([for (var i = 0; i <= maxI; i++) cells[i] ?? '']);
    }
  return out;
  }

  // Başlığında "Tarih" geçen ilk sayfa; yoksa ilk sayfa
  List<List<String>>? first;
  for (final p in paths) {
    final x = text(p);
    if (x == null) continue;
    final t = parseSheet(x);
    first ??= t;
    final head = t.where((r) => r.any((c) => c.isNotEmpty)).firstOrNull ?? const [];
    if (head.any((c) => c.toLowerCase().replaceAll('İ', 'i').contains('tarih'))) return t;
  }
  return first ?? [];
}
