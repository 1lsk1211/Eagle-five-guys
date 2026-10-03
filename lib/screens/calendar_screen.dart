import 'package:flutter/material.dart';

import '../models/food_spot.dart';
import '../theme.dart';
import '../utils/dates.dart';
import '../widgets/common.dart';

class CalendarScreen extends StatelessWidget {
  const CalendarScreen({
    super.key,
    required this.selectedDate,
    required this.today,
    required this.onDateChanged,
    required this.seasonalSpots,
    required this.onShowDetails,
  });

  final DateTime selectedDate;
  final DateTime today;
  final ValueChanged<DateTime> onDateChanged;

  /// 선택한 달의 제철 음식(카테고리 필터 없음).
  final List<FoodSpot> seasonalSpots;
  final ValueChanged<FoodSpot> onShowDetails;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      children: [
        const PageTitle(
          title: '제철 캘린더',
          subtitle: '달력에서 계절의 맛을 한눈에 확인해 보세요.',
        ),
        const SizedBox(height: 18),
        _MonthCalendar(
          selectedDate: selectedDate,
          today: today,
          onDateChanged: onDateChanged,
        ),
        const SizedBox(height: 22),
        SectionTitle(
          title:
              '${selectedDate.month}월의 제철 식재료 ${seasonalSpots.length}가지',
        ),
        const SizedBox(height: 10),
        if (seasonalSpots.isEmpty)
          const Text(
            '이번 달에 등록된 제철 음식이 없어요.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 13),
          ),
        for (final spot in seasonalSpots)
          InfoRow(
            leading: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.categoryTile(spot.category),
                shape: BoxShape.circle,
              ),
              child: Text(spot.emoji, style: const TextStyle(fontSize: 23)),
            ),
            title: spot.name,
            subtitle: '${spot.region} · ${spot.description}',
            onTap: () => onShowDetails(spot),
          ),
      ],
    );
  }
}

class _MonthCalendar extends StatelessWidget {
  const _MonthCalendar({
    required this.selectedDate,
    required this.today,
    required this.onDateChanged,
  });

  final DateTime selectedDate;
  final DateTime today;
  final ValueChanged<DateTime> onDateChanged;

  @override
  Widget build(BuildContext context) {
    final year = selectedDate.year;
    final month = selectedDate.month;
    final dayCount = daysInMonth(year, month);
    final leadingDays = DateTime(year, month).weekday % 7;
    final totalCells = ((leadingDays + dayCount) / 7).ceil() * 7;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: cardShadow,
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: '이전 달',
                onPressed: () => onDateChanged(addMonths(selectedDate, -1)),
                icon: const Icon(Icons.chevron_left_rounded),
                color: AppColors.icon,
              ),
              Text(
                '$year년 $month월',
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              IconButton(
                tooltip: '다음 달',
                onPressed: () => onDateChanged(addMonths(selectedDate, 1)),
                icon: const Icon(Icons.chevron_right_rounded),
                color: AppColors.icon,
              ),
            ],
          ),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (final label in weekdayLabels)
                SizedBox(
                  width: 36,
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textSubtle,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalCells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisExtent: 44,
            ),
            itemBuilder: (context, index) {
              final day = index - leadingDays + 1;
              if (day < 1 || day > dayCount) return const SizedBox.shrink();
              final date = DateTime(year, month, day);
              final selected = isSameDay(date, selectedDate);
              final isToday = isSameDay(date, today);
              return GestureDetector(
                onTap: () => onDateChanged(date),
                child: Center(
                  child: Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected ? AppColors.primary : Colors.transparent,
                      shape: BoxShape.circle,
                      border: isToday && !selected
                          ? Border.all(color: AppColors.accent, width: 2)
                          : null,
                    ),
                    child: Text(
                      '$day',
                      style: TextStyle(
                        color: selected ? Colors.white : AppColors.text,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
