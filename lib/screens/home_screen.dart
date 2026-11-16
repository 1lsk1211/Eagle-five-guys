import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/food_spot.dart';
import '../theme.dart';
import '../utils/dates.dart';
import '../widgets/common.dart';
import '../widgets/week_strip.dart';

/// 홈 탭. 위에서부터 주간 캘린더 → AI 제철 도우미 → 식단·근처 제철 → 숫자 요약 → 오늘의 제철 → 이달에 끝나요
///
/// 연회색 바탕 위에 둥근 카드로 나눠 담는 대시보드 스타일
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.selectedDate,
    required this.onDateChanged,
    this.today,
    required this.seasonalSpots,
    required this.onShowDetails,
    required this.onOpenCalendar,
    required this.onAskChef,
    this.lastMonthCount,
    this.onOpenMealPlan,
    this.mealPlanHint,
    this.onOpenNearby,
    this.nearbyHint,
    this.scrollController,
    this.shuffleSeed = 0,
  });

  /// "오늘의 제철"에 한 번에 보여줄 개수. 넘으면 무작위로 이만큼만
  static const maxSeasonCards = 8;

  /// "이달에 끝나요"에 처음 보여줄 개수. 넘으면 무작위로 이만큼만 (더 보기로 펼침)
  static const maxEndingCards = 3;

  final DateTime selectedDate;
  final ValueChanged<DateTime> onDateChanged;

  /// 오늘 날짜. 주면 다른 날을 볼 때 '오늘' 버튼이 생김
  final DateTime? today;

  /// 선택한 달의 제철 음식 (카테고리 필터 없음)
  final List<FoodSpot> seasonalSpots;
  final ValueChanged<FoodSpot> onShowDetails;
  final VoidCallback onOpenCalendar;

  /// AI 제철 셰프에게 보낸 질문
  final ValueChanged<String> onAskChef;

  /// 지난달 제철 음식 수 (큰 분류 기준). "지난달보다 +N"에 씀
  final int? lastMonthCount;

  /// "제철 식단 짜기" 카드 누를 때. 없으면 카드 숨김
  final VoidCallback? onOpenMealPlan;

  /// 식단 카드에 보여줄 한 줄 (마지막 추천 메뉴 등)
  final String? mealPlanHint;

  /// "근처 제철" 카드 누를 때. 없으면 카드 숨김
  final VoidCallback? onOpenNearby;

  /// 근처 카드에 보여줄 한 줄 (가장 가까운 제철 음식 등)
  final String? nearbyHint;

  /// 화면 스크롤. 홈 탭을 다시 누르면 맨 위로 올리는 데 씀
  final ScrollController? scrollController;

  /// 무작위로 고를 때 쓰는 값. 앱을 켤 때마다 달라지고, 켜 둔 동안은 같아서
  /// 화면이 다시 그려져도 목록이 안 바뀜
  final int shuffleSeed;

  @override
  Widget build(BuildContext context) {
    final month = selectedDate.month;
    final seasonal = uniqueByGroup(seasonalSpots);
    final nextMonth = month % 12 + 1;
    // 이번 달까지만 제철이고 다음 달엔 끝나는 음식
    final ending = [
      for (final spot in seasonal)
        if (!spot.isInSeason(nextMonth)) spot,
    ];
    final daysLeft = daysInMonth(selectedDate.year, month) - selectedDate.day;
    // 많으면 섞어서 앞에서부터 몇 개만 보여줌 (달마다 다른 순서)
    final seasonPicks = shuffledIfOver(
      seasonal,
      maxSeasonCards,
      shuffleSeed + month,
    ).take(maxSeasonCards).toList();
    final hasMoreSeasonal = seasonal.length > seasonPicks.length;
    final endingOrder = shuffledIfOver(
      ending,
      maxEndingCards,
      shuffleSeed + month,
    );

    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, kFloatingNavSpace),
      children: [
        WeekStrip(
          selectedDate: selectedDate,
          today: today,
          onChanged: onDateChanged,
        ),
        const SizedBox(height: 12),
        _AiChefCard(onAsk: onAskChef),
        const SizedBox(height: 12),
        if (onOpenMealPlan case final open?) ...[
          _MealPlanCard(hint: mealPlanHint, onOpen: open),
          const SizedBox(height: 12),
        ],
        if (onOpenNearby case final open?) ...[
          _EntryCard(
            cardKey: const ValueKey('nearby-card'),
            emoji: '📍',
            title: '근처 제철',
            subtitle: nearbyHint ?? '내 위치에서 가까운 산지의 제철 음식을 찾아요',
            onOpen: open,
          ),
          const SizedBox(height: 12),
        ],
        // 숫자 요약 카드 두 개 나란히
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _CountCard(
                  count: seasonal.length,
                  lastMonth: lastMonthCount,
                  onOpen: onOpenCalendar,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _EndingSummaryCard(
                  count: ending.length,
                  daysLeft: daysLeft,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          padding: const EdgeInsets.fromLTRB(16, 6, 6, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionTitle(
                title: '오늘의 제철',
                action: '전체 ${seasonal.length}',
                onAction: onOpenCalendar,
              ),
              const SizedBox(height: 4),
              if (seasonal.isEmpty)
                const _EmptyText('이번 달에 등록된 제철 음식이 없어요.')
              else
                SizedBox(
                  height: 154,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(right: 10),
                    itemCount: seasonPicks.length + (hasMoreSeasonal ? 1 : 0),
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, index) =>
                        index == seasonPicks.length
                        ? _SeeAllCard(
                            count: seasonal.length,
                            onTap: onOpenCalendar,
                          )
                        : _SeasonCard(
                            spot: seasonPicks[index],
                            onTap: () => onShowDetails(seasonPicks[index]),
                          ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Semantics(
                    container: true,
                    header: true,
                    child: Text(
                      '이달에 끝나요',
                      style: TextStyle(
                        color: AppColors.textStrong,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (ending.isNotEmpty)
                    _Badge(daysLeft == 0 ? '오늘까지' : '$daysLeft일 남음'),
                ],
              ),
              const SizedBox(height: 12),
              if (ending.isEmpty)
                const _EmptyText('이번 달에 끝나는 제철 음식이 없어요.')
              else
                _EndingList(
                  // 달이 바뀌면 다시 접힌 상태로
                  key: ValueKey(month),
                  spots: endingOrder,
                  limit: maxEndingCards,
                  onShowDetails: onShowDetails,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// [limit]보다 많을 때만 섞어서 돌려줌 (같은 [seed]면 같은 순서).
/// 적으면 원래 순서 그대로
List<FoodSpot> shuffledIfOver(List<FoodSpot> spots, int limit, int seed) =>
    spots.length <= limit ? spots : (spots.toList()..shuffle(math.Random(seed)));

/// "이달에 끝나요" 목록. 한 줄에 하나씩, [limit]개까지만 보여주고 나머지는 "더 보기"
class _EndingList extends StatefulWidget {
  const _EndingList({
    super.key,
    required this.spots,
    required this.limit,
    required this.onShowDetails,
  });

  final List<FoodSpot> spots;
  final int limit;
  final ValueChanged<FoodSpot> onShowDetails;

  @override
  State<_EndingList> createState() => _EndingListState();
}

class _EndingListState extends State<_EndingList> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final spots = widget.spots;
    final hidden = spots.length - widget.limit;
    final shown = _expanded ? spots : spots.take(widget.limit);
    return Column(
      children: [
        for (final spot in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _EndingCard(
              spot: spot,
              onTap: () => widget.onShowDetails(spot),
            ),
          ),
        if (hidden > 0)
          TextButton.icon(
            key: const ValueKey('ending-more'),
            onPressed: () => setState(() => _expanded = !_expanded),
            icon: Icon(
              _expanded
                  ? Icons.expand_less_rounded
                  : Icons.expand_more_rounded,
              size: 18,
            ),
            iconAlignment: IconAlignment.end,
            label: Text(_expanded ? '접기' : '$hidden개 더 보기'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primaryDeep,
              minimumSize: const Size.fromHeight(kMinTapSize),
              textStyle: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
      ],
    );
  }
}

/// "오늘의 제철" 맨 끝 칸: 전체 목록(캘린더)으로 가기
class _SeeAllCard extends StatelessWidget {
  const _SeeAllCard({required this.count, required this.onTap});

  /// 이번 달 제철 음식 전체 수
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: '이번 달 제철 전체 $count개 보기',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        key: const ValueKey('season-see-all'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: 108,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 100,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.surfaceSoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  color: AppColors.primary,
                  size: 28,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '전체 보기',
                style: TextStyle(
                  color: AppColors.textStrong,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$count개',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "이번 달 제철 N가지 · 지난달보다 ±k" 숫자 카드
class _CountCard extends StatelessWidget {
  const _CountCard({
    required this.count,
    required this.lastMonth,
    required this.onOpen,
  });

  final int count;

  /// 지난달 제철 음식 수. 모르면 null이라 비교 배지 숨김
  final int? lastMonth;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final diff = lastMonth == null ? null : count - lastMonth!;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 6, 4, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '이번 달 제철',
                  style: TextStyle(
                    color: AppColors.textStrong,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              CircleArrowButton(tooltip: '제철 캘린더 보기', onPressed: onOpen),
            ],
          ),
          const SizedBox(height: 4),
          _BigNumber(count, color: AppColors.textStrong),
          if (diff != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: diff >= 0
                        ? AppColors.successSoft
                        : AppColors.neutralSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    diff >= 0 ? '+$diff' : '$diff',
                    style: TextStyle(
                      color: diff >= 0
                          ? AppColors.successDeep
                          : AppColors.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    '지난달보다',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// 감빛 요약 카드: "곧 끝나는 제철 N가지 · D-k"
class _EndingSummaryCard extends StatelessWidget {
  const _EndingSummaryCard({required this.count, required this.daysLeft});

  final int count;
  final int daysLeft;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          // 글자 있는 왼쪽은 진하게, 오른쪽 위만 밝게 (흰 글자 잘 보이게)
          begin: Alignment.centerLeft,
          end: Alignment.topRight,
          colors: [AppColors.warm, AppColors.warmStrong],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '곧 끝나는 제철',
            style: TextStyle(
              color: AppColors.warmInk,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          _BigNumber(count, color: AppColors.warmInk),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              daysLeft == 0 ? '오늘까지' : 'D-$daysLeft',
              style: const TextStyle(
                color: Color(0xFFA8380B),
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// `32가지`처럼 큰 숫자 + 작은 단위
class _BigNumber extends StatelessWidget {
  const _BigNumber(this.value, {required this.color});

  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$value',
            style: const TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
            ),
          ),
          const TextSpan(
            text: '가지',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
        ],
      ),
      style: TextStyle(color: color),
    );
  }
}

/// 같은 큰 분류(사과, 배 …)는 처음 나온 하나만 남김
List<FoodSpot> uniqueByGroup(List<FoodSpot> spots) {
  final seen = <String>{};
  return [
    for (final spot in spots)
      if (seen.add(spot.groupName)) spot,
  ];
}

class _EmptyText extends StatelessWidget {
  const _EmptyText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        text,
        style: TextStyle(color: AppColors.textMuted, fontSize: 13),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.accentSoft,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.primaryDeep,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// "오늘의 제철" 가로 카드. 타일 안에 음식 이모지를 크게
class _SeasonCard extends StatelessWidget {
  const _SeasonCard({required this.spot, required this.onTap});

  final FoodSpot spot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: '${spot.groupName}, ${spot.place}',
      hint: '자세히 보기',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: 108,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 100,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.categoryTile(spot.category),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(spot.emoji, style: const TextStyle(fontSize: 42)),
              ),
              const SizedBox(height: 10),
              Text(
                spot.groupName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textStrong,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                spot.place,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "이달에 끝나요" 카드 (한 줄에 하나)
class _EndingCard extends StatelessWidget {
  const _EndingCard({required this.spot, required this.onTap});

  final FoodSpot spot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: '${spot.groupName}, ${spot.place}, 이달에 제철이 끝나요',
      hint: '자세히 보기',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: AppColors.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.categoryTile(spot.category),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(spot.emoji, style: const TextStyle(fontSize: 24)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        spot.groupName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.textStrong,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${spot.place} · 제철 ${spot.seasonRangeLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const _Badge('이달까지'),
                const SizedBox(width: 2),
                Icon(Icons.chevron_right_rounded, color: AppColors.chevron),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "AI 제철 도우미" 입력 카드. 보낸 질문은 [onAsk]로 넘김
class _AiChefCard extends StatefulWidget {
  const _AiChefCard({required this.onAsk});

  final ValueChanged<String> onAsk;

  @override
  State<_AiChefCard> createState() => _AiChefCardState();
}

class _AiChefCardState extends State<_AiChefCard> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final question = _controller.text.trim();
    if (question.isEmpty) return;
    FocusScope.of(context).unfocus();
    _controller.clear();
    widget.onAsk(question);
  }

  @override
  Widget build(BuildContext context) {
    // MY 알림 카드처럼 감빛 그라데이션 + 흰 글자 강조 카드
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          // 글자 있는 왼쪽은 진하게, 오른쪽 위만 밝게 (흰 글자 잘 보이게)
          begin: Alignment.centerLeft,
          end: Alignment.topRight,
          colors: [AppColors.warm, AppColors.warmStrong],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome, color: AppColors.warmInk, size: 15),
              SizedBox(width: 5),
              Text(
                'AI 제철 도우미',
                style: TextStyle(
                  color: AppColors.warmInk,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '오늘 제철 재료로\n뭐 해 먹을까요?',
            style: TextStyle(
              color: AppColors.warmInk,
              fontSize: 21,
              fontWeight: FontWeight.w800,
              height: 1.3,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 14),
          _buildInput(),
        ],
      ),
    );
  }

  Widget _buildInput() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 0, 2, 0),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.accentSoftBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.send,
              textAlignVertical: TextAlignVertical.center,
              onSubmitted: (_) => _submit(),
              style: TextStyle(color: AppColors.textStrong, fontSize: 14),
              cursorColor: AppColors.primary,
              decoration: InputDecoration(
                hintText: '재료나 상황을 말해 주세요',
                hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 14),
                border: InputBorder.none,
                isDense: true,
                // 입력칸 자체도 48 높이로 눌리게
                constraints: const BoxConstraints(minHeight: kMinTapSize),
              ),
            ),
          ),
          // 보이는 버튼은 42, 누르는 영역은 48
          IconButton(
            tooltip: '보내기',
            onPressed: _submit,
            icon: const Icon(Icons.arrow_upward_rounded, size: 22),
            style: IconButton.styleFrom(
              foregroundColor: AppColors.onPrimary,
              backgroundColor: AppColors.primary,
              fixedSize: const Size(42, 42),
              minimumSize: const Size(42, 42),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "제철 식단 짜기" 강조 카드. AI 도우미 카드와 같은 급으로 보이게
/// 초록 그라데이션 + 흰 글자. 카드 어디를 눌러도 식단 짜기로 감
class _MealPlanCard extends StatelessWidget {
  const _MealPlanCard({required this.hint, required this.onOpen});

  /// 마지막 추천 메뉴 등 한 줄. 없으면 기능 소개 칩을 보여줌
  final String? hint;
  final VoidCallback onOpen;

  static const _steps = ['집 재료', '+ 제철 재료', '영양 계산'];

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(22);
    return Semantics(
      container: true,
      button: true,
      label: '제철 식단 짜기, 집에 있는 재료로 영양 맞춘 한 끼${hint == null ? '' : ', $hint'}',
      excludeSemantics: true,
      onTap: onOpen,
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              // 글자 있는 왼쪽은 진하게, 오른쪽 위만 밝게 (흰 글자 잘 보이게)
              begin: Alignment.centerLeft,
              end: Alignment.topRight,
              colors: [AppColors.fresh, AppColors.freshStrong],
            ),
          ),
          child: InkWell(
            key: const ValueKey('meal-plan-card'),
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.restaurant_menu_rounded,
                        color: AppColors.warmInk,
                        size: 15,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '제철 식단 짜기',
                        style: TextStyle(
                          color: AppColors.warmInk,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '집에 있는 재료로\n영양 맞춘 한 끼',
                    style: TextStyle(
                      color: AppColors.warmInk,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      height: 1.3,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (hint case final hint?)
                    Text(
                      hint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.warmInk, fontSize: 13),
                    )
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final step in _steps)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0x33FFFFFF),
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(
                              step,
                              style: TextStyle(
                                color: AppColors.warmInk,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  const SizedBox(height: 14),
                  // 버튼처럼 보이는 장식 (누르는 건 카드 전체)
                  Container(
                    height: kMinTapSize,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '식단 짜러 가기',
                          style: TextStyle(
                            color: Color(0xFF116A32),
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 16,
                          color: Color(0xFF116A32),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 다른 화면으로 들어가는 입구 카드 (근처 제철)
class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.cardKey,
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.onOpen,
  });

  final Key cardKey;
  final String emoji;
  final String title;
  final String subtitle;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: '$title, $subtitle',
      excludeSemantics: true,
      onTap: onOpen,
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          key: cardKey,
          onTap: onOpen,
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(emoji, style: const TextStyle(fontSize: 24)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: AppColors.textStrong,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: AppColors.chevron),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
