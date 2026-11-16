import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/body_profile.dart';

/// 내 정보 저장소. 폰(shared_preferences)에만 저장
class BodyProfileStore extends ChangeNotifier {
  static const _key = 'body_profile_v1';
  static const _skippedKey = 'body_profile_skipped';

  BodyProfile? _profile;
  bool _skipped = false;

  BodyProfile? get profile => _profile;

  /// 처음 식단 짤 때 "건너뛰기"를 눌렀는지. 눌렀으면 다시 묻지 않음
  bool get skipped => _skipped;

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
  }

  Future<void> save(BodyProfile profile) async {
    _profile = profile;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(profile.toJson()));
    } catch (error) {
      debugPrint('Failed to save body profile: $error');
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

  /// 내 정보 지우기 (성인 평균 기준으로 돌아감)
  Future<void> clear() async {
    _profile = null;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (error) {
      debugPrint('Failed to clear body profile: $error');
    }
  }
}
