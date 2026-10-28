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

  DateTime _shift(int days) =>
      DateTime(selectedDate.year, selectedDate.month, selectedDate.day + days);

  @override
  Widget build(BuildContext context) {
    final weekStart = _shift(-(selectedDate.weekday % 7));
    final days = List.generate(
      7,
      (i) => DateTime(weekStart.year, weekStart.month, weekStart.day + i),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: cardShadow,
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: '이전 주',
                onPressed: () => onChanged(_shift(-7)),
                icon: const Icon(Icons.chevron_left_rounded),
                color: AppColors.icon,
              ),
              Expanded(
                child: Semantics(
                  container: true,
                  liveRegion: true,
                  child: Text(
                    '${selectedDate.year}년 ${selectedDate.month}월',
                    textAlign: TextAlign.center,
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
    final weekday = weekdayLabels[day.weekday % 7];
    final circle = MediaQuery.textScalerOf(context).scale(34);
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
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                weekday,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: day.weekday == DateTime.sunday
                      ? AppColors.accentDeep
                      : AppColors.textSubtle,
                ),
              ),
              const SizedBox(height: 4),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                // 글자 크기를 키우면 동그라미도 같이 커지도록 합니다.
                width: circle,
                height: circle,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? AppColors.primary : Colors.transparent,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${day.day}',
                  style: TextStyle(
                    color: selected ? Colors.white : AppColors.text,
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
