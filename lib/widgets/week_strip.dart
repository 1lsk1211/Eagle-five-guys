import 'package:flutter/material.dart';

import '../theme.dart';
import '../utils/dates.dart';

/// 선택한 날짜가 속한 한 주(일~토)를 보여주고, 화살표로 주 단위 이동합니다.
///
/// 디자인 시안처럼 일요일은 빨강, 토요일은 파랑으로, 선택한 날은 요일과 날짜를
/// 함께 감싸는 감빛 알약으로 보여줍니다.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    super.key,
    required this.selectedDate,
    required this.onChanged,
  });

  final DateTime selectedDate;
  final ValueChanged<DateTime> onChanged;

  DateTime _shift(int days) => DateTime(
    selectedDate.year,
    selectedDate.month,
    selectedDate.day + days,
  );

  @override
  Widget build(BuildContext context) {
    final weekStart = _shift(-(selectedDate.weekday % 7));
    final days = List.generate(
      7,
      (i) => DateTime(weekStart.year, weekStart.month, weekStart.day + i),
    );

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                container: true,
                liveRegion: true,
                child: Text(
                  '${selectedDate.year}년 ${selectedDate.month}월',
                  style: const TextStyle(
                    color: AppColors.textStrong,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: '이전 주',
              onPressed: () => onChanged(_shift(-7)),
              icon: const Icon(Icons.chevron_left_rounded),
              color: AppColors.icon,
            ),
            IconButton(
              tooltip: '다음 주',
              onPressed: () => onChanged(_shift(7)),
              icon: const Icon(Icons.chevron_right_rounded),
              color: AppColors.icon,
            ),
          ],
        ),
        Row(
          children: [
            for (final day in days)
              Expanded(
                child: _DayCell(
                  day: day,
                  selected: isSameDay(day, selectedDate),
                  onTap: () => onChanged(day),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.selected,
    required this.onTap,
  });

  final DateTime day;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final weekday = weekdayLabels[day.weekday % 7];
    final weekdayColor = switch (day.weekday) {
      DateTime.sunday => AppColors.sunday,
      DateTime.saturday => AppColors.saturday,
      _ => AppColors.textMuted,
    };
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: '${day.month}월 ${day.day}일 $weekday요일',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  weekday,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : weekdayColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${day.day}',
                  style: TextStyle(
                    color: selected ? Colors.white : AppColors.textStrong,
                    fontSize: 17,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
