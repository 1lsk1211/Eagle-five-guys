import 'package:supabase_flutter/supabase_flutter.dart';

import '../supabase_service.dart';

/// 화면에 그대로 보여 줄 문구를 담은 오류
class UserBodyException implements Exception {
  const UserBodyException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 사용자 신체 정보 (Supabase `user_body` 테이블, 본인만 읽기/쓰기 가능)
class UserBody {
  const UserBody({
    required this.sex,
    required this.birthYear,
    required this.heightCm,
    required this.weightKg,
    this.activityLevel,
  });

  /// 'M' 또는 'F'
  final String sex;
  final int birthYear;
  final double heightCm;
  final double weightKg;

  /// sedentary · low · active · very_active. 아직 안 정했으면 null
  final String? activityLevel;

  /// 서버 표의 검사 조건과 같은 값 (`user_body` check constraint)
  static const minHeight = 60.0, maxHeight = 250.0;
  static const minWeight = 8.0, maxWeight = 300.0;
  static const activityLevels = ['sedentary', 'low', 'active', 'very_active'];

  factory UserBody.fromJson(Map<String, dynamic> json) => UserBody(
    sex: json['sex'] as String,
    birthYear: json['birth_year'] as int,
    heightCm: (json['height_cm'] as num).toDouble(),
    weightKg: (json['weight_kg'] as num).toDouble(),
    activityLevel: json['activity_level'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'sex': sex,
    'birth_year': birthYear,
    'height_cm': heightCm,
    'weight_kg': weightKg,
    'activity_level': ?activityLevel,
  };

  /// 저장 전에 화면에서 먼저 검사할 때 사용. 문제가 없으면 null
  String? validate() {
    if (sex != 'M' && sex != 'F') return '성별을 선택해 주세요.';
    final thisYear = DateTime.now().year;
    if (birthYear < 1900 || birthYear > thisYear) return '태어난 해를 확인해 주세요.';
    if (heightCm < minHeight || heightCm > maxHeight) {
      return '키는 ${minHeight.toInt()}~${maxHeight.toInt()}cm 사이로 입력해 주세요.';
    }
    if (weightKg < minWeight || weightKg > maxWeight) {
      return '몸무게는 ${minWeight.toInt()}~${maxWeight.toInt()}kg 사이로 입력해 주세요.';
    }
    if (activityLevel case final level? when !activityLevels.contains(level)) {
      return '활동량을 다시 골라 주세요.';
    }
    return null;
  }
}

/// 신체 정보 저장/불러오기
///
/// 사용 예)
///   final repo = UserBodyRepository();
///   final body = await repo.fetchMine();      // 없으면 null → 입력 화면 보여 주기
///   await repo.save(UserBody(sex: 'F', birthYear: 2004, heightCm: 162, weightKg: 52));
class UserBodyRepository {
  UserBodyRepository({SupabaseClient? client}) : _clientOverride = client;

  static const table = 'user_body';

  final SupabaseClient? _clientOverride;

  SupabaseClient get _client {
    final client =
        _clientOverride ??
        (SupabaseService.isInitialized ? SupabaseService.client : null);
    if (client == null) {
      throw const UserBodyException('env.json에 Supabase 설정이 필요해요.');
    }
    return client;
  }

  String get _userId {
    final user = _client.auth.currentUser;
    if (user == null) throw const UserBodyException('로그인이 필요해요.');
    return user.id;
  }

  /// 내 신체 정보. 아직 입력하지 않았으면 null
  Future<UserBody?> fetchMine() async {
    try {
      final row = await _client
          .from(table)
          .select('sex, birth_year, height_cm, weight_kg, activity_level')
          .eq('user_id', _userId)
          .maybeSingle();
      return row == null ? null : UserBody.fromJson(row);
    } on UserBodyException {
      rethrow;
    } on PostgrestException {
      throw const UserBodyException('신체 정보를 불러오지 못했어요. 잠시 후 다시 시도해 주세요.');
    } catch (_) {
      throw const UserBodyException('인터넷 연결을 확인해 주세요.');
    }
  }

  /// 처음 저장이든 수정이든 이 함수 하나로 (있으면 덮어씀)
  Future<void> save(UserBody body) async {
    final problem = body.validate();
    if (problem != null) throw UserBodyException(problem);
    try {
      await _client.from(table).upsert({'user_id': _userId, ...body.toJson()});
    } on UserBodyException {
      rethrow;
    } on PostgrestException {
      throw const UserBodyException('저장하지 못했어요. 입력값을 확인하고 다시 시도해 주세요.');
    } catch (_) {
      throw const UserBodyException('인터넷 연결을 확인해 주세요.');
    }
  }

  /// 신체 정보 삭제 (설정 화면 등에서 필요하면 사용)
  Future<void> deleteMine() async {
    try {
      await _client.from(table).delete().eq('user_id', _userId);
    } on UserBodyException {
      rethrow;
    } catch (_) {
      throw const UserBodyException('삭제하지 못했어요. 잠시 후 다시 시도해 주세요.');
    }
  }
}
