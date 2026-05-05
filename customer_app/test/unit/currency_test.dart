import 'package:flutter_test/flutter_test.dart';
import 'package:customer_app/core/utils/currency.dart';

void main() {
  group('formatCurrency', () {
    test('formats zero', () => expect(formatCurrency(0), '\$0.00'));
    test('formats whole number', () => expect(formatCurrency(5), '\$5.00'));
    test('formats decimal', () => expect(formatCurrency(1234.5), '\$1234.50'));
    test('formats negative', () => expect(formatCurrency(-9.99), '\$-9.99'));
    test('rounds correctly', () => expect(formatCurrency(1.999), '\$2.00'));
  });
}
