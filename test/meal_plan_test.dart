import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:seasonal_table_seasonal_food/data/demo_composition.dart';
import 'package:seasonal_table_seasonal_food/data/meal_plan_api.dart';
import 'package:seasonal_table_seasonal_food/data/taste_model.dart';
import 'package:seasonal_table_seasonal_food/models/body_profile.dart';
import 'package:seasonal_table_seasonal_food/models/meal_plan.dart';
import 'package:seasonal_table_seasonal_food/models/nutrition.dart';
import 'package:seasonal_table_seasonal_food/utils/candidate_ranker.dart';
import 'package:seasonal_table_seasonal_food/utils/intake_target.dart';
import 'package:seasonal_table_seasonal_food/utils/meal_features.dart';
import 'package:seasonal_table_seasonal_food/utils/meal_nutrition.dart';

void main() {
  /// 올해 [age]살이 되는 태어난 해
  int bornAgo(int age) => DateTime.now().year - age;

  group('한 끼 목표 계산', () {
    test('25세 여자 162cm 55kg 저활동은 하루 2,000kcal', () {
      final profile = BodyProfile(
        sex: Sex.female,
        birthYear: bornAgo(25),
        heightCm: 162,
        weightKg: 55,
      );
      expect(dailyEnergy(profile), 2000);
    });

    test('25세 남자 175cm 70kg 저활동은 하루 2,700kcal', () {
      final profile = BodyProfile(
        sex: Sex.male,
        birthYear: bornAgo(25),
        heightCm: 175,
        weightKg: 70,
      );
      expect(dailyEnergy(profile), 2700);
    });

    test('활동량이 많을수록 필요 열량이 늘어남', () {
      int kcal(ActivityLevel level) => dailyEnergy(
        BodyProfile(
          sex: Sex.male,
          birthYear: bornAgo(30),
          heightCm: 175,
          weightKg: 70,
          activity: level,
        ),
      );
      expect(kcal(ActivityLevel.sedentary), lessThan(kcal(ActivityLevel.low)));
      expect(kcal(ActivityLevel.low), lessThan(kcal(ActivityLevel.active)));
      expect(
        kcal(ActivityLevel.active),
        lessThan(kcal(ActivityLevel.veryActive)),
      );
    });

    test('점심 목표는 하루의 35%, 탄·단·지는 60/15/25%', () {
      final lunch = mealTargets(null, MealSlot.lunch);
      expect(lunch[Nutrient.energy], closeTo(700, 0.01));
      expect(lunch[Nutrient.carbohydrate], closeTo(700 * 0.6 / 4, 0.01));
      expect(lunch[Nutrient.protein], closeTo(700 * 0.15 / 4, 0.01));
      expect(lunch[Nutrient.fat], closeTo(700 * 0.25 / 9, 0.01));
    });

    test('범위 밖 입력과 3세 미만은 막음', () {
      expect(
        BodyProfile.validate(birthYear: 1800, heightCm: 170, weightKg: 60),
        isNotNull,
      );
      expect(
        BodyProfile.validate(
          birthYear: bornAgo(25),
          heightCm: 300,
          weightKg: 60,
        ),
        isNotNull,
      );
      expect(
        BodyProfile.validate(birthYear: bornAgo(2), heightCm: 85, weightKg: 12),
        isNotNull,
      );
      expect(
        BodyProfile.validate(
          birthYear: bornAgo(4),
          heightCm: 103,
          weightKg: 16,
        ),
        isNull,
      );
    });

    test('3~18세는 어린이·청소년 공식 (10세 남자 140cm 35kg 저활동 1,900kcal)', () {
      // 88.5 − 61.9×10 + 1.13×(26.7×35 + 903×1.4) + 성장 25 = 약 1,979
      final boy = BodyProfile(
        sex: Sex.male,
        birthYear: bornAgo(10),
        heightCm: 140,
        weightKg: 35,
      );
      expect(boy.isChild, isTrue);
      expect(dailyEnergy(boy), 1900);
    });

    test('3~5세는 남녀 같은 열량', () {
      BodyProfile kid(Sex sex) => BodyProfile(
        sex: sex,
        birthYear: bornAgo(4),
        heightCm: 103,
        weightKg: 16,
      );
      expect(dailyEnergy(kid(Sex.male)), dailyEnergy(kid(Sex.female)));
    });

    test('나이·성별에 맞는 영양소 기준 (13세 여자 칼슘 900, 철 16)', () {
      final girl = BodyProfile(
        sex: Sex.female,
        birthYear: bornAgo(13),
        heightCm: 155,
        weightKg: 45,
      );
      final daily = dailyTargets(girl);
      expect(daily[Nutrient.calcium], 900);
      expect(daily[Nutrient.iron], 16);
      // 70세는 비타민D 15, 나트륨 2,100
      final senior = dailyTargets(
        BodyProfile(
          sex: Sex.male,
          birthYear: bornAgo(70),
          heightCm: 168,
          weightKg: 65,
        ),
      );
      expect(senior[Nutrient.vitaminD], 15);
      expect(senior[Nutrient.sodium], 2100);
    });

    test('저장했다 불러온 내 정보가 같음', () {
      final profile = BodyProfile(
        sex: Sex.male,
        birthYear: bornAgo(40),
        heightCm: 180.5,
        weightKg: 77,
        activity: ActivityLevel.active,
      );
      final back = BodyProfile.fromJson(profile.toJson())!;
      expect(back.sex, Sex.male);
      expect(back.age, 40);
      expect(back.birthYear, bornAgo(40));
      expect(back.heightCm, 180.5);
      expect(back.activity, ActivityLevel.active);
    });

    test('예전 버전(나이로 저장)도 태어난 해로 읽음', () {
      final old = BodyProfile.fromJson({
        'sex': 'female',
        'age': 30,
        'heightCm': 160,
        'weightKg': 50,
      })!;
      expect(old.birthYear, bornAgo(30));
    });
  });

  group('영양 계산과 그램 보정', () {
    test('폐기율만큼 먹는 양이 줄어듦', () {
      final apple = findComposition('사과')!;
      expect(apple.edible(250), closeTo(250 * 0.88, 0.001));
    });

    test('섭취량은 먹는 양 / 100 × 100g당 값', () {
      final chicken = findComposition('닭')!;
      final total = sumNutrients([
        PlannedItem(
          name: chicken.name,
          grams: 200,
          source: IngredientSource.pantry,
          composition: chicken,
        ),
      ]);
      expect(total[Nutrient.protein], closeTo(46, 0.001));
    });

    test('보정하면 칼로리가 목표 ±10% 안으로 들어옴', () {
      final target = mealTargets(null, MealSlot.lunch);
      final items = [
        for (final name in ['닭가슴살', '상추', '사과', '포도', '쌀밥'])
          PlannedItem(
            name: name,
            grams: findComposition(name)!.defaultGrams,
            source: IngredientSource.pantry,
            composition: findComposition(name),
          ),
      ];
      adjustGrams(items, target);
      final kcal = sumNutrients(items)[Nutrient.energy]!;
      expect(kcal, closeTo(target[Nutrient.energy]!, 70));
    });

    test('집에 있는 양보다 많이 쓰지 않음', () {
      final target = mealTargets(null, MealSlot.dinner);
      final chicken = PlannedItem(
        name: '닭가슴살',
        grams: 50,
        source: IngredientSource.pantry,
        composition: findComposition('닭가슴살'),
        available: 50,
      );
      adjustGrams([chicken], target);
      expect(chicken.grams, lessThanOrEqualTo(50));
    });

    test('부족한 영양소를 채울 재료를 추천함', () {
      final target = mealTargets(null, MealSlot.lunch);
      final items = [
        PlannedItem(
          name: '쌀밥',
          grams: 210,
          source: IngredientSource.basic,
          composition: findComposition('쌀밥'),
        ),
      ];
      final results = evaluate(sumNutrients(items), target);
      expect(deficits(results), contains(Nutrient.protein));
      final suggestions = suggestFor(results, used: {'쌀밥'}, seasonal: const {});
      expect(suggestions, isNotEmpty);
      expect(suggestions.first.reason, contains('부족해요'));
    });
  });

  group('예시 식단 (서버 없이)', () {
    test('상추·사과·닭 + 제철 포도로 후보 3개를 만듦', () async {
      const api = DemoMealPlanApi(delay: Duration.zero);
      final result = await api.plan(
        MealPlanRequest(
          month: 11,
          slot: MealSlot.lunch,
          pantry: const [
            PantryItem(name: '상추'),
            PantryItem(name: '사과'),
            PantryItem(name: '닭', grams: 300),
          ],
          seasonal: const ['포도'],
          target: mealTargets(null, MealSlot.lunch),
        ),
      );
      expect(result.demo, isTrue);
      expect(result.candidates, hasLength(3));
      for (final c in result.candidates) {
        // 제철 포도가 꼭 들어감
        expect(c.ingredients.map((i) => i.name), contains('포도'));
        final energy = c.nutrients[Nutrient.energy]!;
        expect(energy.rate, inInclusiveRange(0.8, 1.2));
      }
    });

    test('빼고 싶은 재료는 안 넣음', () async {
      const api = DemoMealPlanApi(delay: Duration.zero);
      final result = await api.plan(
        MealPlanRequest(
          month: 11,
          slot: MealSlot.dinner,
          pantry: const [
            PantryItem(name: '고등어'),
            PantryItem(name: '무'),
          ],
          seasonal: const [],
          target: mealTargets(null, MealSlot.dinner),
          exclude: const ['달걀'],
        ),
      );
      for (final c in result.candidates) {
        expect(c.ingredients.map((i) => i.name), isNot(contains('달걀')));
      }
    });

    test('결과를 JSON으로 저장했다 불러와도 같음', () async {
      const api = DemoMealPlanApi(delay: Duration.zero);
      final result = await api.plan(
        MealPlanRequest(
          month: 11,
          slot: MealSlot.lunch,
          pantry: const [
            PantryItem(name: '두부'),
            PantryItem(name: '시금치'),
          ],
          seasonal: const [],
          target: mealTargets(null, MealSlot.lunch),
        ),
      );
      final back = MealPlanResult.fromJson(result.toJson());
      expect(back.candidates.first.name, result.candidates.first.name);
      expect(
        back.candidates.first.nutrients[Nutrient.protein]!.value,
        closeTo(
          result.candidates.first.nutrients[Nutrient.protein]!.value,
          1e-9,
        ),
      );
    });
  });

  group('취향 학습', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    Map<String, double> features(String ingredient) => {
      for (final name in featureNames) name: 0.0,
      'ing:$ingredient': 1.0,
    };

    test('👍를 누르면 그 특징의 가중치가 오르고, 👎는 내려감', () async {
      final taste = TasteModel();
      await taste.learn(features('닭가슴살'), FeedbackKind.like);
      expect(taste.weights['ing:닭가슴살'], greaterThan(0));
      await taste.learn(features('고등어'), FeedbackKind.dislike);
      expect(taste.weights['ing:고등어'], lessThan(0));
      expect(taste.feedbackCount, 2);
    });

    test('"이걸로 만들었어요"는 👍보다 더 크게 배움', () async {
      final a = TasteModel();
      final b = TasteModel();
      await a.learn(features('두부'), FeedbackKind.like);
      await b.learn(features('두부'), FeedbackKind.cooked);
      expect(b.weights['ing:두부']!, greaterThan(a.weights['ing:두부']!));
    });

    test('되돌리기와 초기화', () async {
      final taste = TasteModel();
      await taste.learn(features('사과'), FeedbackKind.like);
      await taste.undo();
      expect(taste.feedbackCount, 0);
      expect(taste.weights['ing:사과'] ?? 0, 0);
      await taste.learn(features('사과'), FeedbackKind.like);
      await taste.reset();
      expect(taste.weights, isEmpty);
    });

    test('폰에 저장했다 다시 불러옴', () async {
      final taste = TasteModel();
      await taste.learn(features('포도'), FeedbackKind.like);
      final loaded = TasteModel();
      await loaded.load();
      expect(loaded.feedbackCount, 1);
      expect(loaded.weights['ing:포도'], taste.weights['ing:포도']);
    });

    test('좋아하는 재료가 든 후보가 1등으로 올라옴', () async {
      MealCandidate meal(String name, String ingredient) => MealCandidate(
        name: name,
        cooking: '구이',
        dishes: const [],
        steps: const [],
        ingredients: [
          MealIngredient(
            name: ingredient,
            grams: 100,
            source: IngredientSource.pantry,
          ),
        ],
        nutrients: const {},
        nutritionScore: 0.5,
      );
      final chicken = meal('닭 메뉴', '닭가슴살');
      final fish = meal('고등어 메뉴', '고등어');
      final taste = TasteModel();
      for (var i = 0; i < 20; i++) {
        await taste.learn(encodeMeal(chicken), FeedbackKind.like);
        await taste.learn(encodeMeal(fish), FeedbackKind.dislike);
      }
      final ranked = rankCandidates(
        [fish, chicken],
        taste,
        exploreRate: 0,
        random: math.Random(1),
      );
      expect(ranked.ranked.first.candidate.name, '닭 메뉴');
      expect(taste.summary().likes, contains('닭가슴살'));
      expect(taste.summary().dislikes, contains('고등어'));
      // 서버에 보낼 건 재료 이름만
      final forServer = taste.ingredientSummary();
      expect(forServer.likes, contains('닭가슴살'));
      expect(forServer.dislikes, contains('고등어'));
      expect(forServer.likes.any((n) => n.endsWith('요리')), isFalse);
    });

    test('피드백이 없으면 취향 점수를 안 씀 (α = 0)', () {
      expect(TasteModel().alpha, 0);
    });
  });
}
