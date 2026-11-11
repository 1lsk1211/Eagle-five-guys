DateTime dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

/// [months]만큼 이동. 31일 → 2월처럼 없는 날짜는 그 달 마지막 날로
DateTime addMonths(DateTime date, int months) {
  final firstOfMonth = DateTime(date.year, date.month + months);
  final lastDay = daysInMonth(firstOfMonth.year, firstOfMonth.month);
  final day = date.day > lastDay ? lastDay : date.day;
  return DateTime(firstOfMonth.year, firstOfMonth.month, day);
}

const weekdayLabels = ['일', '월', '화', '수', '목', '금', '토'];
