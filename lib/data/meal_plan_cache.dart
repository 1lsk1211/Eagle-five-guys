import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/meal_plan.dart';

/// 마지막으로 받은 식단 저장. 같은 요청이면 다시 안 부르고 바로 보여줌
class MealPlanCache extends ChangeNotifier {
  static const _key = 'meal_plan_last_v1';

  String? _requestKey;
  MealPlanResult? _result;

  /// 홈 카드에 보여줄 마지막 추천 메뉴 이름
  String? get lastMenuName => _result?.candidates.firstOrNull?.name;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      _requestKey = json['key'] as String?;
      _result = MealPlanResult.fromJson(
        json['result'] as Map<String, dynamic>,
      );
      notifyListeners();
    } catch (error) {
      debugPrint('Failed to load meal plan cache: $error');
    }
  }

  MealPlanResult? lookup(MealPlanRequest request) =>
      request.cacheKey == _requestKey ? _result : null;

  Future<void> save(MealPlanRequest request, MealPlanResult result) async {
    _requestKey = request.cacheKey;
    _result = result;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode({'key': _requestKey, 'result': result.toJson()}),
      );
    } catch (error) {
      debugPrint('Failed to save meal plan cache: $error');
    }
  }
}
