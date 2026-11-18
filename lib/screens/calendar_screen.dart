import 'package:flutter/material.dart';

import '../data/food_rows.dart';
import '../models/food_spot.dart';
import '../theme.dart';
import '../utils/dates.dart';
import '../widgets/common.dart';
import 'search_screen.dart';

/// 동그라미·알약 안 한 줄 글자용. 위아래 여백을 똑같이 나눠서 가운데에 오게
const _evenLeading = TextLeadingDistribution.even;

/// 날짜 숫자는 폭을 같게 (1과 8의 폭이 달라서 줄이 들쭉날쭉해 보이는 것 방지)
const _tabular = [FontFeature.tabularFigures()];

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    super.key,
    required this.selectedDate,
    required this.today,
    required this.onDateChanged,
    required this.seasonalSpots,
    required this.onShowDetails,
    this.scrollController,
  });

  final DateTime selectedDate;
  final DateTime today;
  final ValueChanged<DateTime> onDateChanged;

  /// 선택한 달의 제철 음식 (카테고리 필터 없음)
  final List<FoodSpot> seasonalSpots;
  final ValueChanged<FoodSpot> onShowDetails;

  /// 화면 스크롤. 캘린더 탭을 다시 누르면 맨 위로 올리는 데 씀
  final ScrollController? scrollController;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  /// 목록에서 볼 카테고리. 지도 탭 필터와는 따로 움직임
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
    // 달을 바꿔서 고른 카테고리가 없어지면 전체 보기
    final category = byCategory.containsKey(_category)
        ? _category
        : allCategory;

    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(18, 8, 18, kFloatingNavSpace),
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
          title: '${widget.selectedDate.month}월의 제철 식재료 ${spots.length}가지',
        ),
        const SizedBox(height: 10),
        if (spots.isEmpty)
          Text(
            '이번 달에 등록된 제철 음식이 없어요.',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 13,
              height: 1.5,
            ),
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
            ..._buildFolders(byCategory[category]!),
        ],
      ],
    );
  }

  List<Widget> _buildGroup(String category, List<FoodSpot> spots) => [
    Padding(
      padding: const EdgeInsets.fromLTRB(2, 10, 2, 8),
      child: Text.rich(
        TextSpan(
          children: [
            // 이모지는 글자보다 커 보여서 조금 작게
            TextSpan(
              text: '${categoryEmoji[category] ?? '🍽️'} ',
              style: const TextStyle(fontSize: 13),
            ),
            TextSpan(text: category),
            TextSpan(
              text: ' ${spots.length}',
              style: TextStyle(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        semanticsLabel: '$category ${spots.length}가지',
        style: TextStyle(
          color: AppColors.textStrong,
          fontSize: 15,
          fontWeight: FontWeight.w700,
          height: 1.3,
          leadingDistribution: _evenLeading,
        ),
      ),
    ),
    ..._buildFolders(spots),
  ];

  /// 검색과 같은 폴더 구조. 같은 큰 분류(사과, 배 …)를 한 폴더로 묶고,
  /// 폴더 누르면 지역 목록, 지역 고르면 상세
  List<Widget> _buildFolders(List<FoodSpot> spots) {
    final groups = <String, List<FoodSpot>>{};
    for (final spot in spots) {
      groups.putIfAbsent(spot.groupName, () => []).add(spot);
    }
    final month = widget.selectedDate.month;
    return [
      for (final MapEntry(key: name, value: list) in groups.entries)
        FoodFolderRow(
          key: ValueKey('calendar-folder-$name'),
          name: name,
          spots: list,
          month: month,
          onTap: () => _openFolder(name, list),
        ),
    ];
  }

  Future<void> _openFolder(String name, List<FoodSpot> spots) async {
    final spot = await Navigator.of(context).push<FoodSpot>(
      MaterialPageRoute(
        builder: (_) => SearchFolderScreen(
          name: name,
          spots: spots,
          month: widget.selectedDate.month,
          pickHint: '지역을 골라 자세히 보세요.',
        ),
      ),
    );
    if (spot != null && mounted) widget.onShowDetails(spot);
  }
}

/// 카테고리별 개수가 붙은 가로 스크롤 칩 줄
class _CategoryChips extends StatelessWidget {
  const _CategoryChips({
    required this.counts,
    required this.selected,
    required this.onSelected,
  });

  /// 보여줄 카테고리와 개수. 들어 있는 순서대로 칩을 그림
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
    // 글자 크기를 키우면 날짜 동그라미도 같이 커짐 (칸 높이 안에서)
    final circle = MediaQuery.textScalerOf(context)
        .scale(36)
        .clamp(36, 46)
        .toDouble();

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(22),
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
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Semantics(
                        container: true,
                        liveRegion: true,
                        child: Text(
                          '$year년 $month월',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textStrong,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            height: 1.2,
                            leadingDistribution: _evenLeading,
                            fontFeatures: _tabular,
                          ),
                        ),
                      ),
                    ),
                    if (!isSameDay(today, selectedDate)) ...[
                      const SizedBox(width: 8),
                      TodayButton(onPressed: () => onDateChanged(today)),
                    ],
                  ],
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
          const SizedBox(height: 6),
          Divider(height: 1, color: AppColors.divider),
          const SizedBox(height: 12),
          // 요일은 날짜 칸마다 읽어 줘서 머리글은 스크린리더에서 뺌
          ExcludeSemantics(
            child: Row(
              children: [
                for (final (index, label) in weekdayLabels.indexed)
                  Expanded(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: switch (index) {
                          0 => AppColors.sunday,
                          6 => AppColors.saturday,
                          _ => AppColors.textMuted,
                        },
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                        leadingDistribution: _evenLeading,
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
                        // 오늘은 색뿐 아니라 테두리 모양으로도 구분
                        border: isToday && !selected
                            ? Border.all(color: AppColors.accent, width: 1.5)
                            : null,
                      ),
                      child: Text(
                        '$day',
                        style: TextStyle(
                          color: selected
                              ? AppColors.onPrimary
                              : switch (date.weekday) {
                                  DateTime.sunday => AppColors.sunday,
                                  DateTime.saturday => AppColors.saturday,
                                  _ => AppColors.text,
                                },
                          fontWeight: isToday || selected
                              ? FontWeight.w800
                              : FontWeight.w500,
                          fontSize: 15,
                          height: 1.2,
                          leadingDistribution: _evenLeading,
                          fontFeatures: _tabular,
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
