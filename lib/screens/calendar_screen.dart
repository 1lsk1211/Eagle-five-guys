import 'package:flutter/material.dart';

import '../data/food_rows.dart';
import '../models/food_spot.dart';
import '../theme.dart';
import '../utils/dates.dart';
import '../widgets/common.dart';
import 'search_screen.dart';

typedef _Food = ({String name, List<FoodSpot> spots});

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
    // 같은 음식이 여러 지역에서 나도(낙지: 영암·장흥·신안·무안) 한 줄로 보여주고
    // 개수도 음식 종류로 셉니다.
    final byCategory = {
      for (final category in foodCategories)
        category: groupSpotsByName([
          for (final spot in spots)
            if (spot.category == category) spot,
        ]),
    }..removeWhere((_, list) => list.isEmpty);
    final foodCount = byCategory.values.fold(0, (sum, l) => sum + l.length);
    // 달을 바꿔 고른 카테고리가 없어지면 전체를 보여줍니다.
    final category = byCategory.containsKey(_category)
        ? _category
        : allCategory;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      children: [
        const PageTitle(title: '제철 캘린더', subtitle: '달력에서 계절의 맛을 한눈에 확인해 보세요.'),
        const SizedBox(height: 18),
        _MonthCalendar(
          selectedDate: widget.selectedDate,
          today: widget.today,
          onDateChanged: widget.onDateChanged,
        ),
        const SizedBox(height: 22),
        SectionTitle(
          title: '${widget.selectedDate.month}월의 제철 식재료 $foodCount가지',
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
              allCategory: foodCount,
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
            for (final food in byCategory[category]!) _buildRow(food),
        ],
      ],
    );
  }

  List<Widget> _buildGroup(String category, List<_Food> foods) => [
    Padding(
      padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
      child: Text(
        '${categoryEmoji[category] ?? '🍽️'} $category ${foods.length}',
        semanticsLabel: '$category ${foods.length}가지',
        style: const TextStyle(
          color: AppColors.text,
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
    for (final food in foods) _buildRow(food),
  ];

  /// 여러 지역에서 나는 음식은 지역 목록을 열어 고른 뒤 상세를 보여줍니다.
  Future<void> _openRegions(_Food food) async {
    final spot = await Navigator.of(context).push<FoodSpot>(
      MaterialPageRoute(
        builder: (_) => SearchFolderScreen(
          name: food.name,
          spots: food.spots,
          month: widget.selectedDate.month,
        ),
      ),
    );
    if (spot != null && mounted) widget.onShowDetails(spot);
  }

  Widget _buildRow(_Food food) {
    final spot = food.spots.first;
    if (food.spots.length == 1) return _buildSpotRow(spot);
    return InfoRow(
      leading: Container(
        width: 46,
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.categoryTile(spot.category),
          shape: BoxShape.circle,
        ),
        child: Text(spot.emoji, style: const TextStyle(fontSize: 23)),
      ),
      title: food.name,
      subtitle: food.spots.map((s) => s.region).join(' · '),
      subtitleMaxLines: 1,
      onTap: () => _openRegions(food),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.surfaceSoft,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '${food.spots.length}곳',
              semanticsLabel: '${food.spots.length}개 지역',
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.chevron),
        ],
      ),
    );
  }

  Widget _buildSpotRow(FoodSpot spot) {
    return InfoRow(
      leading: Container(
        width: 46,
        height: 46,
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
              padding: const EdgeInsets.only(right: 6),
              child: _chip(category, count, category == selected),
            ),
        ],
      ),
    );
  }

  Widget _chip(String category, int count, bool isSelected) {
    return SelectChip(
      label: '$category $count',
      selected: isSelected,
      onTap: () => onSelected(category),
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
    // 글자 크기를 키우면 날짜 동그라미도 같이 커지도록 합니다(칸 높이 안에서).
    final circle = MediaQuery.textScalerOf(context)
        .scale(36)
        .clamp(36, 46)
        .toDouble();

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 12),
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
              Semantics(
                container: true,
                liveRegion: true,
                child: Text(
                  '$year년 $month월',
                  style: const TextStyle(
                    color: AppColors.textStrong,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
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
          // 요일은 날짜 칸마다 읽어 주므로 머리글은 스크린리더에서 뺍니다.
          ExcludeSemantics(
            child: Row(
              children: [
                for (final (index, label) in weekdayLabels.indexed)
                  Expanded(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: index == 0
                            ? AppColors.accentDeep
                            : AppColors.textSubtle,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalCells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisExtent: kMinTapSize,
            ),
            itemBuilder: (context, index) {
              final day = index - leadingDays + 1;
              if (day < 1 || day > dayCount) return const SizedBox.shrink();
              final date = DateTime(year, month, day);
              final selected = isSameDay(date, selectedDate);
              final isToday = isSameDay(date, today);
              final weekday = weekdayLabels[date.weekday % 7];
              return Semantics(
                container: true,
                button: true,
                selected: selected,
                label: '$month월 $day일 $weekday요일${isToday ? ', 오늘' : ''}',
                excludeSemantics: true,
                onTap: () => onDateChanged(date),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onDateChanged(date),
                  child: Center(
                    child: Container(
                      width: circle,
                      height: circle,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.primary
                            : isToday
                            ? AppColors.accentSoft
                            : Colors.transparent,
                        shape: BoxShape.circle,
                        // 오늘은 색만이 아니라 테두리 모양으로도 구분합니다.
                        border: isToday
                            ? Border.all(color: AppColors.accent, width: 2.5)
                            : null,
                      ),
                      child: Text(
                        '$day',
                        style: TextStyle(
                          color: selected ? Colors.white : AppColors.text,
                          fontWeight: isToday || selected
                              ? FontWeight.w800
                              : FontWeight.w600,
                          fontSize: 13,
                        ),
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
