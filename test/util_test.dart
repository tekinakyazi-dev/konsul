import 'package:flutter_test/flutter_test.dart';
import 'package:konsul/util.dart';

void main() {
  test('telefon gösterimi', () {
    expect(formatPhone('05001234567'), '0500 123 45 67');
    expect(formatPhone('5001234567'), '0500 123 45 67');
    expect(formatPhone('0(500) 123-45-67'), '0500 123 45 67');
    expect(formatPhone('+90 500 123 45 67'), '+90 500 123 45 67');
    expect(formatPhone('4412'), '4412');
    expect(formatPhone(''), '');
  });
}
