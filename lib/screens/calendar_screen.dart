import 'package:flutter/material.dart';

import '../data/food_rows.dart';
import '../models/food_spot.dart';
import '../theme.dart';
import '../utils/dates.dart';
import '../widgets/common.dart';

class CalendarScreen extends StatefulWidget {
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
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  /// 목록에서 볼 카테고리. 지도 탭의 카테고리 필터와는 따로 움직입니다.
  String _category = allCategory;

  @override
  Widget build(BuildContext context) {
    final spots = widget.seasonalSpots;
    final byCategory = {
      for (final category in foodCategories)
        category: [
          for (final spot in spots)
            if (spot.category == category) spot,
        ],
    }..removeWhere((_, list) => list.isEmpty);
    // 달을 바꿔 고른 카테고리가 없어지면 전체를 보여줍니다.
    final category = byCategory.containsKey(_category)
        ? _category
        : allCategory;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      children: [
        const PageTitle(
          title: '제철 캘린더',
          subtitle: '달력에서 계절의 맛을 한눈에 확인해 보세요.',
        ),
        const SizedBox(height: 18),
        _MonthCalendar(
          selectedDate: widget.selectedDate,
          today: widget.today,
          onDateChanged: widget.onDateChanged,
        ),
        const SizedBox(height: 22),
        SectionTitle(
          title: '${widget.selectedDate.month}월의 제철 식재료 ${spots.length}가지',
        ),
        const SizedBox(height: 10),
        if (spots.isEmpty)
          const Text(
            '이번 달에 등록된 제철 음식이 없어요.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 13),
          )
        else ...[
          _CategoryChips(
            counts: {
              allCategory: spots.length,
              for (final MapEntry(:key, :value) in byCategory.entries)
                key: value.length,
            },
            selected: category,
            onSelected: (value) => setState(() => _category = value),
          ),
          const SizedBox(height: 14),
          if (category == allCategory)
            for (final MapEntry(key: name, value: list) in byCategory.entries)
              ..._buildGroup(name, list)
          else
            for (final spot in byCategory[category]!) _buildRow(spot),
        ],
      ],
    );
  }

  List<Widget> _buildGroup(String category, List<FoodSpot> spots) => [
    Padding(
      padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
      child: Text(
        '${categoryEmoji[category] ?? '🍽️'} $category ${spots.length}',
        style: const TextStyle(
          color: AppColors.text,
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
    for (final spot in spots) _buildRow(spot),
  ];

  Widget _buildRow(FoodSpot spot) {
    return InfoRow(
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
      onTap: () => widget.onShowDetails(spot),
    );
  }
}

/// 카테고리별 개수가 붙은 가로 스크롤 칩 줄.
class _CategoryChips extends StatelessWidget {
  const _CategoryChips({
    required this.counts,
    required this.selected,
    required this.onSelected,
  });

  /// 보여줄 카테고리와 개수. 들어 있는 순서대로 칩을 그립니다.
  final Map<String, int> counts;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final MapEntry(key: category, value: count) in counts.entries)
            Padding(
              padding: const EdgeInsets.only(right: 7),
              child: _chip(category, count, category == selected),
            ),
        ],
      ),
    );
  }

  Widget _chip(String category, int count, bool isSelected) {
    return Material(
      color: isSelected ? AppColors.surfaceSoft : Colors.white,
      shape: StadiumBorder(
        side: BorderSide(
          color: isSelected ? AppColors.primary : AppColors.border,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => onSelected(category),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          child: Text(
            '$category $count',
            style: TextStyle(
              color: isSelected ? AppColors.primary : AppColors.textMuted,
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ),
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
