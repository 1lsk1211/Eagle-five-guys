import 'dart:math' as math;

import '../data/demo_composition.dart';
import '../models/meal_plan.dart';
import '../models/nutrition.dart';

/// 식단의 재료 하나 + 계산에 쓰는 성분표 (없으면 영양 계산에서 빠짐)
class PlannedItem {
  PlannedItem({
    required this.name,
    required this.grams,
    required this.source,
    this.composition,
    this.available,
    String? category,
  }) : category = category ?? composition?.category ?? '기타';

  final String name;
  double grams;
  final IngredientSource source;
  final FoodComposition? composition;

  /// 집에 있는 양 (모르면 null = 제한 없음)
  final double? available;
  final String category;

  double get maxGrams {
    final limit = composition?.maxGrams ?? 300.0;
    return available == null ? limit : math.min(limit, available!);
  }

  /// 집에 있는 양이 최소량보다 적으면 있는 만큼이 최소
  double get minGrams => math.min(composition?.minGrams ?? 0.0, maxGrams);

  MealIngredient toIngredient() => MealIngredient(
    name: name,
    grams: grams,
    source: source,
    category: category,
    hasNutrition: composition != null,
  );
}

/// 섭취량 = Σ (먹는 양 / 100) × 100g당 영양값
NutrientAmounts sumNutrients(Iterable<PlannedItem> items) {
  final total = {for (final n in Nutrient.values) n: 0.0};
  for (final item in items) {
    final c = item.composition;
    if (c == null) continue;
    final ratio = c.edible(item.grams) / 100;
    for (final MapEntry(:key, :value) in c.per100g.entries) {
      total[key] = total[key]! + value * ratio;
    }
  }
  return total;
}

/// 그램 보정
///
/// 1. 칼로리 맞추기: 비율 = 목표 kcal / 계산 kcal 을 전부 곱함 (최소·최대 안에서)
///    범위에 걸린 재료는 고정하고 나머지로 다시 맞춤 (최대 4번)
/// 2. 단백질이 목표의 90%보다 모자라면 단백질 재료만 더 늘림
/// 3. 5g 단위로 반올림
void adjustGrams(List<PlannedItem> items, NutrientAmounts target) {
  final targetKcal = target[Nutrient.energy] ?? 0.0;
  if (targetKcal <= 0) return;

  final fixed = <PlannedItem>{};
  for (var round = 0; round < 4; round++) {
    final kcal = sumNutrients(items)[Nutrient.energy]!;
    if (kcal <= 0) break;
    if ((kcal - targetKcal).abs() / targetKcal <= 0.05) break;
    final movable = [
      for (final item in items)
        if (item.composition != null && !fixed.contains(item)) item,
    ];
    if (movable.isEmpty) break;
    final fixedKcal = sumNutrients(fixed)[Nutrient.energy]!;
    final movableKcal = kcal - fixedKcal;
    if (movableKcal <= 0) break;
    final ratio = math.max(0.0, targetKcal - fixedKcal) / movableKcal;
    for (final item in movable) {
      final next = item.grams * ratio;
      final clamped = next.clamp(item.minGrams, item.maxGrams).toDouble();
      if (clamped != next) fixed.add(item);
      item.grams = clamped;
    }
  }

  final targetProtein = target[Nutrient.protein] ?? 0.0;
  final protein = sumNutrients(items)[Nutrient.protein]!;
  if (targetProtein > 0 && protein < targetProtein * 0.9) {
    final proteinItems = [
      for (final item in items)
        if (item.composition?.role == IngredientRole.protein) item,
    ];
    var missing = targetProtein - protein;
    for (final item in proteinItems) {
      final c = item.composition!;
      final perGram =
          c.per100g[Nutrient.protein]! * (1 - c.refuseRate / 100) / 100;
      if (perGram <= 0) continue;
      final extra = math.min(missing / perGram, item.maxGrams - item.grams);
      if (extra <= 0) continue;
      item.grams += extra;
      missing -= extra * perGram;
      if (missing <= 0) break;
    }
  }

  for (final item in items) {
    item.grams = (item.grams / 5).round() * 5.0;
  }
}

/// 영양소별 결과 (섭취량, 목표)
Map<Nutrient, NutrientResult> evaluate(
  NutrientAmounts intake,
  NutrientAmounts target,
) => {
  for (final n in Nutrient.values)
    if (target[n] case final t?)
      n: NutrientResult(value: intake[n] ?? 0, target: t),
};

/// 영양 맞춤 점수 = 평균(min(충족률, 1)) − 0.5 × (상한 넘은 수) − |칼로리 차이| / 목표
double nutritionScore(Map<Nutrient, NutrientResult> results) {
  final rates = [
    for (final MapEntry(:key, :value) in results.entries)
      if (!key.upperLimit && key != Nutrient.energy) math.min(value.rate, 1.0),
  ];
  final mean = rates.isEmpty
      ? 0.0
      : rates.reduce((a, b) => a + b) / rates.length;
  final over = results.entries
      .where((e) => e.key.upperLimit && e.value.rate > 1)
      .length;
  final energy = results[Nutrient.energy];
  final kcalGap = energy == null || energy.target <= 0
      ? 0.0
      : (energy.value - energy.target).abs() / energy.target;
  return mean - 0.5 * over - kcalGap;
}

/// 부족한 영양소 (충족률 70% 미만, 에너지·상한 영양소 제외)
List<Nutrient> deficits(Map<Nutrient, NutrientResult> results) => [
  for (final MapEntry(:key, :value) in results.entries)
    if (!key.upperLimit && key != Nutrient.energy && value.rate < 0.7) key,
];

/// "이걸 더하면 좋아요" 추천
///
/// 점수 = Σ(부족 영양소) min(이 재료 기본량이 채우는 양 / 부족한 양, 1) + 제철이면 0.2
/// 이미 메뉴에 들어간 재료와 빼고 싶은 재료는 제외
List<MealSuggestion> suggestFor(
  Map<Nutrient, NutrientResult> results, {
  required Set<String> used,
  required Set<String> seasonal,
  Set<String> exclude = const {},
  int limit = 2,
}) {
  final missing = {
    for (final n in deficits(results))
      n: results[n]!.target - results[n]!.value,
  };
  if (missing.isEmpty) return const [];

  final scored = <(FoodComposition, double, Nutrient)>[];
  for (final c in demoCompositions) {
    if (used.contains(c.name) || exclude.any(c.matches)) continue;
    var score = 0.0;
    Nutrient? best;
    var bestFill = 0.0;
    for (final MapEntry(key: n, value: lack) in missing.entries) {
      final gives = (c.per100g[n] ?? 0.0) * c.edible(c.defaultGrams) / 100;
      final fill = math.min(gives / lack, 1.0);
      score += fill;
      if (fill > bestFill) {
        bestFill = fill;
        best = n;
      }
    }
    if (seasonal.any(c.matches)) score += 0.2;
    if (best != null && score > 0.15) scored.add((c, score, best));
  }
  scored.sort((a, b) => b.$2.compareTo(a.$2));
  return [
    for (final (c, _, n) in scored.take(limit))
      MealSuggestion(
        name: c.name,
        reason: '${n.label}${_subject(n.label)} 부족해요',
        grams: c.defaultGrams,
      ),
  ];
}

/// `칼슘` → `이`, `비타민 C` → `가` (받침 있으면 이, 없으면 가)
String _subject(String word) {
  final last = word.codeUnitAt(word.length - 1);
  if (last < 0xAC00 || last > 0xD7A3) {
    // 영문 글자로 끝나면 읽는 소리로 대략 판단 (A, D → 가)
    return '가';
  }
  return (last - 0xAC00) % 28 == 0 ? '가' : '이';
}
