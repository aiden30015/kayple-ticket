import 'package:intl/intl.dart';

final _won = NumberFormat('#,###');

String formatPrice(int price) => price == 0 ? '무료' : '${_won.format(price)}원';

String formatMinPrice(int price) => price == 0 ? '무료' : '${_won.format(price)}원~';

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

/// UTC 시각을 기기 시간대와 무관하게 KST(UTC+9)로 표시.
DateTime toKst(DateTime t) => t.toUtc().add(const Duration(hours: 9));

String formatKst(DateTime? t) {
  if (t == null) return '-';
  final k = toKst(t);
  String two(int v) => v.toString().padLeft(2, '0');
  return '${k.year}.${two(k.month)}.${two(k.day)}(${_weekdays[k.weekday - 1]}) '
      '${two(k.hour)}:${two(k.minute)}';
}

String formatCountdown(int seconds) {
  final m = seconds ~/ 60;
  final s = seconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

const categories = <(String, String)>[
  ('', '전체'),
  ('CONCERT', '콘서트'),
  ('MUSICAL', '뮤지컬'),
  ('EXHIBITION', '전시'),
  ('SPORTS', '스포츠'),
];
