import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// 위치를 못 가져왔을 때. [message]를 화면에 그대로 보여줌
class LocationException implements Exception {
  const LocationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 현재 위치 가져오는 곳 (테스트에서 가짜로 바꿔 끼움)
abstract interface class LocationProvider {
  Future<({double latitude, double longitude})> current();
}

/// 폰의 위치 기능 사용. 시·군 단위면 충분해서 대략적인 위치만 받음
class DeviceLocationProvider implements LocationProvider {
  const DeviceLocationProvider();

  @override
  Future<({double latitude, double longitude})> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const LocationException('휴대폰의 위치 기능이 꺼져 있어요. 시·도를 직접 골라 주세요.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw const LocationException('위치 권한이 없어요. 시·도를 직접 골라 주세요.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: const Duration(seconds: 12),
        ),
      );
      return (latitude: position.latitude, longitude: position.longitude);
    } on LocationException {
      rethrow;
    } on TimeoutException {
      throw const LocationException('위치를 찾는 데 너무 오래 걸려요. 시·도를 직접 골라 주세요.');
    } catch (error) {
      debugPrint('Failed to get location: $error');
      throw const LocationException('위치를 가져오지 못했어요. 시·도를 직접 골라 주세요.');
    }
  }
}
