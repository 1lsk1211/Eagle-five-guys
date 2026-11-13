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

/// 내 정보 (성별·나이·키·몸무게·활동량). 폰에만 저장하고 서버로 안 보냄
class BodyProfile {
  const BodyProfile({
    required this.sex,
    required this.age,
    required this.heightCm,
    required this.weightKg,
    this.activity = ActivityLevel.low,
  });

  final Sex sex;
  final int age;
  final double heightCm;
  final double weightKg;
  final ActivityLevel activity;

  // 입력 허용 범위 (공식이 성인용이라 19세부터)
  static const minAge = 19;
  static const maxAge = 100;
  static const minHeight = 120.0;
  static const maxHeight = 220.0;
  static const minWeight = 30.0;
  static const maxWeight = 200.0;

  /// 문제 없으면 null, 아니면 화면에 보여줄 안내 문구
  static String? validate({int? age, double? heightCm, double? weightKg}) {
    if (age == null) return '나이를 숫자로 입력해 주세요.';
    if (age < minAge) return '지금은 19세 이상 성인 기준만 계산할 수 있어요.';
    if (age > maxAge) return '나이는 $maxAge세 이하로 입력해 주세요.';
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
    'age': age,
    'heightCm': heightCm,
    'weightKg': weightKg,
    'activity': activity.name,
  };

  /// 저장된 값이 깨졌으면 null
  static BodyProfile? fromJson(Map<String, dynamic> json) {
    final sex = Sex.values.asNameMap()[json['sex']];
    final activity =
        ActivityLevel.values.asNameMap()[json['activity']] ??
        ActivityLevel.low;
    final age = (json['age'] as num?)?.toInt();
    final height = (json['heightCm'] as num?)?.toDouble();
    final weight = (json['weightKg'] as num?)?.toDouble();
    if (sex == null ||
        validate(age: age, heightCm: height, weightKg: weight) != null) {
      return null;
    }
    return BodyProfile(
      sex: sex,
      age: age!,
      heightCm: height!,
      weightKg: weight!,
      activity: activity,
    );
  }
}
