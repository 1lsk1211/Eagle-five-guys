import 'package:flutter_test/flutter_test.dart';

import 'package:seasonal_table_seasonal_food/data/meal_plan_api.dart';
import 'package:seasonal_table_seasonal_food/data/meal_recommend_parser.dart';
import 'package:seasonal_table_seasonal_food/models/body_profile.dart';
import 'package:seasonal_table_seasonal_food/models/meal_plan.dart';
import 'package:seasonal_table_seasonal_food/models/nutrition.dart';
import 'package:seasonal_table_seasonal_food/utils/intake_target.dart';

/// 정해진 결과나 오류를 돌려주는 가짜 서버
class _FakeApi implements MealPlanApi {
  _FakeApi(this.answer);

  final Future<MealPlanResult> Function() answer;
  int calls = 0;

  @override
  Future<MealPlanResult> plan(MealPlanRequest request) {
    calls++;
    return answer();
  }
}

void main() {
  int bornAgo(int age) => DateTime.now().year - age;

  final profile = BodyProfile(
    sex: Sex.female,
    birthYear: bornAgo(10),
    heightCm: 140,
    weightKg: 33,
    activity: ActivityLevel.active,
  );

  MealPlanRequest request({
    BodyProfile? body,
    List<String> exclude = const [],
    bool basics = true,
    List<String> likes = const [],
    List<String> dislikes = const [],
  }) => MealPlanRequest(
    month: 11,
    slot: MealSlot.lunch,
    pantry: const [PantryItem(name: '두부', grams: 150)],
    seasonal: const ['무', '고등어', '땅콩'],
    target: mealTargets(body, MealSlot.lunch),
    profile: body,
    basics: basics,
    exclude: exclude,
    likes: likes,
    dislikes: dislikes,
  );

  /// 서버 응답 예시 (가이드 형식 그대로)
  Map<String, dynamic> serverAnswer() => {
    'profile': {'sex': 'F', 'birth_year': bornAgo(10)},
    'meal_share': 0.35,
    'month': 11,
    'targets': {'age': 10, 'energy_kcal': 630.4, 'energy_basis': 'body'},
    'menus': [
      {
        'name': '고등어 무조림 정식',
        'description': '무를 깔고 고등어를 졸인 한 끼',
        'steps': ['무를 썰어요.', '고등어를 올려 졸여요.'],
        'revised': true,
        'score': 82,
        'ok': true,
        'scale': 1.1,
        'ingredients': [
          {
            'name': '고등어',
            'grams': 90,
            'original_grams': 80,
            'matched': {'code': 'A1', 'name': '고등어, 생것'},
            'match_method': 'rep_name',
            'estimated': false,
            'seasoning': false,
          },
          {
            'name': '무',
            'grams': 100,
            'matched': {'code': 'A2', 'name': '무, 생것'},
            'estimated': false,
          },
          {
            'name': '두부',
            'grams': 80,
            'matched': {'code': 'A3', 'name': '두부'},
            'estimated': true,
          },
          {
            'name': '쌀밥',
            'grams': 180,
            'matched': {'code': 'A4', 'name': '밥'},
          },
          {'name': '묵은지', 'grams': 30, 'matched': null},
          {'name': '물', 'grams': 200, 'matched': null, 'match_method': 'skip'},
        ],
        'nutrients': [
          {
            'key': 'energy_kcal',
            'label': '에너지',
            'unit': 'kcal',
            'amount': 610,
            'target': 630,
            'percent': 97,
            'status': 'ok',
          },
          {
            'key': 'protein_g',
            'amount': 30,
            'target': 14,
            'status': 'ok',
            'note': '칼로리의 20% (기준 10~20%)',
          },
          {'key': 'vit_c_mg', 'amount': 9, 'target': 20, 'status': 'low'},
          {'key': 'iron_mg', 'amount': 1, 'target': 3, 'status': 'unknown'},
          {'key': 'sat_fat_g', 'amount': 3, 'target': 5, 'status': 'ok'},
          {'key': 'thiamin_mg', 'amount': 0.1, 'target': null},
        ],
        'ratios': {'carb': 55, 'protein': 20, 'fat': 25},
        'issues': ['성분표에서 찾지 못한 재료가 많아 계산이 부정확할 수 있어요.'],
        'unmatched': ['묵은지'],
        'feedback': null,
        'suggestions': [
          {
            'name': '단감',
            'item': '감, 단감, 생것',
            'code': 'B1',
            'grams': 100,
            'peak': true,
            'kcal': 50,
            'fills': [
              {'key': 'vit_c_mg', 'label': '비타민 C', 'before': 45, 'after': 132},
            ],
          },
        ],
      },
      {
        'name': '땅콩 무침',
        'ingredients': [
          {
            'name': '땅콩',
            'grams': 30,
            'matched': {'code': 'C1', 'name': '땅콩'},
          },
        ],
      },
      {'name': '', 'ingredients': []},
    ],
  };

  group('meal-recommend 요청', () {
    test('내 정보는 성별·태어난 해에 키·몸무게·활동량까지 같이 보냄', () {
      final json = request(body: profile).toRecommendJson();
      expect(json['month'], 11);
      expect(json['count'], 3);
      expect(json['meal_share'], MealSlot.lunch.share);
      expect(json['profile'], {
        'sex': 'F',
        'birth_year': bornAgo(10),
        'height_cm': 140.0,
        'weight_kg': 33.0,
        'activity_level': 'active',
      });
    });

    test('폰에서 배운 취향과 빼고 싶은 재료를 preferences로 보냄', () {
      final json = request(
        body: profile,
        likes: ['두부', '땅콩', '고등어'],
        dislikes: ['가지'],
        exclude: ['땅콩'],
      ).toRecommendJson();
      expect(json['preferences'], {
        // 빼고 싶은 재료는 좋아하는 재료에서 빠지고 싫어하는 재료로 감
        'likes': ['두부', '고등어'],
        'dislikes': ['땅콩', '가지'],
      });
    });

    test('취향이 없으면 preferences를 안 보냄', () {
      expect(
        request(body: profile).toRecommendJson().containsKey('preferences'),
        isFalse,
      );
    });

    test('내 정보가 없으면 profile을 안 보냄', () {
      expect(request().toRecommendJson().containsKey('profile'), isFalse);
    });

    test('기본 재료는 집 재료로, 빼고 싶은 재료는 미리 걸러서 보냄', () {
      final json = request(body: profile, exclude: ['땅콩']).toRecommendJson();
      expect(json['foods'], ['무', '고등어']);
      final pantry = [
        for (final p in json['pantry'] as List) (p as Map)['name'],
      ];
      expect(pantry.first, '두부');
      expect(pantry, containsAll(['쌀밥', '달걀']));

      final noBasics = request(body: profile, basics: false).toRecommendJson();
      expect(noBasics['pantry'], hasLength(1));
    });

    test('남자는 M으로 보냄', () {
      final man = BodyProfile(
        sex: Sex.male,
        birthYear: bornAgo(30),
        heightCm: 175,
        weightKg: 70,
      );
      final json = man.toServerJson();
      expect(json['sex'], 'M');
      expect(json['activity_level'], 'low');
    });

    test('활동량 이름은 서버 이름으로 바꿔서 보냄', () {
      expect(ActivityLevel.veryActive.serverName, 'very_active');
      expect(ActivityLevel.sedentary.serverName, 'sedentary');
    });

    test('성별·나이가 다르면 저장된 결과를 다시 안 씀', () {
      final other = BodyProfile(
        sex: Sex.male,
        birthYear: bornAgo(10),
        heightCm: 140,
        weightKg: 33,
        activity: ActivityLevel.active,
      );
      expect(
        request(body: profile).cacheKey,
        isNot(request(body: other).cacheKey),
      );
    });
  });

  group('meal-recommend 응답 읽기', () {
    test('메뉴·재료·영양·추천을 앱 모델로 바꿈', () {
      final result = parseRecommendResponse(
        serverAnswer(),
        request(body: profile, exclude: ['땅콩']),
      );
      expect(result.demo, isFalse);
      expect(result.targetNote, '내 체격·활동량에 맞춘 한 끼 목표 630kcal');
      // 땅콩 메뉴는 빼고, 이름 없는 메뉴도 버림
      expect(result.candidates, hasLength(1));
      final meal = result.candidates.single;
      expect(meal.name, '고등어 무조림 정식');
      expect(meal.description, '무를 깔고 고등어를 졸인 한 끼');
      expect(meal.cooking, '조림');
      expect(meal.revised, isTrue);
      expect(meal.nutritionScore, closeTo(0.82, 1e-9));
      expect(meal.steps, hasLength(2));
      expect(meal.issues, hasLength(1));

      final byName = {for (final i in meal.ingredients) i.name: i};
      expect(byName['고등어']!.source, IngredientSource.seasonal);
      expect(byName['무']!.source, IngredientSource.seasonal);
      expect(byName['두부']!.source, IngredientSource.pantry);
      expect(byName['두부']!.estimated, isTrue);
      expect(byName['쌀밥']!.source, IngredientSource.basic);
      expect(byName['묵은지']!.hasNutrition, isFalse);
      expect(byName['묵은지']!.source, IngredientSource.extra);
      expect(byName['물']!.hasNutrition, isTrue);

      // 앱에 없는 영양소(포화지방·티아민)와 목표 없는 줄은 뺌
      expect(
        meal.nutrients.keys,
        unorderedEquals([
          Nutrient.energy,
          Nutrient.protein,
          Nutrient.vitaminC,
          Nutrient.iron,
        ]),
      );
      final energy = meal.nutrients[Nutrient.energy]!;
      expect(energy.value, 610);
      expect(energy.target, 630);
      // 단백질은 앱 계산(214%)이 아니라 서버 상태를 씀
      final protein = meal.nutrients[Nutrient.protein]!;
      expect(protein.statusFor(Nutrient.protein), IntakeStatus.ok);
      expect(protein.note, contains('칼로리의 20%'));
      expect(
        meal.nutrients[Nutrient.iron]!.statusFor(Nutrient.iron),
        IntakeStatus.unknown,
      );

      final suggestion = meal.suggestions.single;
      expect(suggestion.name, '단감');
      expect(suggestion.grams, 100);
      expect(suggestion.reason, '비타민 C 45%→132%, 지금이 제일 맛있는 때');
    });

    test('저장했다가 다시 읽어도 서버 정보가 남음', () {
      final result = parseRecommendResponse(
        serverAnswer(),
        request(body: profile),
      );
      final again = MealPlanResult.fromJson(result.toJson());
      expect(again.targetNote, result.targetNote);
      final meal = again.candidates.first;
      expect(meal.description, isNotEmpty);
      expect(meal.revised, isTrue);
      expect(meal.issues, hasLength(1));
      expect(
        meal.ingredients.firstWhere((i) => i.name == '두부').estimated,
        isTrue,
      );
      final protein = meal.nutrients[Nutrient.protein]!;
      expect(protein.fixedStatus, IntakeStatus.ok);
      expect(protein.note, isNotNull);
    });

    test('메뉴 이름으로 조리법을 추측', () {
      expect(guessCooking('고등어구이 정식'), '구이');
      expect(guessCooking('버섯 된장국 정식'), '국/찌개');
      expect(guessCooking('김치찌개'), '국/찌개');
      expect(guessCooking('잔치국수'), '기타');
      expect(guessCooking('단호박 샐러드'), '샐러드');
    });
  });

  group('서버 오류 문구', () {
    test('오류 코드별로 알맞은 문구', () {
      String text(int status, String code) =>
          ServerMealPlanApi.describeError(status, {'error': code});
      expect(text(400, 'profile_required'), contains('내 정보'));
      expect(text(400, 'no_targets_for_age'), contains('3세'));
      expect(text(502, 'upstream_error'), contains('AI 추천'));
      expect(text(429, 'rate_limited'), contains('요청이 많아요'));
      expect(text(504, 'timeout'), contains('늦어요'));
      expect(text(502, 'no_menus'), contains('메뉴를 만들지 못했어요'));
      expect(
        ServerMealPlanApi.describeError(404, null),
        contains('meal-recommend'),
      );
      expect(ServerMealPlanApi.describeError(500, null), contains('500'));
    });
  });

  group('서버 → 예시 계산기 바꾸기', () {
    test('Supabase 설정이 없으면 예시 계산기로 바꾸고 이유를 남김', () async {
      final api = FallbackMealPlanApi(
        fallback: const DemoMealPlanApi(delay: Duration.zero),
      );
      final result = await api.plan(request(body: profile));
      expect(result.demo, isTrue);
      expect(result.notice, contains('예시 성분표'));
      expect(result.candidates, isNotEmpty);
    });

    test('내 정보가 없으면 서버를 안 부르고 예시 계산기로', () async {
      final api = FallbackMealPlanApi(
        primary: _FakeApi(() => throw const MealPlanUnavailable('내 정보가 없어서')),
        fallback: const DemoMealPlanApi(delay: Duration.zero),
      );
      final result = await api.plan(request());
      expect(result.demo, isTrue);
      expect(result.notice, '내 정보가 없어서');
    });

    test('서버가 답을 주면 그대로 씀', () async {
      final server = _FakeApi(
        () async =>
            parseRecommendResponse(serverAnswer(), request(body: profile)),
      );
      final api = FallbackMealPlanApi(
        primary: server,
        fallback: const DemoMealPlanApi(delay: Duration.zero),
      );
      final result = await api.plan(request(body: profile));
      expect(server.calls, 1);
      expect(result.demo, isFalse);
      expect(result.candidates.first.name, '고등어 무조림 정식');
    });

    test('서버가 실패하면 예시로 숨기지 않고 오류를 보여줌', () async {
      final api = FallbackMealPlanApi(
        primary: _FakeApi(() => throw const MealPlanException('응답이 너무 늦어요.')),
        fallback: const DemoMealPlanApi(delay: Duration.zero),
      );
      await expectLater(
        api.plan(request(body: profile)),
        throwsA(isA<MealPlanException>()),
      );
    });
  });
}
