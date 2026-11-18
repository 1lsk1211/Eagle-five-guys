import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/food_spot.dart';

/// 사용자가 저장한 제철 음식 목록. 폰에 저장돼서 앱을 다시 켜도 남음
///
/// 스팟 id는 데이터 출처(Supabase, 기본 데이터)마다 달라서
/// `음식 이름|지역`을 키로 씀
class SavedFoods extends ChangeNotifier {
  static const _prefsKey = 'saved_foods';

  /// 저장한 순서 (오래된 게 앞)
  final _keys = <String>{};

  static String keyOf(FoodSpot spot) => '${spot.name}|${spot.region}';

  int get count => _keys.length;

  bool isSaved(FoodSpot spot) => _keys.contains(keyOf(spot));

  /// 폰에 저장된 목록 불러오기. 실패하면 빈 목록
  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _keys
        ..clear()
        ..addAll(prefs.getStringList(_prefsKey) ?? const []);
      notifyListeners();
    } catch (error) {
      debugPrint('Failed to load saved foods: $error');
    }
  }

  Future<void> toggle(FoodSpot spot) async {
    final key = keyOf(spot);
    if (!_keys.remove(key)) _keys.add(key);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefsKey, _keys.toList());
    } catch (error) {
      debugPrint('Failed to save foods: $error');
    }
  }

  /// [spots] 중 저장한 음식을 최근 저장 순으로 돌려줌.
  /// 지금 데이터에 없는 음식은 빠짐
  List<FoodSpot> savedIn(List<FoodSpot> spots) {
    final byKey = {for (final spot in spots) keyOf(spot): spot};
    return [for (final key in _keys.toList().reversed) ?byKey[key]];
  }
}
