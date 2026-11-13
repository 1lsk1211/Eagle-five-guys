/// 식단 계산에 쓰는 영양소 14개 (국가표준식품성분표 기준 이름·단위)
///
/// [upperLimit]가 true면 목표가 "이만큼은 먹기"가 아니라 "이 이하로" (나트륨·당류)
enum Nutrient {
  energy('에너지', 'kcal', 'kcal'),
  carbohydrate('탄수화물', 'g', 'carb_g'),
  protein('단백질', 'g', 'protein_g'),
  fat('지방', 'g', 'fat_g'),
  sugars('당류', 'g', 'sugar_g', upperLimit: true),
  fiber('식이섬유', 'g', 'fiber_g'),
  calcium('칼슘', 'mg', 'calcium_mg'),
  iron('철', 'mg', 'iron_mg'),
  potassium('칼륨', 'mg', 'potassium_mg'),
  sodium('나트륨', 'mg', 'sodium_mg', upperLimit: true),
  vitaminA('비타민 A', 'μg', 'vita_ug'),
  vitaminC('비타민 C', 'mg', 'vitc_mg'),
  folate('엽산', 'μg', 'folate_ug'),
  vitaminD('비타민 D', 'μg', 'vitd_ug');

  const Nutrient(this.label, this.unit, this.key, {this.upperLimit = false});

  final String label;
  final String unit;

  /// 서버와 주고받는 JSON 키
  final String key;
  final bool upperLimit;

  static final byKey = {for (final n in values) n.key: n};
}

/// 영양소별 양 (예: 에너지 700, 단백질 30 …)
typedef NutrientAmounts = Map<Nutrient, double>;

NutrientAmounts nutrientsFromJson(Object? json) {
  if (json is! Map) return {};
  return {
    for (final MapEntry(:key, :value) in json.entries)
      if (Nutrient.byKey[key] case final nutrient? when value is num)
        nutrient: value.toDouble(),
  };
}

Map<String, double> nutrientsToJson(NutrientAmounts amounts) => {
  for (final MapEntry(:key, :value) in amounts.entries) key.key: value,
};

/// 충족 상태. 색만으로 구분하지 않게 글자도 같이 보여줌
enum IntakeStatus {
  low('부족'),
  ok('적당'),
  high('많아요');

  const IntakeStatus(this.label);

  final String label;
}

/// 한 영양소의 섭취량과 목표
class NutrientResult {
  const NutrientResult({required this.value, required this.target});

  final double value;
  final double target;

  /// 목표 대비 비율 (목표가 0이면 1)
  double get rate => target <= 0 ? 1 : value / target;

  IntakeStatus statusFor(Nutrient nutrient) {
    if (nutrient.upperLimit) {
      return rate > 1 ? IntakeStatus.high : IntakeStatus.ok;
    }
    if (rate < 0.7) return IntakeStatus.low;
    // 에너지는 많이 넘쳐도 표시 (나머지는 넘쳐도 괜찮음)
    if (nutrient == Nutrient.energy && rate > 1.15) return IntakeStatus.high;
    return IntakeStatus.ok;
  }
}
