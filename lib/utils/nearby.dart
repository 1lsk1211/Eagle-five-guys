import 'dart:math' as math;

import '../data/region_coords.dart';
import '../models/food_spot.dart';

/// 두 좌표 사이 직선 거리(km). 하버사인 공식
double distanceKm(double lat1, double lng1, double lat2, double lng2) {
  const earthRadiusKm = 6371.0;
  double rad(double degree) => degree * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.pow(math.sin(dLng / 2), 2);
  return 2 * earthRadiusKm * math.asin(math.min(1.0, math.sqrt(a)));
}

/// 좌표가 한국 안(대략)인지. 에뮬레이터 기본 위치(미국) 거르는 용도
bool isInKorea(double latitude, double longitude) =>
    latitude >= 33.0 &&
    latitude <= 38.7 &&
    longitude >= 124.5 &&
    longitude <= 131.9;

/// 좌표에서 가장 가까운 시·도 짧은 이름 (`경북`, `부산`)
String nearestProvince(double latitude, double longitude) {
  var best = provinceCoords.keys.first;
  var bestKm = double.infinity;
  for (final MapEntry(:key, :value) in provinceCoords.entries) {
    final km = distanceKm(latitude, longitude, value.$1, value.$2);
    if (km < bestKm) {
      best = key;
      bestKm = km;
    }
  }
  return best;
}

/// [spots]를 가까운 산지 순으로 정렬해서 거리와 함께 돌려줌
List<({FoodSpot spot, double km})> nearestSpots(
  List<FoodSpot> spots,
  double latitude,
  double longitude,
) {
  final result = [
    for (final spot in spots)
      (
        spot: spot,
        km: distanceKm(latitude, longitude, spot.latitude, spot.longitude),
      ),
  ];
  result.sort((a, b) => a.km.compareTo(b.km));
  return result;
}

/// `약 12km`, 1km보다 가까우면 `1km 이내`
String distanceLabel(double km) => km < 1 ? '1km 이내' : '약 ${km.round()}km';
