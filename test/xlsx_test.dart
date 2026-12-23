import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:konsul/services/xlsx_reader.dart';

void main() {
  test('örnek nöbet dosyası okunur', () {
    final t = readXlsx(File('test/fixtures/ornek.xlsx').readAsBytesSync());
    expect(t.first.take(4).toList(), ['Tarih', 'Bölüm', 'Unvan', 'Ad Soyad']);
    expect(t.length, 9);
    expect(t[1][1], 'Nefroloji');
    expect(double.parse(t[1][0]) > 40000, isTrue); // tarih seri sayı olarak
  });

  test('şablon dosyasında ilk sayfa nöbet listesi', () {
    final t = readXlsx(File('test/fixtures/sablon.xlsx').readAsBytesSync());
    // şablonun ilk sayfası "Nasıl kullanılır"; okuyucu "Tarih" başlıklı sayfayı bulmalı
    expect(t.first.first, 'Tarih');
    expect(t[1][1], 'Kardiyoloji');
  });
}
