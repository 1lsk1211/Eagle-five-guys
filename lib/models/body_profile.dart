/// 성별. 에너지필요추정량 공식이 남녀 따로라서 씀
enum Sex {
  male('남자'),
  female('여자');

  const Sex(this.label);

  final String label;
}

/// 활동량 4단계 (2020 한국인 영양소 섭취기준 신체활동계수)
///
/// 계수는 성인(19세 이상)과 3~18세가 다름
enum ActivityLevel {
  sedentary('거의 앉아 있어요', '비활동적', 1.00, 1.00, 1.00, 1.00),
  low('가볍게 움직여요', '저활동적', 1.11, 1.12, 1.13, 1.16),
  active('운동을 자주 해요', '활동적', 1.25, 1.27, 1.26, 1.31),
  veryActive('몸 쓰는 일이나 운동을 많이 해요', '매우 활동적', 1.48, 1.45, 1.42, 1.56);

  const ActivityLevel(
    this.label,
    this.term,
    this.malePa,
    this.femalePa,
    this.boyPa,
    this.girlPa,
  );

  /// 화면에 보여줄 쉬운 말
  final String label;

  /// 섭취기준 문서의 단계 이름
  final String term;
  // 성인 남·여
  final double malePa;
  final double femalePa;

  // 3~18세 남·여
  final double boyPa;
  final double girlPa;

  /// 서버(meal-recommend, user_body)에서 쓰는 이름
  String get serverName => this == veryActive ? 'very_active' : name;

  /// 서버 이름 → 활동량. 모르는 값이면 null
  static ActivityLevel? fromServerName(String? name) {
    for (final level in values) {
      if (level.serverName == name) return level;
    }
    return null;
  }

  /// [child]면 3~18세 계수
  double paFor(Sex sex, {bool child = false}) => switch ((sex, child)) {
    (Sex.male, false) => malePa,
    (Sex.female, false) => femalePa,
    (Sex.male, true) => boyPa,
    (Sex.female, true) => girlPa,
  };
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

  // 입력 허용 범위. 섭취기준이 3세부터 있어서 3세 이상만 받음.
  // 키·몸무게 아래쪽은 3~5세도 넣을 수 있게 서버(user_body)보다 넓게 잡음
  static const minAge = 3;
  static const minBirthYear = 1900;
  static const minHeight = 80.0;
  static const maxHeight = 250.0;
  static const minWeight = 10.0;
  static const maxWeight = 300.0;

  /// 성인 공식을 쓰는 나이 (그 아래는 3~18세 공식)
  static const adultAge = 19;

  /// 만 나이가 아니라 "올해 − 태어난 해" (섭취기준 나이 구간 찾는 용도로 충분)
  int get age => DateTime.now().year - birthYear;

  /// 3~18세라 어린이·청소년 기준으로 계산하는지
  bool get isChild => age < adultAge;

  /// 이 나이 미만은 보호자 동의 필요 (개인정보 보호법 제22조의2, 만 14세 미만)
  static const guardianAge = 14;

  /// [birthYear]에 태어난 사람이 만 14세 미만일 수 있는지.
  /// 태어난 해만 알아서 생일이 안 지났을 수도 있는 "올해 14세"까지 포함
  static bool mayNeedGuardian(int birthYear) =>
      DateTime.now().year - birthYear <= guardianAge;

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
    if (thisYear - birthYear < minAge) return '$minAge세 이상부터 계산할 수 있어요.';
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

  /// 서버 함수 `meal-recommend`에 보내는 모양
  ///
  /// 서버가 키·몸무게·활동량으로 한 끼 칼로리 목표를 계산함 (서버엔 저장 안 됨)
  Map<String, Object> toServerJson() => {
    'sex': sex == Sex.male ? 'M' : 'F',
    'birth_year': birthYear,
    'height_cm': heightCm,
    'weight_kg': weightKg,
    'activity_level': activity.serverName,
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
