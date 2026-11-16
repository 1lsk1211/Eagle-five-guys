import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/food_spot.dart';
import '../utils/dates.dart';
import '../utils/season_alerts.dart';
import 'season_notifier.dart';

/// 관심 식재료 제철 알림의 설정(켜짐·종류)을 들고, 폰 알림을 예약함
class SeasonAlertCenter extends ChangeNotifier {
  SeasonAlertCenter({required this.notifier});

  static const _enabledKey = 'alert_enabled';
  static const _startingKey = 'alert_starting';
  static const _endingKey = 'alert_ending';

  final SeasonNotifier notifier;

  bool _enabled = false;
  bool _starting = true;
  bool _ending = true;

  /// 알림 전체 켜짐
  bool get enabled => _enabled;

  /// 제철 시작 알림
  bool get starting => _starting;

  /// 제철 끝나기 전 알림
  bool get ending => _ending;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _enabled = prefs.getBool(_enabledKey) ?? false;
      _starting = prefs.getBool(_startingKey) ?? true;
      _ending = prefs.getBool(_endingKey) ?? true;
      notifyListeners();
    } catch (error) {
      debugPrint('Failed to load alert settings: $error');
    }
  }

  /// 알림 켜기. 폰에서 권한을 거절하면 false (꺼진 채로 둠)
  Future<bool> turnOn() async {
    if (!await notifier.requestPermission()) return false;
    _enabled = true;
    notifyListeners();
    await _save();
    return true;
  }

  /// 알림 끄기. 예약해 둔 알림도 모두 지움
  Future<void> turnOff() async {
    _enabled = false;
    notifyListeners();
    await _save();
    await notifier.replaceAll(const []);
  }

  Future<void> setStarting(bool value) async {
    _starting = value;
    notifyListeners();
    await _save();
  }

  Future<void> setEnding(bool value) async {
    _ending = value;
    notifyListeners();
    await _save();
  }

  /// 지금 설정에서 [from]부터 [to] 전까지 뜨는 알림
  List<SeasonAlert> alertsFor(
    List<FoodSpot> saved,
    DateTime from,
    DateTime to,
  ) => seasonAlertsBetween(
    saved,
    from,
    to,
    starting: _starting,
    ending: _ending,
  );

  /// [saved](관심 식재료) 기준으로 앞으로 1년 치 알림을 다시 예약.
  /// 꺼져 있으면 아무것도 안 함
  Future<void> sync(List<FoodSpot> saved, DateTime now) async {
    if (!_enabled) return;
    await notifier.replaceAll(alertsFor(saved, now, addMonths(now, 12)));
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_enabledKey, _enabled);
      await prefs.setBool(_startingKey, _starting);
      await prefs.setBool(_endingKey, _ending);
    } catch (error) {
      debugPrint('Failed to save alert settings: $error');
    }
  }
}
