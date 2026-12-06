import 'package:flutter_test/flutter_test.dart';
import 'package:macavela/core/money.dart';

void main() {
  test('Money.parse qəpiyə düzgün çevirir', () {
    expect(Money.parse('10.5').qepik, 1050);
    expect(Money.parse('10.00').qepik, 1000);
    expect(Money.parse('0.07').qepik, 7);
    expect(Money.parse('-3.07').qepik, -307);
    expect(Money.parse('12').qepik, 1200);
  });

  test('Money.toString iki onluq rəqəm və AZN göstərir', () {
    expect(const Money(1050).toString(), '10.50 AZN');
    expect(const Money(7).toString(), '0.07 AZN');
    expect(const Money(-307).toString(), '-3.07 AZN');
  });
}
