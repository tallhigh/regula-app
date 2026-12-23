import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:regula/domain/pin_rules.dart';

void main() {
  test('a PIN has 4 to 8 digits', () {
    for (final (pin, valid) in [
      ('', false),
      ('123', false),
      ('4829', true),
      ('48291', true),
      ('48291503', true),
      ('482915037', false),
      ('48a9', false),
      ('48 9', false),
      ('-482', false),
      // Arabic digits are other characters. The keypad never gives them.
      ('٤٨٢٩', false),
    ]) {
      expect(isValidPin(utf8.encode(pin)), valid, reason: pin);
    }
  });

  test('knows the easy ones', () {
    for (final (pin, easy) in [
      // One digit only.
      ('0000', true),
      ('000000', true),
      ('99999999', true),
      // One after the other, both ways and past zero.
      ('1234', true),
      ('123456', true),
      ('12345678', true),
      ('4321', true),
      ('987654', true),
      ('7890', true),
      ('0987', true),
      ('2109', true),
      // A part that comes again.
      ('1212', true),
      ('123123', true),
      ('482482', true),
      ('48294829', true),
      ('121212', true),
      // The rest.
      ('4829', false),
      ('1235', false),
      ('1122', false),
      ('12312', false),
      ('48291', false),
      ('0001', false),
      ('482915', false),
      ('13579', false),
    ]) {
      expect(isEasyPin(utf8.encode(pin)), easy, reason: pin);
    }
  });
}
