import '../utils/intake_target.dart';
import 'nutrition.dart';

/// 재료 출처. 결과 화면에서 색으로 구분
enum IngredientSource {
  pantry('집 재료'),
  seasonal('제철'),
  basic('기본 재료'),
  extra('추가');

  const IngredientSource(this.label);

  final String label;

  static IngredientSource parse(Object? value) =>
      values.asNameMap()[value] ?? IngredientSource.extra;
}

/// 집에 있는 재료 하나. [grams]를 모르면 null (기본량 사용)
class PantryItem {
  const PantryItem({required this.name, this.grams});

  final String name;
  final double? grams;

  Map<String, Object> toJson() => {'name': name, 'grams': ?grams};
}

/// 앱 → 서버 식단 요청. 신체 정보는 없고 목표 숫자만 들어감
class MealPlanRequest {
  const MealPlanRequest({
    required this.month,
    required this.slot,
    required this.pantry,
    required this.seasonal,
    required this.target,
    this.basics = true,
    this.likes = const [],
    this.dislikes = const [],
    this.exclude = const [],
  });

  final int month;
  final MealSlot slot;
  final List<PantryItem> pantry;
  final List<String> seasonal;
  final NutrientAmounts target;

  /// 쌀밥·달걀 같은 기본 재료가 집에 있다고 볼지
  final bool basics;
  final List<String> likes;
  final List<String> dislikes;
  final List<String> exclude;

  Map<String, Object> toJson() => {
    'month': month,
    'slot': slot.label,
    'pantry': [for (final item in pantry) item.toJson()],
    'seasonal': seasonal,
    'basics': basics,
    'target': nutrientsToJson(target),
    'likes': likes,
    'dislikes': dislikes,
    'exclude': exclude,
    'count': 3,
  };

  /// 같은 요청인지 비교하는 키 (취향 요약은 빼서 결과 저장을 재사용)
  String get cacheKey {
    final names = [
      for (final item in pantry) '${item.name}:${item.grams ?? ''}',
    ]..sort();
    final seasonalNames = [...seasonal]..sort();
    final excluded = [...exclude]..sort();
    final kcal = (target[Nutrient.energy] ?? 0).round();
    return [
      month,
      slot.name,
      basics,
      kcal,
      names.join(','),
      seasonalNames.join(','),
      excluded.join(','),
    ].join('|');
  }
}

/// 메뉴에 들어간 재료 하나 (보정된 그램)
class MealIngredient {
  const MealIngredient({
    required this.name,
    required this.grams,
    required this.source,
    this.category = '기타',
    this.hasNutrition = true,
  });

  final String name;
  final double grams;
  final IngredientSource source;

  /// 육류·수산물·채소·과일·곡물·기타 (학습 특징에 씀)
  final String category;

  /// 성분표에 없어서 영양 계산에서 빠졌으면 false
  final bool hasNutrition;

  factory MealIngredient.fromJson(Map<String, dynamic> json) => MealIngredient(
    name: '${json['name'] ?? ''}',
    grams: (json['grams'] as num?)?.toDouble() ?? 0,
    source: IngredientSource.parse(json['source']),
    category: normalizeCategory(json['category']),
    hasNutrition: json['hasNutrition'] != false,
  );

  Map<String, Object> toJson() => {
    'name': name,
    'grams': grams,
    'source': source.name,
    'category': category,
    'hasNutrition': hasNutrition,
  };
}

/// 서버(DB 카테고리)와 앱 예시 표의 카테고리 이름을 하나로 맞춤
String normalizeCategory(Object? value) => switch ('${value ?? ''}') {
  '축산물' || '육류' || 'livestock' => '육류',
  '수산물' || 'seafood' => '수산물',
  '채소' || 'vegetable' || '버섯' || 'mushroom' => '채소',
  '과일' || 'fruit' => '과일',
  '곡물' || 'grain' => '곡물',
  _ => '기타',
};

/// "이걸 더하면 좋아요" 추천 재료
class MealSuggestion {
  const MealSuggestion({
    required this.name,
    required this.reason,
    required this.grams,
  });

  final String name;
  final String reason;
  final double grams;

  factory MealSuggestion.fromJson(Map<String, dynamic> json) => MealSuggestion(
    name: '${json['name'] ?? ''}',
    reason: '${json['reason'] ?? ''}',
    grams: (json['grams'] as num?)?.toDouble() ?? 0,
  );

  Map<String, Object> toJson() => {
    'name': name,
    'reason': reason,
    'grams': grams,
  };
}

/// 메뉴 후보 하나 (영양 계산·보정까지 끝난 상태)
class MealCandidate {
  const MealCandidate({
    required this.name,
    required this.cooking,
    required this.dishes,
    required this.steps,
    required this.ingredients,
    required this.nutrients,
    required this.nutritionScore,
    this.suggestions = const [],
  });

  final String name;

  /// 구이·볶음·국/찌개·샐러드·조림·기타
  final String cooking;
  final List<String> dishes;
  final List<String> steps;
  final List<MealIngredient> ingredients;
  final Map<Nutrient, NutrientResult> nutrients;

  /// 영양 맞춤 점수 (높을수록 목표에 잘 맞음)
  final double nutritionScore;
  final List<MealSuggestion> suggestions;

  factory MealCandidate.fromJson(Map<String, dynamic> json) {
    final rawNutrients = json['nutrients'];
    return MealCandidate(
      name: '${json['name'] ?? '추천 메뉴'}',
      cooking: '${json['cooking'] ?? '기타'}',
      dishes: [for (final d in json['dishes'] as List? ?? const []) '$d'],
      steps: [for (final s in json['steps'] as List? ?? const []) '$s'],
      ingredients: [
        for (final i in json['ingredients'] as List? ?? const [])
          if (i is Map<String, dynamic>) MealIngredient.fromJson(i),
      ],
      nutrients: {
        if (rawNutrients is Map)
          for (final MapEntry(:key, :value) in rawNutrients.entries)
            if (Nutrient.byKey[key] case final nutrient? when value is Map)
              nutrient: NutrientResult(
                value: (value['value'] as num?)?.toDouble() ?? 0,
                target: (value['target'] as num?)?.toDouble() ?? 0,
              ),
      },
      nutritionScore: (json['nutrition_score'] as num?)?.toDouble() ?? 0,
      suggestions: [
        for (final s in json['suggest'] as List? ?? const [])
          if (s is Map<String, dynamic>) MealSuggestion.fromJson(s),
      ],
    );
  }

  Map<String, Object> toJson() => {
    'name': name,
    'cooking': cooking,
    'dishes': dishes,
    'steps': steps,
    'ingredients': [for (final i in ingredients) i.toJson()],
    'nutrients': {
      for (final MapEntry(:key, :value) in nutrients.entries)
        key.key: {'value': value.value, 'target': value.target},
    },
    'nutrition_score': nutritionScore,
    'suggest': [for (final s in suggestions) s.toJson()],
  };
}

/// 서버 응답 전체
class MealPlanResult {
  const MealPlanResult({
    required this.candidates,
    this.modelVersion,
    this.demo = false,
  });

  final List<MealCandidate> candidates;
  final String? modelVersion;

  /// 앱 안 예시 계산기로 만든 결과면 true (화면에 "예시 데이터" 표시)
  final bool demo;

  factory MealPlanResult.fromJson(Map<String, dynamic> json) => MealPlanResult(
    candidates: [
      for (final c in json['candidates'] as List? ?? const [])
        if (c is Map<String, dynamic>) MealCandidate.fromJson(c),
    ],
    modelVersion: json['model_version'] as String?,
    demo: json['demo'] == true,
  );

  Map<String, Object> toJson() => {
    'candidates': [for (final c in candidates) c.toJson()],
    'model_version': ?modelVersion,
    'demo': demo,
  };
}
