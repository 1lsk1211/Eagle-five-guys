/// 성별. 에너지필요추정량 공식이 남녀 따로라서 씀
enum Sex {
  male('남자'),
  female('여자');

  const Sex(this.label);

  final String label;
}

/// 활동량 4단계 (2020 한국인 영양소 섭취기준 신체활동계수)
enum ActivityLevel {
  sedentary('거의 앉아 있어요', '비활동적', 1.00, 1.00),
  low('가볍게 움직여요', '저활동적', 1.11, 1.12),
  active('운동을 자주 해요', '활동적', 1.25, 1.27),
  veryActive('몸 쓰는 일이나 운동을 많이 해요', '매우 활동적', 1.48, 1.45);

  const ActivityLevel(this.label, this.term, this.malePa, this.femalePa);

  /// 화면에 보여줄 쉬운 말
  final String label;

  /// 섭취기준 문서의 단계 이름
  final String term;
  final double malePa;
  final double femalePa;

  double paFor(Sex sex) => sex == Sex.male ? malePa : femalePa;
}

/// 내 정보 (성별·태어난 해·키·몸무게·활동량)
///
/// 로그인하면 활동량을 뺀 값은 Supabase `user_body`(본인만 읽기·쓰기)에도 저장,
/// 로그인 안 하면 폰에만 저장 ([BodyProfileStore])
class BodyProfile {
  const BodyProfile({
    required this.sex,
    required this.birthYear,
    required this.heightCm,
    required this.weightKg,
    this.activity = ActivityLevel.low,
  });

  final Sex sex;
  final int birthYear;
  final double heightCm;
  final double weightKg;
  final ActivityLevel activity;

  // 입력 허용 범위 (서버 user_body 테이블 검사와 같음)
  static const minBirthYear = 1900;
  static const minHeight = 100.0;
  static const maxHeight = 250.0;
  static const minWeight = 20.0;
  static const maxWeight = 300.0;

  /// 섭취기준이 성인(19세 이상)만 있어서, 그보다 어리면 19세로 계산
  static const adultAge = 19;

  /// 만 나이가 아니라 "올해 − 태어난 해" (섭취기준 나이 구간 찾는 용도로 충분)
  int get age => DateTime.now().year - birthYear;

  /// 영양 목표 계산에 쓰는 나이
  int get ageForTargets => age < adultAge ? adultAge : age;

  /// 19세 미만이라 성인 기준으로 계산하는지 ("성인 기준으로 계산했어요" 안내용)
  bool get usesAdultFallback => age < adultAge;

  BodyProfile copyWith({ActivityLevel? activity}) => BodyProfile(
    sex: sex,
    birthYear: birthYear,
    heightCm: heightCm,
    weightKg: weightKg,
    activity: activity ?? this.activity,
  );

  /// 문제 없으면 null, 아니면 화면에 보여줄 안내 문구
  static String? validate({
    int? birthYear,
    double? heightCm,
    double? weightKg,
  }) {
    final thisYear = DateTime.now().year;
    if (birthYear == null) return '태어난 해를 숫자로 입력해 주세요.';
    if (birthYear < minBirthYear || birthYear > thisYear) {
      return '태어난 해를 확인해 주세요.';
    }
    if (heightCm == null) return '키를 숫자로 입력해 주세요.';
    if (heightCm < minHeight || heightCm > maxHeight) {
      return '키는 ${minHeight.toInt()}~${maxHeight.toInt()}cm 사이로 입력해 주세요.';
    }
    if (weightKg == null) return '몸무게를 숫자로 입력해 주세요.';
    if (weightKg < minWeight || weightKg > maxWeight) {
      return '몸무게는 ${minWeight.toInt()}~${maxWeight.toInt()}kg 사이로 입력해 주세요.';
    }
    return null;
  }

  Map<String, Object> toJson() => {
    'sex': sex.name,
    'birthYear': birthYear,
    'heightCm': heightCm,
    'weightKg': weightKg,
    'activity': activity.name,
  };

  /// 저장된 값이 깨졌으면 null. 예전 버전(나이로 저장)도 태어난 해로 바꿔서 읽음
  static BodyProfile? fromJson(Map<String, dynamic> json) {
    final sex = Sex.values.asNameMap()[json['sex']];
    final activity =
        ActivityLevel.values.asNameMap()[json['activity']] ?? ActivityLevel.low;
    final oldAge = (json['age'] as num?)?.toInt();
    final birthYear =
        (json['birthYear'] as num?)?.toInt() ??
        (oldAge == null ? null : DateTime.now().year - oldAge);
    final height = (json['heightCm'] as num?)?.toDouble();
    final weight = (json['weightKg'] as num?)?.toDouble();
    if (sex == null ||
        validate(birthYear: birthYear, heightCm: height, weightKg: weight) !=
            null) {
      return null;
    }
    return BodyProfile(
      sex: sex,
      birthYear: birthYear!,
      heightCm: height!,
      weightKg: weight!,
      activity: activity,
    );
  }
}
