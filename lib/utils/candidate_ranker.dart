import 'dart:math' as math;

import '../data/taste_model.dart';
import '../models/meal_plan.dart';
import 'meal_features.dart';

/// 후보 하나의 점수 정보
class RankedCandidate {
  const RankedCandidate({
    required this.candidate,
    required this.features,
    required this.likeProbability,
    required this.score,
  });

  final MealCandidate candidate;
  final Map<String, double> features;

  /// 취향 모델이 예측한 좋아할 확률
  final double likeProbability;

  /// 최종 점수 = 영양 점수 + α × 좋아할 확률 + 제철 가산점
  final double score;
}

/// 제철 재료만으로 된 식단이 받는 가산점 (제철 재료 비율만큼 받음).
/// 아무 재료나 고를 수 있어도 제철 메뉴가 먼저 나오게 함
const seasonalBonus = 0.1;

/// 후보를 점수 순으로 정렬. 10번 중 1번은 2·3등을 일부러 먼저 보여줌 (탐색)
///
/// [random]은 테스트에서 고정할 수 있게 받음
({List<RankedCandidate> ranked, bool explored}) rankCandidates(
  List<MealCandidate> candidates,
  TasteModel taste, {
  math.Random? random,
  double exploreRate = 0.1,
}) {
  final alpha = taste.alpha;
  final ranked = [
    for (final c in candidates)
      () {
        final features = encodeMeal(c);
        final p = taste.predict(features);
        return RankedCandidate(
          candidate: c,
          features: features,
          likeProbability: p,
          score:
              c.nutritionScore +
              alpha * p +
              seasonalBonus * (features['mix:seasonal'] ?? 0.0),
        );
      }(),
  ]..sort((a, b) => b.score.compareTo(a.score));

  final rng = random ?? math.Random();
  if (ranked.length > 1 && rng.nextDouble() < exploreRate) {
    final pick = 1 + rng.nextInt(ranked.length - 1);
    final chosen = ranked.removeAt(pick);
    ranked.insert(0, chosen);
    return (ranked: ranked, explored: true);
  }
  return (ranked: ranked, explored: false);
}
