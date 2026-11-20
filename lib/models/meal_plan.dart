import '../data/demo_composition.dart';
import '../utils/intake_target.dart';
import 'body_profile.dart';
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

/// 앱 → 서버 식단 요청
class MealPlanRequest {
  const MealPlanRequest({
    required this.month,
    required this.slot,
    required this.pantry,
    required this.seasonal,
    required this.target,
    this.profile,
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

  /// 내 정보. 없으면 서버(meal-recommend)를 못 불러서 앱 안 예시 계산기로 감
  final BodyProfile? profile;

  /// 쌀밥·달걀 같은 기본 재료가 집에 있다고 볼지
  final bool basics;

  /// 👍/👎로 배운 좋아하는/싫어하는 재료 이름 (폰의 취향 모델)
  final List<String> likes;
  final List<String> dislikes;
  final List<String> exclude;

  /// 빼고 싶은 재료가 들어간 이름인지
  bool isExcluded(String name) => exclude.any(
    (word) => word.trim().isNotEmpty && name.contains(word.trim()),
  );

  /// 서버 함수 `meal-recommend` 요청 본문
  ///
  /// 서버가 기본 재료를 따로 안 받아서 집 재료에 넣음.
  /// 빼고 싶은 재료는 앱에서 미리 거르고, 싫어하는 재료로도 같이 보냄
  Map<String, Object> toRecommendJson() {
    final pantryItems = [
      for (final item in pantry)
        if (!isExcluded(item.name)) item,
    ];
    if (basics) {
      for (final name in basicIngredientNames) {
        if (!isExcluded(name) && !pantryItems.any((p) => p.name == name)) {
          pantryItems.add(PantryItem(name: name));
        }
      }
    }
    return {
      'month': month,
      'foods': [
        for (final name in seasonal)
          if (!isExcluded(name)) name,
      ].take(40).toList(),
      'pantry': [for (final item in pantryItems.take(20)) item.toJson()],
      'count': 3,
      'meal_share': slot.share,
      'profile': ?profile?.toServerJson(),
      'preferences': ?_preferencesJson(),
    };
  }

  /// 서버가 AI 요청과 메뉴 순서에 반영하는 취향. 빼고 싶은 재료도 싫어하는 재료로 같이 보냄
  ///
  /// 로그인 안 해도 되게 폰의 취향을 요청마다 보냄 (서버엔 저장 안 됨). 없으면 null
  Map<String, Object>? _preferencesJson() {
    final dislikeNames = <String>{
      for (final word in exclude)
        if (word.trim().isNotEmpty) word.trim(),
      ...dislikes,
    }.take(6).toList();
    final likeNames = [
      for (final name in likes)
        if (!dislikeNames.contains(name) && !isExcluded(name)) name,
    ].take(6).toList();
    if (likeNames.isEmpty && dislikeNames.isEmpty) return null;
    return {'likes': likeNames, 'dislikes': dislikeNames};
  }

  /// 같은 요청인지 비교하는 키 (취향 요약은 빼서 결과 저장을 재사용)
  String get cacheKey {
    // 서버 목표가 성별·나이로 정해져서 키에 넣음
    final body = switch (profile) {
      final p? => '${p.sex.name}${p.birthYear}',
      null => '',
    };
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
      body,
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
    this.estimated = false,
  });

  final String name;
  final double grams;
  final IngredientSource source;

  /// 육류·수산물·채소·과일·곡물·기타 (학습 특징에 씀)
  final String category;

  /// 성분표에 없어서 영양 계산에서 빠졌으면 false
  final bool hasNutrition;

  /// 성분표에서 비슷한 이름으로 찾아서 영양값이 추정이면 true
  final bool estimated;

  factory MealIngredient.fromJson(Map<String, dynamic> json) => MealIngredient(
    name: '${json['name'] ?? ''}',
    grams: (json['grams'] as num?)?.toDouble() ?? 0,
    source: IngredientSource.parse(json['source']),
    category: normalizeCategory(json['category']),
    hasNutrition: json['hasNutrition'] != false,
    estimated: json['estimated'] == true,
  );

  Map<String, Object> toJson() => {
    'name': name,
    'grams': grams,
    'source': source.name,
    'category': category,
    'hasNutrition': hasNutrition,
    'estimated': estimated,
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
    this.description = '',
    this.revised = false,
    this.issues = const [],
  });

  final String name;

  /// 한 줄 소개 (서버 메뉴만)
  final String description;

  /// 영양 계산 결과를 보고 AI가 한 번 고친 메뉴면 true
  final bool revised;

  /// 서버가 찾은 문제 (예: "성분표에서 찾지 못한 재료가 많아…")
  final List<String> issues;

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
                fixedStatus: IntakeStatus.values.asNameMap()[value['status']],
                note: value['note'] as String?,
              ),
      },
      nutritionScore: (json['nutrition_score'] as num?)?.toDouble() ?? 0,
      suggestions: [
        for (final s in json['suggest'] as List? ?? const [])
          if (s is Map<String, dynamic>) MealSuggestion.fromJson(s),
      ],
      description: '${json['description'] ?? ''}',
      revised: json['revised'] == true,
      issues: [for (final i in json['issues'] as List? ?? const []) '$i'],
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
        key.key: {
          'value': value.value,
          'target': value.target,
          'status': ?value.fixedStatus?.name,
          'note': ?value.note,
        },
    },
    'nutrition_score': nutritionScore,
    'suggest': [for (final s in suggestions) s.toJson()],
    'description': description,
    'revised': revised,
    'issues': issues,
  };
}

/// 서버 응답 전체
class MealPlanResult {
  const MealPlanResult({
    required this.candidates,
    this.modelVersion,
    this.demo = false,
    this.notice,
    this.targetNote,
  });

  final List<MealCandidate> candidates;
  final String? modelVersion;

  /// 앱 안 예시 계산기로 만든 결과면 true (화면에 "예시 데이터" 표시)
  final bool demo;

  /// 예시 계산기로 바꾼 이유 (화면 위 안내 문구)
  final String? notice;

  /// 한 끼 목표 설명 (예: "내 체격·활동량에 맞춘 한 끼 목표 693kcal")
  final String? targetNote;

  factory MealPlanResult.fromJson(Map<String, dynamic> json) => MealPlanResult(
    candidates: [
      for (final c in json['candidates'] as List? ?? const [])
        if (c is Map<String, dynamic>) MealCandidate.fromJson(c),
    ],
    modelVersion: json['model_version'] as String?,
    demo: json['demo'] == true,
    notice: json['notice'] as String?,
    targetNote: json['target_note'] as String?,
  );

  Map<String, Object> toJson() => {
    'candidates': [for (final c in candidates) c.toJson()],
    'model_version': ?modelVersion,
    'demo': demo,
    'notice': ?notice,
    'target_note': ?targetNote,
  };
}
