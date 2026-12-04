import 'package:flutter_test/flutter_test.dart';
import 'package:ticket_app/util/format.dart';

void main() {
  test('KST 변환과 가격 포맷', () {
    expect(formatKst(DateTime.utc(2026, 12, 4, 10, 30)), '2026.12.04(금) 19:30');
    expect(formatMinPrice(0), '무료');
    expect(formatPrice(99000), '99,000원');
  });
}
