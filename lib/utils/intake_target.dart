import '../models/body_profile.dart';
import '../models/nutrition.dart';

/// 끼니와 하루 중 비율
enum MealSlot {
  breakfast('아침', 0.25),
  lunch('점심', 0.35),
  dinner('저녁', 0.30),
  snack('간식', 0.10);

  const MealSlot(this.label, this.share);

  final String label;
  final double share;
}

/// 내 정보를 안 넣었을 때 쓰는 성인 평균 (하루 2,000kcal 기준)
const defaultDailyEnergy = 2000;

/// 하루 에너지필요추정량(kcal). 2020 한국인 영양소 섭취기준, 성인(19세 이상).
/// 19세 미만은 19세로 계산 ([BodyProfile.ageForTargets])
///
/// 남자 = 662 − 9.53 × 나이 + PA × (15.91 × 몸무게 + 539.6 × 키(m))
/// 여자 = 354 − 6.91 × 나이 + PA × (9.36 × 몸무게 + 726 × 키(m))
/// 결과는 100kcal 단위로 내림
int dailyEnergy(BodyProfile profile) {
  final pa = profile.activity.paFor(profile.sex);
  final heightM = profile.heightCm / 100;
  final age = profile.ageForTargets;
  final kcal = switch (profile.sex) {
    Sex.male =>
      662 -
          9.53 * age +
          pa * (15.91 * profile.weightKg + 539.6 * heightM),
    Sex.female =>
      354 - 6.91 * age + pa * (9.36 * profile.weightKg + 726 * heightM),
  };
  return (kcal / 100).floor() * 100;
}

/// 하루 기준 (에너지 제외). 성인 19~49세 권장·충분섭취량, 나트륨·당류는 상한
///
/// 나중에 Supabase `intake_standard` 테이블이 생기면 나이대별 값으로 바꿀 예정
const _dailyMale = {
  Nutrient.fiber: 30.0,
  Nutrient.calcium: 800.0,
  Nutrient.iron: 10.0,
  Nutrient.potassium: 3500.0,
  Nutrient.sodium: 2300.0,
  Nutrient.vitaminA: 800.0,
  Nutrient.vitaminC: 100.0,
  Nutrient.folate: 400.0,
  Nutrient.vitaminD: 10.0,
};

const _dailyFemale = {
  Nutrient.fiber: 20.0,
  Nutrient.calcium: 700.0,
  Nutrient.iron: 14.0,
  Nutrient.potassium: 3500.0,
  Nutrient.sodium: 2300.0,
  Nutrient.vitaminA: 650.0,
  Nutrient.vitaminC: 100.0,
  Nutrient.folate: 400.0,
  Nutrient.vitaminD: 10.0,
};

/// 에너지 비율: 탄수화물 60%, 단백질 15%, 지방 25% (성인 적정비율 55~65 / 7~20 / 15~30의 가운데쯤)
/// 당류는 에너지의 10% 이하
NutrientAmounts dailyTargets(BodyProfile? profile) {
  final kcal = (profile == null ? defaultDailyEnergy : dailyEnergy(profile))
      .toDouble();
  // 내 정보가 없으면 남녀 중간값
  final rest = switch (profile?.sex) {
    Sex.male => _dailyMale,
    Sex.female => _dailyFemale,
    null => {
      for (final n in _dailyMale.keys)
        n: (_dailyMale[n]! + _dailyFemale[n]!) / 2,
    },
  };
  return {
    Nutrient.energy: kcal,
    Nutrient.carbohydrate: kcal * 0.60 / 4,
    Nutrient.protein: kcal * 0.15 / 4,
    Nutrient.fat: kcal * 0.25 / 9,
    Nutrient.sugars: kcal * 0.10 / 4,
    ...rest,
  };
}

/// 한 끼 목표 = 하루 기준 × 끼니 비율
NutrientAmounts mealTargets(BodyProfile? profile, MealSlot slot) => {
  for (final MapEntry(:key, :value) in dailyTargets(profile).entries)
    key: value * slot.share,
};
