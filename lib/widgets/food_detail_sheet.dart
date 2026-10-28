import 'package:flutter/material.dart';

import '../data/saved_foods.dart';
import '../models/food_spot.dart';
import '../theme.dart';
import 'common.dart';

/// 음식 상세(디자인 시안 5쪽 아래 시트).
///
/// 배지(농산물·수산물 / 카테고리 / 지금 제철) → 이름 → 산지·제철 → 설명 →
/// 12달 제철 막대 → 같은 음식의 다른 산지 순서입니다. 오른쪽 위 하트는
/// "관심 식재료"(저장) 토글입니다.
///
/// [allSpots]가 있으면 "다른 산지"를 보여주고, 누르면 그 산지 상세로 바꿉니다.
/// [month]는 지금 보고 있는 달(제철 막대에서 강조할 달)입니다.
void showFoodDetails(
  BuildContext context,
  FoodSpot spot,
  SavedFoods savedFoods, {
  List<FoodSpot> allSpots = const [],
  int? month,
}) {
  final current = month ?? DateTime.now().month;
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    showDragHandle: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * .88,
    ),
    builder: (sheetContext) => _FoodDetail(
      spot: spot,
      savedFoods: savedFoods,
      month: current,
      others: [
        for (final other in allSpots)
          if (other.groupName == spot.groupName &&
              other.place != spot.place &&
              other.id != spot.id)
            other,
      ],
      onOpenOther: (other) {
        Navigator.of(sheetContext).pop();
        showFoodDetails(
          context,
          other,
          savedFoods,
          allSpots: allSpots,
          month: current,
        );
      },
    ),
  );
}

class _FoodDetail extends StatelessWidget {
  const _FoodDetail({
    required this.spot,
    required this.savedFoods,
    required this.month,
    required this.others,
    required this.onOpenOther,
  });

  final FoodSpot spot;
  final SavedFoods savedFoods;
  final int month;
  final List<FoodSpot> others;
  final ValueChanged<FoodSpot> onOpenOther;

  @override
  Widget build(BuildContext context) {
    final inSeason = spot.isInSeason(month);
    final sea = AppColors.isSea(spot.category);

    // 같은 산지가 여러 번 들어 있으면 한 번만 보여줍니다.
    final seen = <String>{};
    final otherPlaces = [
      for (final other in others)
        if (seen.add(other.place)) other,
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _Tag(
                      AppColors.kindLabel(spot.category),
                      background: AppColors.categoryTile(spot.category),
                      foreground: AppColors.categoryInk(spot.category),
                    ),
                    _Tag(
                      spot.category,
                      background: AppColors.surfaceSoft,
                      foreground: AppColors.textMuted,
                    ),
                    if (inSeason)
                      const _Tag(
                        '지금 제철',
                        background: AppColors.textStrong,
                        foreground: Colors.white,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _HeartButton(spot: spot, savedFoods: savedFoods),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ExcludeSemantics(
                child: Text(spot.emoji, style: const TextStyle(fontSize: 30)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  container: true,
                  header: true,
                  child: Text(
                    spot.regionalName,
                    style: const TextStyle(
                      color: AppColors.textStrong,
                      fontSize: 27,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${spot.place} · 제철 ${spot.seasonRangeLabel}',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 14),
          ),
          if (spot.description.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              spot.description,
              style: const TextStyle(
                color: AppColors.textBody,
                fontSize: 14,
                height: 1.55,
              ),
            ),
          ],
          const SizedBox(height: 24),
          const _Heading('제철 시기'),
          const SizedBox(height: 10),
          _SeasonBar(
            months: spot.months,
            current: month,
            color: sea ? AppColors.sea : AppColors.primary,
          ),
          if (otherPlaces.isNotEmpty) ...[
            const SizedBox(height: 24),
            const _Heading('다른 산지'),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              children: [
                for (final other in otherPlaces)
                  _PlaceChip(
                    label: other.place,
                    onTap: () => onOpenOther(other),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      header: true,
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.textStrong,
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {required this.background, required this.foreground});

  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// 관심 식재료(저장) 하트. 흰 동그라미 안에 감빛 하트입니다.
class _HeartButton extends StatelessWidget {
  const _HeartButton({required this.spot, required this.savedFoods});

  final FoodSpot spot;
  final SavedFoods savedFoods;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: savedFoods,
      builder: (context, _) {
        final saved = savedFoods.isSaved(spot);
        return IconButton(
          tooltip: saved ? '관심 식재료에서 빼기' : '관심 식재료에 추가',
          isSelected: saved,
          onPressed: () => savedFoods.toggle(spot),
          icon: const Icon(Icons.favorite_border_rounded),
          selectedIcon: const Icon(Icons.favorite_rounded),
          style: IconButton.styleFrom(
            foregroundColor: AppColors.primary,
            backgroundColor: Colors.white,
            fixedSize: const Size(50, 50),
            side: const BorderSide(color: AppColors.border),
          ),
        );
      },
    );
  }
}

/// 1~12월 칸 막대. 제철인 달은 진하게, 지금 달 이름은 굵은 주색으로.
class _SeasonBar extends StatelessWidget {
  const _SeasonBar({
    required this.months,
    required this.current,
    required this.color,
  });

  final List<int> months;
  final int current;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final label = [for (final m in months) '$m월'].join(', ');
    return Semantics(
      container: true,
      label: '제철인 달: $label. 지금은 $current월이에요.',
      excludeSemantics: true,
      child: Row(
        children: [
          for (var m = 1; m <= 12; m++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  children: [
                    Container(
                      height: 26,
                      decoration: BoxDecoration(
                        color: months.contains(m)
                            ? color
                            : AppColors.neutralSoft,
                        borderRadius: BorderRadius.circular(6),
                        border: m == current
                            ? Border.all(color: AppColors.textStrong, width: 2)
                            : null,
                      ),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '$m월',
                        style: TextStyle(
                          color: m == current
                              ? AppColors.primary
                              : AppColors.textMuted,
                          fontSize: 11,
                          fontWeight: m == current
                              ? FontWeight.w800
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// "다른 산지" 칩. 보이는 높이는 작아도 48 높이로 눌립니다.
class _PlaceChip extends StatelessWidget {
  const _PlaceChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: '$label 산지 보기',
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
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                label,
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
