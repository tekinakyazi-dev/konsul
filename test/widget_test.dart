import 'package:flutter_test/flutter_test.dart';
import 'package:konsul/data/models.dart';

void main() {
  test('tarih biçimi', () {
    expect(ymd(DateTime(2026, 1, 5)), '2026-01-05');
  });
}
