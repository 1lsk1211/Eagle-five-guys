import '../models/meal_plan.dart';
import '../models/nutrition.dart';
import 'demo_composition.dart';

/// 서버 영양소 키 → 앱 영양소 (앱에 없는 포화지방·티아민·리보플라빈은 안 보여줌)
const _serverNutrients = {
  'energy_kcal': Nutrient.energy,
  'carb_g': Nutrient.carbohydrate,
  'protein_g': Nutrient.protein,
  'fat_g': Nutrient.fat,
  'sugar_g': Nutrient.sugars,
  'fiber_g': Nutrient.fiber,
  'calcium_mg': Nutrient.calcium,
  'iron_mg': Nutrient.iron,
  'potassium_mg': Nutrient.potassium,
  'sodium_mg': Nutrient.sodium,
  'vit_a_ug_rae': Nutrient.vitaminA,
  'vit_c_mg': Nutrient.vitaminC,
};

/// `meal-recommend` 응답 → 앱 모델
///
/// 서버 응답: `{ menus: [{ name, description, steps, revised, score, ok,
/// ingredients, nutrients, issues, suggestions }] }`
/// 재료 출처(집/제철/기본)는 서버가 안 알려줘서 [request]와 이름을 비교해서 정함.
/// 빼고 싶은 재료가 들어간 메뉴는 버림
MealPlanResult parseRecommendResponse(
  Map<String, dynamic> json,
  MealPlanRequest request,
) {
  final candidates = <MealCandidate>[];
  for (final menu in json['menus'] as List? ?? const []) {
    if (menu is! Map<String, dynamic>) continue;
    final candidate = _candidate(menu, request);
    if (candidate == null) continue;
    if (candidate.ingredients.any((i) => request.isExcluded(i.name))) continue;
    candidates.add(candidate);
  }
  return MealPlanResult(
    candidates: candidates,
    targetNote: _targetNote(json['targets']),
  );
}

/// `targets.energy_basis`가 body면 키·몸무게·활동량으로, standard면 성별·나이 평균으로 계산한 값
String? _targetNote(Object? targets) {
  if (targets is! Map) return null;
  final kcal = (targets['energy_kcal'] as num?)?.round();
  if (kcal == null) return null;
  return switch (targets['energy_basis']) {
    'body' => '내 체격·활동량에 맞춘 한 끼 목표 ${kcal}kcal',
    _ => '성별·나이 평균 한 끼 목표 ${kcal}kcal',
  };
}

MealCandidate? _candidate(Map<String, dynamic> m, MealPlanRequest request) {
  final name = '${m['name'] ?? ''}'.trim();
  final ingredients = [
    for (final i in m['ingredients'] as List? ?? const [])
      if (i is Map<String, dynamic>) _ingredient(i, request),
  ].where((i) => i.name.isNotEmpty && i.grams > 0).toList();
  if (name.isEmpty || ingredients.isEmpty) return null;

  final nutrients = <Nutrient, NutrientResult>{};
  for (final row in m['nutrients'] as List? ?? const []) {
    if (row is! Map) continue;
    final nutrient = _serverNutrients[row['key']];
    final target = (row['target'] as num?)?.toDouble();
    if (nutrient == null || target == null || target <= 0) continue;
    nutrients[nutrient] = NutrientResult(
      value: (row['amount'] as num?)?.toDouble() ?? 0,
      target: target,
      fixedStatus: _status(row['status']),
      note: row['note'] as String?,
    );
  }

  return MealCandidate(
    name: name,
    description: '${m['description'] ?? ''}'.trim(),
    cooking: guessCooking(name),
    dishes: const [],
    steps: [for (final s in m['steps'] as List? ?? const []) '$s'],
    ingredients: ingredients,
    nutrients: nutrients,
    // 서버 점수는 0~100, 앱 순위 점수는 0~1 근처라 맞춰 줌
    nutritionScore: ((m['score'] as num?)?.toDouble() ?? 0) / 100,
    suggestions: [
      for (final s in m['suggestions'] as List? ?? const [])
        if (s is Map<String, dynamic>) _suggestion(s),
    ],
    revised: m['revised'] == true,
    issues: [for (final i in m['issues'] as List? ?? const []) '$i'],
  );
}

MealIngredient _ingredient(Map<String, dynamic> i, MealPlanRequest request) {
  final name = '${i['name'] ?? ''}'.trim();
  return MealIngredient(
    name: name,
    grams: (i['grams'] as num?)?.toDouble() ?? 0,
    source: _sourceOf(name, request),
    category: findComposition(name)?.category ?? '기타',
    hasNutrition: i['matched'] != null || i['match_method'] == 'skip',
    estimated: i['estimated'] == true,
  );
}

IntakeStatus? _status(Object? value) => switch (value) {
  'low' => IntakeStatus.low,
  'ok' => IntakeStatus.ok,
  'high' => IntakeStatus.high,
  'unknown' => IntakeStatus.unknown,
  _ => null,
};

/// 예: "단감 100g → 비타민 C 45%→132%, 식이섬유 30%→60%"
MealSuggestion _suggestion(Map<String, dynamic> s) {
  final fills = [
    for (final f in s['fills'] as List? ?? const [])
      if (f is Map) '${f['label']} ${f['before']}%→${f['after']}%',
  ];
  final peak = s['peak'] == true ? '지금이 제일 맛있는 때' : null;
  return MealSuggestion(
    name: '${s['name'] ?? ''}',
    grams: (s['grams'] as num?)?.toDouble() ?? 0,
    reason: [...fills.take(2), ?peak].join(', '),
  );
}

/// 이름이 같거나 한쪽이 다른 쪽을 품으면 같은 재료로 봄
/// (한 글자 재료는 정확히 같을 때만: 무 ≠ 무침)
bool _sameFood(String a, String b) {
  final x = a.replaceAll(' ', '');
  final y = b.replaceAll(' ', '');
  if (x.isEmpty || y.isEmpty) return false;
  if (x == y) return true;
  if (x.length < 2 || y.length < 2) return false;
  return x.contains(y) || y.contains(x);
}

IngredientSource _sourceOf(String name, MealPlanRequest request) {
  if (request.pantry.any((p) => _sameFood(name, p.name))) {
    return IngredientSource.pantry;
  }
  if (request.seasonal.any((s) => _sameFood(name, s))) {
    return IngredientSource.seasonal;
  }
  if (request.basics && basicIngredientNames.any((b) => _sameFood(name, b))) {
    return IngredientSource.basic;
  }
  return IngredientSource.extra;
}

/// 메뉴 이름으로 조리법 추측 (취향 학습 특징에 씀)
String guessCooking(String name) {
  if (name.contains('구이')) return '구이';
  if (name.contains('볶음')) return '볶음';
  if (RegExp(r'(국|탕|전골)(\s|$)|찌개|국밥').hasMatch(name)) return '국/찌개';
  if (name.contains('샐러드')) return '샐러드';
  if (name.contains('조림')) return '조림';
  return '기타';
}
