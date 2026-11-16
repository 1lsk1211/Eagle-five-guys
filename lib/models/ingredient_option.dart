import 'food_spot.dart';

/// 재료가 이번 달에 어떤 철인지
enum SeasonStage {
  /// 가장 맛있는 달 (홈·캘린더의 "제철"과 같은 기준)
  peak('지금 제철'),

  /// 등록된 철이긴 하지만 가장 맛있는 달은 아님
  available('나오는 철'),

  /// 이번 달은 철이 아님
  off('제철 아님');

  const SeasonStage(this.label);

  final String label;
}

/// 식단 짜기에서 고를 수 있는 재료 하나 (큰 분류 기준: `사과`, `고등어`)
class IngredientOption {
  const IngredientOption({
    required this.name,
    required this.category,
    required this.emoji,
    required this.stage,
    this.startsNextMonth,
  });

  final String name;
  final String category;
  final String emoji;
  final SeasonStage stage;

  /// 다음 달부터 제철이면 그 달 (`12`). 배지에 "12월부터"로 보여줌
  final int? startsNextMonth;

  /// 배지에 쓸 말
  String get badge =>
      startsNextMonth == null ? stage.label : '$startsNextMonth월부터';
}

/// 전체 음식 목록 → 식단용 재료 목록. 같은 큰 분류는 하나로 묶고
/// 제철 → 나오는 철 → 나머지 순, 같은 단계 안에서는 이름순
List<IngredientOption> buildIngredientCatalog(
  List<FoodSpot> spots, {
  required int month,
}) {
  final nextMonth = month % 12 + 1;
  final byName = <String, List<FoodSpot>>{};
  for (final spot in spots) {
    byName.putIfAbsent(spot.groupName, () => []).add(spot);
  }

  final options = [
    for (final MapEntry(key: name, value: group) in byName.entries)
      () {
        final stage = group.any((s) => s.isInSeason(month))
            ? SeasonStage.peak
            : group.any((s) => s.isAvailable(month))
            ? SeasonStage.available
            : SeasonStage.off;
        return IngredientOption(
          name: name,
          category: group.first.category,
          emoji: group.first.emoji,
          stage: stage,
          startsNextMonth:
              stage == SeasonStage.off &&
                  group.any((s) => s.isInSeason(nextMonth))
              ? nextMonth
              : null,
        );
      }(),
  ];
  options.sort((a, b) {
    final byStage = a.stage.index.compareTo(b.stage.index);
    return byStage != 0 ? byStage : a.name.compareTo(b.name);
  });
  return options;
}
