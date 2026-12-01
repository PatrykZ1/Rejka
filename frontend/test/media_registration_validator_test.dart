import 'package:boundingbox/utils/registration_validator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Registration validator', () {
    for (final p in [
      'WA12345',
      'WA00001',
      'WA1234',
      'W123',
      'WGM12AC',
      'W1ABC',
    ]) {
      test('accepts $p', () => expect(isValidRegistration(p), isTrue));
    }
    for (final p in [
      '',
      'ABC',
      'QA12345',
      'WA00000',
      'WA0000',
      'WA1234B',
      'wa12345',
      'WA 12345',
    ]) {
      test('rejects "$p"', () => expect(isValidRegistration(p), isFalse));
    }
  });
}
