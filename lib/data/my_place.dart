import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// "근처 제철"의 기준 위치
class Place {
  const Place({
    required this.label,
    required this.latitude,
    required this.longitude,
    this.fromGps = false,
  });

  /// 화면에 보여줄 이름 (`내 위치 (경북 근처)`, `전남`)
  final String label;
  final double latitude;
  final double longitude;

  /// 현재 위치로 잡은 곳인지 (아니면 시·도를 직접 고른 것)
  final bool fromGps;

  Map<String, dynamic> toJson() => {
    'label': label,
    'lat': latitude,
    'lng': longitude,
    'gps': fromGps,
  };

  static Place? fromJson(Object? json) {
    if (json is! Map) return null;
    if (json case {
      'label': final String label,
      'lat': final num lat,
      'lng': final num lng,
    }) {
      return Place(
        label: label,
        latitude: lat.toDouble(),
        longitude: lng.toDouble(),
        fromGps: json['gps'] == true,
      );
    }
    return null;
  }
}

/// 마지막으로 고른 기준 위치. 폰에만 저장하고 서버로는 안 보냄
class MyPlace extends ChangeNotifier {
  static const _prefsKey = 'my_place_v1';

  Place? _place;

  Place? get place => _place;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null) return;
      _place = Place.fromJson(jsonDecode(raw));
      notifyListeners();
    } catch (error) {
      debugPrint('Failed to load my place: $error');
    }
  }

  Future<void> set(Place place) async {
    _place = place;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(place.toJson()));
    } catch (error) {
      debugPrint('Failed to save my place: $error');
    }
  }
}
