import 'dart:math' as math;

import '../models/meal_plan.dart';
import '../models/nutrition.dart';

/// 메뉴 → 학습 입력(특징) 변환
///
/// 특징 이름과 순서는 서버 재학습(GitHub Actions)과 맞춰야 해서 버전을 붙임.
/// 이름을 바꾸거나 빼면 [featureSchemaVersion]을 올릴 것
const featureSchemaVersion = 1;

const _categories = ['육류', '수산물', '채소', '과일', '곡물', '기타'];
const _cookings = ['구이', '볶음', '국/찌개', '샐러드', '조림', '기타'];

/// 자주 나오는 재료 (포함 여부 0/1)
const _mainIngredients = [
  '닭가슴살',
  '닭다리살',
  '돼지고기',
  '소고기',
  '고등어',
  '연어',
  '오징어',
  '새우',
  '두부',
  '달걀',
  '쌀밥',
  '상추',
  '시금치',
  '양파',
  '무',
  '배추김치',
  '버섯',
  '사과',
  '포도',
  '귤',
];

/// 특징 이름 전체 (고정 순서)
final List<String> featureNames = [
  for (final c in _categories) 'cat:$c',
  for (final c in _cookings) 'cook:$c',
  for (final i in _mainIngredients) 'ing:$i',
  'nut:protein',
  'nut:sugar',
  'nut:energy',
  'mix:seasonal',
  'mix:pantry',
];

/// 메뉴 하나 → {특징 이름: 0~1 값}
Map<String, double> encodeMeal(MealCandidate meal) {
  final features = {for (final name in featureNames) name: 0.0};
  final totalGrams = meal.ingredients.fold<double>(
    0,
    (sum, i) => sum + i.grams,
  );

  // 카테고리 비율 (그램 기준)
  if (totalGrams > 0) {
    for (final i in meal.ingredients) {
      final key = 'cat:${_categories.contains(i.category) ? i.category : '기타'}';
      features[key] = features[key]! + i.grams / totalGrams;
    }
  }

  // 조리 방식
  final cooking = _cookings.firstWhere(
    (c) => meal.cooking.contains(c.split('/').first),
    orElse: () => '기타',
  );
  features['cook:$cooking'] = 1;

  // 주요 재료
  for (final i in meal.ingredients) {
    final match = _mainIngredients.where((m) => i.name.contains(m)).firstOrNull;
    if (match != null) features['ing:$match'] = 1;
  }

  // 영양 특징
  final energy = meal.nutrients[Nutrient.energy];
  final protein = meal.nutrients[Nutrient.protein];
  final sugar = meal.nutrients[Nutrient.sugars];
  if (energy != null && energy.value > 0 && protein != null) {
    // 단백질 에너지 비율 (30%면 1)
    features['nut:protein'] = math.min(
      protein.value * 4 / energy.value / 0.3,
      1.0,
    );
  }
  if (sugar != null) features['nut:sugar'] = math.min(sugar.value / 30, 1.0);
  if (energy != null && energy.target > 0) {
    features['nut:energy'] = math.min(energy.value / energy.target / 1.5, 1.0);
  }

  // 제철·집 재료 비율 (재료 수 기준)
  final count = meal.ingredients.length;
  if (count > 0) {
    features['mix:seasonal'] =
        meal.ingredients
            .where((i) => i.source == IngredientSource.seasonal)
            .length /
        count;
    features['mix:pantry'] =
        meal.ingredients
            .where((i) => i.source == IngredientSource.pantry)
            .length /
        count;
  }
  return features;
}

/// 특징 이름 → 화면에 보여줄 말
String featureLabel(String name) {
  final (kind, value) = switch (name.split(':')) {
    [final k, final v] => (k, v),
    _ => ('', name),
  };
  return switch (kind) {
    'cat' => value == '기타' ? '기타 재료' : value,
    'cook' => value == '기타' ? '기타 조리' : '$value 요리',
    'ing' => value,
    _ => switch (name) {
      'nut:protein' => '단백질 많은 메뉴',
      'nut:sugar' => '단 메뉴',
      'nut:energy' => '양 많은 메뉴',
      'mix:seasonal' => '제철 재료',
      'mix:pantry' => '집 재료 활용',
      _ => name,
    },
  };
}

/// LLM 프롬프트에 넣을 수 있는 특징인지 (카테고리·조리·재료만)
bool isPromptFeature(String name) =>
    name.startsWith('cat:') ||
    name.startsWith('cook:') ||
    name.startsWith('ing:');
