import 'package:flutter/material.dart';

import '../models/food_spot.dart';
import '../theme.dart';
import '../utils/dates.dart';
import '../widgets/common.dart';
import '../widgets/week_strip.dart';

/// 홈 탭. 위에서부터 주간 캘린더 → AI 제철 도우미 → 오늘의 제철 → 이달에 끝나요.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.selectedDate,
    required this.onDateChanged,
    required this.seasonalSpots,
    required this.onShowDetails,
    required this.onOpenCalendar,
    required this.onAskChef,
  });

  final DateTime selectedDate;
  final ValueChanged<DateTime> onDateChanged;

  /// 선택한 달의 제철 음식(카테고리 필터 없음).
  final List<FoodSpot> seasonalSpots;
  final ValueChanged<FoodSpot> onShowDetails;
  final VoidCallback onOpenCalendar;

  /// AI 제철 셰프에게 보낸 질문.
  final ValueChanged<String> onAskChef;

  @override
  Widget build(BuildContext context) {
    final month = selectedDate.month;
    final today = uniqueByGroup(seasonalSpots);
    final nextMonth = month % 12 + 1;
    // 이번 달까지만 제철이고 다음 달에는 끝나는 음식.
    final ending = [
      for (final spot in today)
        if (!spot.isInSeason(nextMonth)) spot,
    ];
    final daysLeft =
        daysInMonth(selectedDate.year, month) - selectedDate.day;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        WeekStrip(selectedDate: selectedDate, onChanged: onDateChanged),
        const SectionDivider(space: 24),
        _AiChefCard(
          month: month,
          foods: [for (final spot in today.take(2)) spot.groupName],
          onAsk: onAskChef,
        ),
        const SectionDivider(space: 36),
        SectionTitle(
          title: '오늘의 제철',
          action: '전체 ${today.length}',
          onAction: onOpenCalendar,
        ),
        const SizedBox(height: 6),
        if (today.isEmpty)
          const _EmptyText('이번 달에 등록된 제철 음식이 없어요.')
        else
          SizedBox(
            height: 176,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              // 카드가 화면 오른쪽 끝까지 이어져 보이도록 바깥 여백에서 잘리지 않게 합니다.
              clipBehavior: Clip.none,
              itemCount: today.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) => _SeasonCard(
                spot: today[index],
                onTap: () => onShowDetails(today[index]),
              ),
            ),
          ),
        const SectionDivider(space: 32),
        Row(
          children: [
            Semantics(
              container: true,
              header: true,
              child: const Text(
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
          // 한 줄에 하나씩.
          for (final spot in ending)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _EndingCard(
                spot: spot,
                onTap: () => onShowDetails(spot),
              ),
            ),
      ],
    );
  }
}

/// 같은 큰 분류(사과, 배 …)는 처음 나온 하나만 남깁니다.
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
        style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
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
        style: const TextStyle(
          color: AppColors.primaryDeep,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// "오늘의 제철" 가로 카드. 타일 안에 음식 이모지를 크게 넣습니다.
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
          width: 128,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 116,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.categoryTile(spot.category),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(spot.emoji, style: const TextStyle(fontSize: 48)),
              ),
              const SizedBox(height: 10),
              Text(
                spot.groupName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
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
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "이달에 끝나요" 카드(한 줄에 하나).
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
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.border),
        ),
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
                  child: Text(
                    spot.emoji,
                    style: const TextStyle(fontSize: 24),
                  ),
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
                        style: const TextStyle(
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
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const _Badge('이달까지'),
                const SizedBox(width: 2),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.chevron,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "AI 제철 도우미" 입력 카드. 보낸 질문은 [onAsk]로 넘깁니다.
class _AiChefCard extends StatefulWidget {
  const _AiChefCard({
    required this.month,
    required this.foods,
    required this.onAsk,
  });

  final int month;

  /// 이 달의 대표 제철 음식(최대 2개). 추천 칩에 씁니다.
  final List<String> foods;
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

  void _fill(String text) {
    _controller.text = text;
    _controller.selection = TextSelection.collapsed(offset: text.length);
  }

  @override
  Widget build(BuildContext context) {
    final foods = widget.foods;
    final suggestions = [
      if (foods.isNotEmpty)
        '${foods[0] + _withParticle(foods[0])} 저녁 메뉴'
      else
        '${_seasonOf(widget.month)} 보양식 추천',
      if (foods.length > 1) '${foods[1]} 활용 간식',
      '이번 주 장보기',
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      decoration: BoxDecoration(
        color: AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.auto_awesome, color: AppColors.primary, size: 15),
              SizedBox(width: 5),
              Text(
                'AI 제철 도우미',
                style: TextStyle(
                  color: AppColors.primaryDeep,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            '오늘 제철 재료로\n뭐 해 먹을까요?',
            style: TextStyle(
              color: AppColors.textStrong,
              fontSize: 21,
              fontWeight: FontWeight.w800,
              height: 1.3,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 14),
          _buildInput(),
          const SizedBox(height: 4),
          Wrap(
            spacing: 7,
            children: [
              for (final text in suggestions)
                _SuggestionChip(text: text, onTap: () => _fill(text)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInput() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 0, 2, 0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.send,
              textAlignVertical: TextAlignVertical.center,
              onSubmitted: (_) => _submit(),
              style: const TextStyle(color: AppColors.text, fontSize: 14),
              decoration: const InputDecoration(
                hintText: '재료나 상황을 말해 주세요',
                hintStyle: TextStyle(color: AppColors.textSubtle, fontSize: 14),
                border: InputBorder.none,
                isDense: true,
                // 입력칸 자체도 48 높이로 눌리게 합니다.
                constraints: BoxConstraints(minHeight: kMinTapSize),
              ),
            ),
          ),
          // 보이는 버튼은 42, 누르는 영역은 48입니다.
          IconButton(
            tooltip: '보내기',
            onPressed: _submit,
            icon: const Icon(Icons.arrow_upward_rounded, size: 22),
            style: IconButton.styleFrom(
              foregroundColor: Colors.white,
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

String _seasonOf(int month) => switch (month) {
  3 || 4 || 5 => '봄',
  6 || 7 || 8 => '여름',
  9 || 10 || 11 => '가을',
  _ => '겨울',
};

/// `사과` → `로`, `감귤` → `로`, `밤` → `으로`.
String _withParticle(String word) {
  final code = word.codeUnitAt(word.length - 1) - 0xAC00;
  if (code < 0 || code > 11171) return '로';
  final jong = code % 28;
  return jong == 0 || jong == 8 ? '로' : '으로';
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 보이는 칩은 작지만 위아래 투명 여백까지 눌리도록 해 48 높이를 확보합니다.
    return Semantics(
      container: true,
      button: true,
      label: '질문 예시: $text',
      hint: '입력창에 채우기',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: kMinTapSize),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: const ShapeDecoration(
                color: Colors.white,
                shape: StadiumBorder(
                  side: BorderSide(color: AppColors.border),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Text(
                  text,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
