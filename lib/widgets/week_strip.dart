import 'package:flutter/material.dart';

import '../theme.dart';
import '../utils/dates.dart';

/// 선택한 날짜가 속한 한 주(일~토)를 보여주고, 화살표로 주 단위 이동합니다.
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

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: cardShadow,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: '이전 주',
            onPressed: () => onChanged(_shift(-7)),
            icon: const Icon(Icons.chevron_left_rounded),
            color: AppColors.icon,
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  '${selectedDate.year}년 ${selectedDate.month}월',
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 7),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    for (final day in days)
                      _DayCell(
                        day: day,
                        selected: isSameDay(day, selectedDate),
                        onTap: () => onChanged(day),
                      ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '다음 주',
            onPressed: () => onChanged(_shift(7)),
            icon: const Icon(Icons.chevron_right_rounded),
            color: AppColors.icon,
          ),
        ],
      ),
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
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        children: [
          Text(
            weekdayLabels[day.weekday % 7],
            style: const TextStyle(fontSize: 10, color: AppColors.textSubtle),
          ),
          const SizedBox(height: 3),
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : Colors.transparent,
              shape: BoxShape.circle,
            ),
            child: Text(
              '${day.day}',
              style: TextStyle(
                color: selected ? Colors.white : AppColors.text,
                fontSize: 13,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
