import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/body_profile.dart';
import 'account.dart';
import 'user_body_repository.dart';

/// 로그인한 계정의 신체 정보 저장소 (테스트에서 가짜로 바꿔 끼움)
abstract interface class BodyRemote {
  /// 지금 로그인했는지. 안 했으면 서버를 안 씀
  bool get signedIn;

  /// 내 정보. 아직 입력 안 했으면 null
  Future<UserBody?> fetchMine();
  Future<void> save(UserBody body);
  Future<void> deleteMine();
}

/// Supabase `user_body` 테이블 (팀원 [UserBodyRepository]를 그대로 씀)
class SupabaseBodyRemote implements BodyRemote {
  SupabaseBodyRemote(this._account, [UserBodyRepository? repository])
    : _repository = repository ?? UserBodyRepository();

  final Account _account;
  final UserBodyRepository _repository;

  @override
  bool get signedIn => _account.isSignedIn;

  @override
  Future<UserBody?> fetchMine() => _repository.fetchMine();

  @override
  Future<void> save(UserBody body) => _repository.save(body);

  @override
  Future<void> deleteMine() => _repository.deleteMine();
}

/// 내 정보 저장소
///
/// - 폰(shared_preferences)에는 항상 저장 (로그인 안 해도, 인터넷이 끊겨도 씀)
/// - 로그인했으면 성별·태어난 해·키·몸무게·활동량을 서버에도 저장 (다른 폰에서도 불러옴)
class BodyProfileStore extends ChangeNotifier {
  BodyProfileStore({this.remote});

  static const _key = 'body_profile_v1';
  static const _skippedKey = 'body_profile_skipped';

  final BodyRemote? remote;

  BodyProfile? _profile;
  bool _skipped = false;

  BodyProfile? get profile => _profile;

  /// 처음 식단 짤 때 "건너뛰기"를 눌렀는지. 눌렀으면 다시 묻지 않음
  bool get skipped => _skipped;

  /// 로그인해서 계정에도 저장되는지 (안내 문구용)
  bool get syncsToAccount => remote?.signedIn ?? false;

  /// 서버 표가 받는 값인지 (키 60cm·몸무게 8kg부터). 앱 입력 범위가 더 좁아서
  /// 보통은 항상 true, 혹시 기준이 달라지면 서버엔 안 올리고 폰에만 저장
  static bool fitsAccount(BodyProfile profile) =>
      toUserBody(profile).validate() == null;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      _profile = raw == null
          ? null
          : BodyProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      _skipped = prefs.getBool(_skippedKey) ?? false;
      notifyListeners();
    } catch (error) {
      debugPrint('Failed to load body profile: $error');
    }
    await refresh();
  }

  /// 로그인했으면 서버 값으로 맞춤. 서버가 비어 있고 폰에 있으면 폰 값을 올림.
  /// 실패해도(인터넷 끊김 등) 폰 값으로 계속 씀
  Future<void> refresh() async {
    final remote = this.remote;
    if (remote == null || !remote.signedIn) return;
    try {
      final body = await remote.fetchMine();
      if (body == null) {
        if (_profile case final local? when fitsAccount(local)) {
          await remote.save(toUserBody(local));
        }
        return;
      }
      final merged = fromUserBody(
        body,
        activity: _profile?.activity ?? ActivityLevel.low,
      );
      if (merged == null) return;
      _profile = merged;
      notifyListeners();
      await _saveLocal(merged);
      // 활동량 칸이 생기기 전에 저장한 계정이면 폰 값을 채워 올림
      if (body.activityLevel == null && fitsAccount(merged)) {
        await remote.save(toUserBody(merged));
      }
    } catch (error) {
      debugPrint('Failed to sync body profile: $error');
    }
  }

  /// 저장. 폰에는 항상 저장하고, 로그인했으면 서버에도 저장.
  /// 서버 저장이 실패하면 [UserBodyException] (폰에는 이미 저장된 상태)
  Future<void> save(BodyProfile profile) async {
    _profile = profile;
    notifyListeners();
    await _saveLocal(profile);
    final remote = this.remote;
    if (remote != null && remote.signedIn && fitsAccount(profile)) {
      await remote.save(toUserBody(profile));
    }
  }

  Future<void> skip() async {
    _skipped = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_skippedKey, true);
    } catch (error) {
      debugPrint('Failed to save body profile skip: $error');
    }
  }

  /// 내 정보 지우기 (성인 평균 기준으로 돌아감). 로그인했으면 서버 값도 지움.
  /// 서버 삭제가 실패하면 [UserBodyException] (폰에서는 이미 지운 상태)
  Future<void> clear() async {
    _profile = null;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (error) {
      debugPrint('Failed to clear body profile: $error');
    }
    final remote = this.remote;
    if (remote != null && remote.signedIn) await remote.deleteMine();
  }

  Future<void> _saveLocal(BodyProfile profile) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(profile.toJson()));
    } catch (error) {
      debugPrint('Failed to save body profile: $error');
    }
  }
}

/// 앱 값 → 서버 값 (성별 'M'/'F', 활동량은 서버 이름으로)
UserBody toUserBody(BodyProfile profile) => UserBody(
  sex: profile.sex == Sex.male ? 'M' : 'F',
  birthYear: profile.birthYear,
  heightCm: profile.heightCm,
  weightKg: profile.weightKg,
  activityLevel: profile.activity.serverName,
);

/// 서버 값 → 앱 값. 서버에 활동량이 없으면 [activity](폰에 있던 값)를 씀.
/// 값이 이상하면 null
BodyProfile? fromUserBody(UserBody body, {required ActivityLevel activity}) {
  final sex = switch (body.sex) {
    'M' => Sex.male,
    'F' => Sex.female,
    _ => null,
  };
  if (sex == null ||
      BodyProfile.validate(
            birthYear: body.birthYear,
            heightCm: body.heightCm,
            weightKg: body.weightKg,
          ) !=
          null) {
    return null;
  }
  return BodyProfile(
    sex: sex,
    birthYear: body.birthYear,
    heightCm: body.heightCm,
    weightKg: body.weightKg,
    activity: ActivityLevel.fromServerName(body.activityLevel) ?? activity,
  );
}
