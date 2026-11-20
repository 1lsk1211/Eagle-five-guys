import 'package:flutter/material.dart';

import '../theme.dart';
import '../utils/dates.dart';
import 'common.dart';

/// 선택한 날짜가 있는 한 주(일~토)를 보여주고, 화살표로 주 단위 이동
///
/// 일요일은 빨강, 토요일은 파랑, 선택한 날은 요일·날짜를
/// 같이 감싸는 감빛 알약
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    super.key,
    required this.selectedDate,
    required this.onChanged,
    this.today,
  });

  final DateTime selectedDate;
  final ValueChanged<DateTime> onChanged;

  /// 주면 선택한 날이 오늘이 아닐 때 '오늘' 버튼을 보여줌
  final DateTime? today;

  DateTime _shift(int days) =>
      DateTime(selectedDate.year, selectedDate.month, selectedDate.day + days);

  @override
  Widget build(BuildContext context) {
    final weekStart = _shift(-(selectedDate.weekday % 7));
    final days = List.generate(
      7,
      (i) => DateTime(weekStart.year, weekStart.month, weekStart.day + i),
    );

    // 둥근 카드 안에 담음 (대시보드 스타일)
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 2, 6, 10),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  container: true,
                  liveRegion: true,
                  child: Text(
                    '${selectedDate.year}년 ${selectedDate.month}월',
                    style: TextStyle(
                      color: AppColors.textStrong,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              ),
              if (today case final today? when !isSameDay(today, selectedDate))
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: TodayButton(onPressed: () => onChanged(today)),
                ),
              CircleArrowButton(
                tooltip: '이전 주',
                icon: Icons.chevron_left_rounded,
                onPressed: () => onChanged(_shift(-7)),
              ),
              CircleArrowButton(
                tooltip: '다음 주',
                icon: Icons.chevron_right_rounded,
                onPressed: () => onChanged(_shift(7)),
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
                    color: selected ? AppColors.onPrimary : weekdayColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${day.day}',
                  style: TextStyle(
                    color: selected
                        ? AppColors.onPrimary
                        : AppColors.textStrong,
                    fontSize: 17,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                    // 숫자 폭을 같게 (1과 8이 같은 폭)
                    fontFeatures: const [FontFeature.tabularFigures()],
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
