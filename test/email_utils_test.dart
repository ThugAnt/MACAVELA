import 'package:flutter_test/flutter_test.dart';
import 'package:macavela/core/email_utils.dart';

void main() {
  test('düzgün e-poçtlar qəbul olunur', () {
    expect(isValidEmail('user@example.com'), isTrue);
    expect(isValidEmail('  a.b+tag@mail.co.az  '), isTrue);
  });

  test('yanlış e-poçtlar rədd olunur', () {
    expect(isValidEmail(''), isFalse);
    expect(isValidEmail('user'), isFalse);
    expect(isValidEmail('user@'), isFalse);
    expect(isValidEmail('@example.com'), isFalse);
    expect(isValidEmail('user@example'), isFalse);
    expect(isValidEmail('user @example.com'), isFalse);
    expect(isValidEmail('a@b@c.com'), isFalse);
    expect(isValidEmail('user@.com'), isFalse);
    expect(isValidEmail('user@example..com'), isFalse);
  });
}
