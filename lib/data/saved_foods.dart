import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/food_spot.dart';

/// 사용자가 저장한 제철 음식 목록. 기기에 저장되어 앱을 다시 켜도 남습니다.
///
/// 스팟 id는 데이터 출처(Supabase, 앱 기본 데이터)마다 달라서
/// `음식 이름|지역`을 키로 씁니다.
class SavedFoods extends ChangeNotifier {
  static const _prefsKey = 'saved_foods';

  /// 저장한 순서대로 들어 있습니다(오래된 것이 앞).
  final _keys = <String>{};

  static String keyOf(FoodSpot spot) => '${spot.name}|${spot.region}';

  int get count => _keys.length;

  bool isSaved(FoodSpot spot) => _keys.contains(keyOf(spot));

  /// 기기에 저장된 목록을 불러옵니다. 실패하면 빈 목록으로 둡니다.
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

  /// [spots] 중 저장한 음식을 최근에 저장한 순서로 돌려줍니다.
  /// 지금 데이터에 없는 음식은 빠집니다.
  List<FoodSpot> savedIn(List<FoodSpot> spots) {
    final byKey = {for (final spot in spots) keyOf(spot): spot};
    return [for (final key in _keys.toList().reversed) ?byKey[key]];
  }
}
