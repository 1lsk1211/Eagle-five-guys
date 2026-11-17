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

/// 하루 에너지필요추정량(kcal). 2020 한국인 영양소 섭취기준
///
/// 19세 이상
///   남자 = 662 − 9.53 × 나이 + PA × (15.91 × 몸무게 + 539.6 × 키(m))
///   여자 = 354 − 6.91 × 나이 + PA × (9.36 × 몸무게 + 726 × 키(m))
/// 3~18세 (+ 성장에 드는 열량: 3~8세 20kcal, 9~18세 25kcal)
///   남자 = 88.5 − 61.9 × 나이 + PA × (26.7 × 몸무게 + 903 × 키(m))
///   여자 = 135.3 − 30.8 × 나이 + PA × (10.0 × 몸무게 + 934 × 키(m))
///   3~5세는 남녀 구분 없이 두 식의 평균
/// 결과는 100kcal 단위로 내림
///
/// 출처: 2020 한국인 에너지필요추정량 설정 및 앞으로의 과제 (Journal of Nutrition
/// and Health, 2021) 표 1·2·5
int dailyEnergy(BodyProfile profile) {
  final age = profile.age;
  final heightM = profile.heightCm / 100;
  final weight = profile.weightKg;

  double adult(Sex sex) {
    final pa = profile.activity.paFor(sex);
    return switch (sex) {
      Sex.male => 662 - 9.53 * age + pa * (15.91 * weight + 539.6 * heightM),
      Sex.female => 354 - 6.91 * age + pa * (9.36 * weight + 726 * heightM),
    };
  }

  double child(Sex sex) {
    final pa = profile.activity.paFor(sex, child: true);
    final growth = age <= 8 ? 20.0 : 25.0;
    return growth +
        switch (sex) {
          Sex.male => 88.5 - 61.9 * age + pa * (26.7 * weight + 903 * heightM),
          Sex.female =>
            135.3 - 30.8 * age + pa * (10.0 * weight + 934 * heightM),
        };
  }

  final kcal = !profile.isChild
      ? adult(profile.sex)
      : age <= 5
      ? (child(Sex.male) + child(Sex.female)) / 2
      : child(profile.sex);
  return (kcal / 100).floor() * 100;
}

/// 나이 구간 하나의 하루 기준 (에너지 제외)
class _Band {
  const _Band(this.fromAge, this.male, this.female);

  /// 이 나이부터 다음 구간 전까지
  final int fromAge;
  final Map<Nutrient, double> male;
  final Map<Nutrient, double> female;
}

/// 나이 구간별 표 값을 영양소 이름과 짝지음
/// (식이섬유, 칼슘, 철, 칼륨, 나트륨, 비타민A, 비타민C, 엽산, 비타민D 순)
Map<Nutrient, double> _row(List<double> values) => {
  for (final (i, n) in const [
    Nutrient.fiber,
    Nutrient.calcium,
    Nutrient.iron,
    Nutrient.potassium,
    Nutrient.sodium,
    Nutrient.vitaminA,
    Nutrient.vitaminC,
    Nutrient.folate,
    Nutrient.vitaminD,
  ].indexed)
    n: values[i],
};

/// 2020 한국인 영양소 섭취기준 (한국영양학회) 나이·성별 하루 기준
///
/// - 권장섭취량: 칼슘·철·비타민A·비타민C·엽산
/// - 충분섭취량: 식이섬유·칼륨·비타민D
/// - 나트륨: 만성질환위험감소섭취량 (이보다 적게 먹는 게 좋음)
/// - 3~5세는 남녀 같은 값
final _bands = [
  _Band(
    3,
    _row([20, 600, 7, 2400, 1600, 300, 45, 180, 5]),
    _row([20, 600, 7, 2400, 1600, 300, 45, 180, 5]),
  ),
  _Band(
    6,
    _row([25, 700, 9, 2900, 1900, 450, 50, 220, 5]),
    _row([20, 700, 9, 2900, 1900, 400, 50, 220, 5]),
  ),
  _Band(
    9,
    _row([25, 800, 11, 3400, 2300, 600, 70, 300, 5]),
    _row([25, 800, 10, 3400, 2300, 550, 70, 300, 5]),
  ),
  _Band(
    12,
    _row([30, 1000, 14, 3500, 2300, 750, 90, 360, 10]),
    _row([25, 900, 16, 3500, 2300, 650, 90, 360, 10]),
  ),
  _Band(
    15,
    _row([30, 900, 14, 3500, 2300, 850, 100, 400, 10]),
    _row([25, 800, 14, 3500, 2300, 650, 100, 400, 10]),
  ),
  _Band(
    19,
    _row([30, 800, 10, 3500, 2300, 800, 100, 400, 10]),
    _row([20, 700, 14, 3500, 2300, 650, 100, 400, 10]),
  ),
  _Band(
    50,
    _row([30, 750, 10, 3500, 2300, 750, 100, 400, 10]),
    _row([20, 800, 8, 3500, 2300, 600, 100, 400, 10]),
  ),
  _Band(
    65,
    _row([25, 700, 9, 3500, 2100, 700, 100, 400, 15]),
    _row([20, 800, 8, 3500, 2100, 600, 100, 400, 15]),
  ),
  _Band(
    75,
    _row([25, 700, 9, 3500, 1700, 700, 100, 400, 15]),
    _row([20, 800, 7, 3500, 1700, 600, 100, 400, 15]),
  ),
];

/// [age]가 들어가는 구간 (3세 미만은 첫 구간)
_Band _bandFor(int age) => _bands.lastWhere(
  (band) => band.fromAge <= age,
  orElse: () => _bands.first,
);

/// 에너지 비율: 탄수화물 60%, 단백질 15%, 지방 25%
/// (3세 이상 적정비율 55~65 / 7~20 / 15~30의 가운데쯤). 당류는 에너지의 10% 이하
NutrientAmounts dailyTargets(BodyProfile? profile) {
  final kcal = (profile == null ? defaultDailyEnergy : dailyEnergy(profile))
      .toDouble();
  // 내 정보가 없으면 19~29세 남녀 중간값
  final adult = _bandFor(19);
  final rest = switch (profile) {
    null => {
      for (final n in adult.male.keys)
        n: (adult.male[n]! + adult.female[n]!) / 2,
    },
    BodyProfile p => p.sex == Sex.male
        ? _bandFor(p.age).male
        : _bandFor(p.age).female,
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
