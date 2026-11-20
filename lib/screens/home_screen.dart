import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/food_spot.dart';
import '../theme.dart';
import '../utils/dates.dart';
import '../widgets/common.dart';
import '../widgets/week_strip.dart';

/// 홈 탭. 위에서부터 주간 캘린더 → 제철 식단 짜기 → AI 셰프 → 근처·곧 끝나는 제철 → 오늘의 제철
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
    this.onOpenMealPlan,
    this.onOpenNearby,
    this.nearest,
    this.scrollController,
    this.shuffleSeed = 0,
  });

  /// "오늘의 제철"에 한 번에 보여줄 개수. 넘으면 무작위로 이만큼만
  static const maxSeasonCards = 8;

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

  /// "제철 식단 짜기" 카드 누를 때. 없으면 카드 숨김
  final VoidCallback? onOpenMealPlan;

  /// "근처 제철" 카드 누를 때. 없으면 카드 숨김
  final VoidCallback? onOpenNearby;

  /// 기준 위치에서 가장 가까운 제철 음식. 위치를 안 정했으면 null
  final ({String name, double km, String emoji, String category})? nearest;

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
        if (onOpenMealPlan case final open?) ...[
          _MealPlanCard(onOpen: open),
          const SizedBox(height: 12),
        ],
        _AiChefCard(onAsk: onAskChef),
        const SizedBox(height: 12),
        // 근처 제철 + 곧 끝나는 제철 네모 두 개 나란히 (줄 높이를 맞춘 같은 틀)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (onOpenNearby case final open?) ...[
                Expanded(
                  child: _NearbyCard(nearest: nearest, onOpen: open),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: _EndingCard(
                  ending: ending,
                  daysLeft: daysLeft,
                  onOpen: onOpenCalendar,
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
                    itemBuilder: (context, index) => index == seasonPicks.length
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
      ],
    );
  }
}

/// [limit]보다 많을 때만 섞어서 돌려줌 (같은 [seed]면 같은 순서).
/// 적으면 원래 순서 그대로
List<FoodSpot> shuffledIfOver(List<FoodSpot> spots, int limit, int seed) =>
    spots.length <= limit
    ? spots
    : (spots.toList()..shuffle(math.Random(seed)));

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
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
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
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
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

// 홈 강조 카드(식단·AI) 글자. 색 카드 위라 모두 흰 글자
TextStyle get _cardLabelStyle => TextStyle(
  color: AppColors.warmInk,
  fontSize: 12,
  fontWeight: FontWeight.w700,
);

TextStyle get _cardTitleStyle => TextStyle(
  color: AppColors.warmInk,
  fontSize: 20,
  fontWeight: FontWeight.w800,
  height: 1.35,
  letterSpacing: -0.4,
);

TextStyle get _cardDescStyle => TextStyle(
  color: AppColors.warmInk,
  fontSize: 13,
  fontWeight: FontWeight.w500,
);

/// "AI 셰프" 입력 카드. 보낸 질문은 [onAsk]로 넘김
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
              Icon(Icons.auto_awesome, color: AppColors.warmInk, size: 14),
              const SizedBox(width: 4),
              Text('자유롭게 물어보기', style: _cardLabelStyle),
            ],
          ),
          const SizedBox(height: 8),
          Text('AI 셰프에게 뭐든 물어봐요', style: _cardTitleStyle),
          const SizedBox(height: 4),
          Text('레시피, 손질법, 보관법까지', style: _cardDescStyle),
          const SizedBox(height: 12),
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
              style: TextStyle(
                color: AppColors.textStrong,
                fontSize: 14,
                height: 1.3,
                leadingDistribution: TextLeadingDistribution.even,
              ),
              cursorColor: AppColors.primary,
              decoration: InputDecoration(
                hintText: '재료나 상황을 말해 주세요',
                hintStyle: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 14,
                  height: 1.3,
                  leadingDistribution: TextLeadingDistribution.even,
                ),
                border: InputBorder.none,
                isDense: true,
                // 위아래 여백을 같게 줘서 글자가 칸 가운데에 오게 (칸 높이 48 이상)
                contentPadding: const EdgeInsets.symmetric(vertical: 15),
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
/// 쑥색 바탕 + 흰 글자. 카드 어디를 눌러도 식단 짜기로 감
class _MealPlanCard extends StatelessWidget {
  const _MealPlanCard({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(22);
    return Semantics(
      container: true,
      button: true,
      label: '제철 식단 짜기, 집에 있는 재료로 내 몸에 맞춘 영양 식단 짜기',
      excludeSemantics: true,
      onTap: onOpen,
      child: Material(
        color: AppColors.sage,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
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
                      size: 14,
                    ),
                    const SizedBox(width: 4),
                    Text('영양 맞춘 한 끼', style: _cardLabelStyle),
                  ],
                ),
                const SizedBox(height: 8),
                Text('집에 있는 재료로 식단 짜기', style: _cardTitleStyle),
                const SizedBox(height: 4),
                Text('내 몸에 맞춰 칼로리·영양을 계산해요', style: _cardDescStyle),
                const SizedBox(height: 12),
                // 버튼처럼 보이는 장식 (누르는 건 카드 전체)
                Container(
                  height: kMinTapSize,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '식단 짜러 가기',
                        style: TextStyle(
                          color: AppColors.sageDeep,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: AppColors.sageDeep,
                      ),
                    ],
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

/// 홈 숫자 네모 공통 틀: 제목 › / 큰 숫자 (+오른쪽 배지) / 이름.
/// 두 네모가 줄마다 높이가 같아서 나란히 놓으면 아래 빈 곳이 안 생김
class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.cardKey,
    required this.title,
    required this.big,
    required this.name,
    required this.semanticLabel,
    required this.onTap,
    this.warm = false,
    this.badge,
    this.emoji,
    this.emojiTile,
  });

  final Key cardKey;
  final String title;

  /// 큰 숫자 줄 (숫자+단위, 또는 "위치 정하기" 같은 버튼 모양)
  final Widget big;
  final String name;
  final String semanticLabel;
  final VoidCallback onTap;

  /// 감빛 그라데이션 + 흰 글자
  final bool warm;

  /// 큰 숫자 오른쪽 작은 배지 (D-10)
  final String? badge;

  /// 큰 숫자 오른쪽 음식 이모지 타일 (근처 제철). [badge]와 같은 자리
  final String? emoji;
  final Color? emojiTile;

  @override
  Widget build(BuildContext context) {
    final ink = warm ? AppColors.warmInk : AppColors.textStrong;
    final radius = BorderRadius.circular(22);
    return Semantics(
      container: true,
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: warm ? Colors.transparent : AppColors.card,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: warm
              ? BoxDecoration(
                  borderRadius: radius,
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.topRight,
                    colors: [AppColors.warm, AppColors.warmStrong],
                  ),
                )
              : null,
          child: InkWell(
            key: cardKey,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 제목은 왼쪽, ›는 오른쪽 위 모서리 (글씨를 크게 해도 제목은 한 줄에 맞게 줄임)
                  SizedBox(
                    height: 22,
                    child: Row(
                      children: [
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              title,
                              style: TextStyle(
                                color: ink,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: warm ? AppColors.warmInk : AppColors.chevron,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 34,
                    child: Row(
                      children: [
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: big,
                          ),
                        ),
                        if (emoji case final icon?)
                          Container(
                            width: 32,
                            height: 32,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: emojiTile ?? AppColors.accentSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              icon,
                              style: const TextStyle(fontSize: 18),
                            ),
                          ),
                        if (badge case final text?)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              text,
                              style: TextStyle(
                                color: AppColors.warmDeep,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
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

/// 큰 숫자 + 작은 단위 (12km, 12가지)
class _BigNumber extends StatelessWidget {
  const _BigNumber(this.value, this.unit, {required this.color});

  final String value;
  final String unit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: value,
            style: const TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          TextSpan(
            text: unit,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ],
      ),
      style: TextStyle(color: color, height: 1.1),
    );
  }
}

/// 거리 숫자. 1km 미만은 소수점 한 자리 (0.6km), 그 이상은 정수
String nearbyDistanceNumber(double km) =>
    km < 1 ? (km < 0.1 ? '0.1' : km.toStringAsFixed(1)) : '${km.round()}';

/// "근처 제철" 네모. 위치를 안 정했으면 "위치 정하기" 모양
class _NearbyCard extends StatelessWidget {
  const _NearbyCard({required this.nearest, required this.onOpen});

  final ({String name, double km, String emoji, String category})? nearest;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final near = nearest;
    if (near == null) {
      return _StatCard(
        cardKey: const ValueKey('nearby-card'),
        title: '근처 제철',
        big: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.accentSoft,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '위치 정하기',
            style: TextStyle(
              color: AppColors.primaryDeep,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        name: '가까운 산지 보기',
        semanticLabel: '근처 제철, 내 위치를 정하면 가까운 산지의 제철 음식을 보여줘요',
        onTap: onOpen,
      );
    }
    final number = nearbyDistanceNumber(near.km);
    return _StatCard(
      cardKey: const ValueKey('nearby-card'),
      title: '근처 제철',
      big: _BigNumber(number, 'km', color: AppColors.textStrong),
      emoji: near.emoji,
      emojiTile: AppColors.categoryTile(near.category),
      name: near.name,
      semanticLabel: '근처 제철, 가장 가까운 산지 ${near.name}, $number킬로미터',
      onTap: onOpen,
    );
  }
}

/// "곧 끝나는 제철" 네모: 이번 달까지만 제철인 음식. 누르면 캘린더
class _EndingCard extends StatelessWidget {
  const _EndingCard({
    required this.ending,
    required this.daysLeft,
    required this.onOpen,
  });

  final List<FoodSpot> ending;
  final int daysLeft;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final names = [for (final spot in ending.take(2)) spot.groupName];
    final rest = ending.length - names.length;
    final name = switch (names) {
      [] => '모두 다음 달에도 제철',
      _ when rest > 0 => '${names.join(', ')} 외 $rest개',
      _ => names.join(', '),
    };
    final badge = daysLeft == 0 ? '오늘까지' : 'D-$daysLeft';
    return _StatCard(
      cardKey: const ValueKey('ending-card'),
      title: '곧 끝나는 제철',
      warm: true,
      big: _BigNumber('${ending.length}', '가지', color: AppColors.warmInk),
      badge: ending.isEmpty ? null : badge,
      name: name,
      semanticLabel: ending.isEmpty
          ? '곧 끝나는 제철 없음, 캘린더 보기'
          : '곧 끝나는 제철 ${ending.length}가지, $name, $badge, 캘린더 보기',
      onTap: onOpen,
    );
  }
}
