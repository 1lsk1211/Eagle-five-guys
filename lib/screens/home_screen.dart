import 'package:flutter/material.dart';

import '../data/recipes.dart';
import '../models/food_spot.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/week_strip.dart';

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
    final recipes = recipesFor(month);

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
      children: [
        _AiChefCard(
          month: month,
          featuredName: seasonalSpots.isEmpty
              ? null
              : seasonalSpots.first.groupName,
          onAsk: onAskChef,
        ),
        const SizedBox(height: 14),
        WeekStrip(selectedDate: selectedDate, onChanged: onDateChanged),
        const SizedBox(height: 22),
        SectionTitle(
          title: '$month월의 제철 음식',
          action: '더보기',
          onAction: onOpenCalendar,
        ),
        const SizedBox(height: 10),
        if (seasonalSpots.isEmpty)
          const Text(
            '이번 달에 등록된 제철 음식이 없어요.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 13),
          )
        else
          _FeaturedFood(
            spot: seasonalSpots.first,
            onTap: () => onShowDetails(seasonalSpots.first),
          ),
        if (recipes.isNotEmpty) ...[
          const SizedBox(height: 22),
          SectionTitle(
            icon: Icons.auto_awesome,
            title: 'AI가 고른 오늘의 제철 레시피',
            action: '전체',
            onAction: () => showComingSoon(context),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 150,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              // 카드가 화면 오른쪽 끝까지 이어져 보이도록 바깥 여백에서 잘리지 않게 합니다.
              clipBehavior: Clip.none,
              itemCount: recipes.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) => _RecipeCard(
                recipe: recipes[index],
                onTap: () => showComingSoon(context),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// "AI 제철 셰프" 입력 카드. 보낸 질문은 [onAsk]로 넘깁니다.
class _AiChefCard extends StatefulWidget {
  const _AiChefCard({
    required this.month,
    required this.featuredName,
    required this.onAsk,
  });

  final int month;

  /// 이 달의 대표 제철 음식. 추천 칩 하나에 씁니다.
  final String? featuredName;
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
    final featured = widget.featuredName;
    final suggestions = [
      '${_seasonOf(widget.month)} 보양식 추천',
      if (featured != null) '${featured + _withParticle(featured)} 만드는 디저트',
      '10분 집밥',
    ];

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [AppColors.primaryDeep, AppColors.primary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x332D6A3E),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(right: -50, top: -40, child: _circle(180, 0.08)),
          Positioned(right: 20, top: 0, child: _circle(80, 0.06)),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.auto_awesome, color: Colors.white, size: 13),
                      SizedBox(width: 5),
                      Text(
                        'AI 제철 셰프',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  '오늘 뭐 먹을지 고민될 땐,\n제철 AI에게 물어보세요',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${widget.month}월 제철 식재료로 메뉴와 레시피를 추천해드려요',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 14),
                _buildInput(),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  child: Row(
                    children: [
                      for (final text in suggestions)
                        Padding(
                          padding: const EdgeInsets.only(right: 7),
                          child: _SuggestionChip(
                            text: text,
                            onTap: () => _fill(text),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInput() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 0, 0, 0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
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
                hintText: '예) 냉장고에 사과랑 고구마가 있어요',
                hintStyle: TextStyle(color: AppColors.textSubtle, fontSize: 13),
                border: InputBorder.none,
                isDense: true,
                // 입력칸 자체도 48 높이로 눌리게 합니다.
                constraints: BoxConstraints(minHeight: kMinTapSize),
              ),
            ),
          ),
          // 보이는 버튼은 38, 누르는 영역은 48입니다.
          IconButton(
            tooltip: '보내기',
            onPressed: _submit,
            icon: const Icon(Icons.arrow_upward_rounded, size: 20),
            style: IconButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: AppColors.primaryDeep,
              fixedSize: const Size(38, 38),
              minimumSize: const Size(38, 38),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _circle(double size, double alpha) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: alpha),
      shape: BoxShape.circle,
    ),
  );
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
              decoration: ShapeDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                shape: StadiumBorder(
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.4)),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                child: Text(
                  text,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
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

class _FeaturedFood extends StatelessWidget {
  const _FeaturedFood({required this.spot, required this.onTap});

  final FoodSpot spot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      hint: '자세히 보기',
      child: Material(
        color: AppColors.accentSoft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.accentSoftBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: _buildContent()),
      ),
    );
  }

  Widget _buildContent() {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Container(
              width: 80,
              height: 80,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.accentTile,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(spot.emoji, style: const TextStyle(fontSize: 42)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '제철 ${spot.category}',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  spot.regionalName,
                  style: const TextStyle(
                    color: AppColors.textStrong,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  spot.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.primary,
            size: 26,
          ),
        ],
      ),
    );
  }
}

class _RecipeCard extends StatelessWidget {
  const _RecipeCard({required this.recipe, required this.onTap});

  final Recipe recipe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            width: 160,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Container(
                    height: 58,
                    alignment: Alignment.center,
                    color: AppColors.categoryTile(recipe.category),
                    child: Text(
                      recipe.emoji,
                      style: const TextStyle(fontSize: 32),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        recipe.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textStrong,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.timer_outlined,
                            size: 13,
                            color: AppColors.textSubtle,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '${recipe.minutes}분 · ${recipe.difficulty}',
                            style: const TextStyle(
                              color: AppColors.textSubtle,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        recipe.note,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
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
