import 'package:flutter/painting.dart';

import '../theme.dart';
import '../utils/hangul.dart';

const allCategory = '전체';
const foodCategories = ['과일', '채소', '수산물', '축산물', '곡물', '버섯', '기타'];

/// 특정 지역에서 나는 제철 음식 하나. 지도에서는 같은 지역끼리 핀 하나로 묶입니다.
///
/// Supabase `foods` 행과 그 음식이 나는 지역(`regions`) 하나를 합친 형태입니다.
class FoodSpot {
  const FoodSpot({
    required this.id,
    required this.name,
    required this.category,
    required this.emoji,
    required this.description,
    required this.region,
    required this.province,
    required this.latitude,
    required this.longitude,
    required this.months,
  });

  final int id;
  final String name;
  final String category;
  final String emoji;
  final String description;
  final String region;

  /// 시·도 짧은 이름(`경북`, `부산`). 전국 지도에서는 이 단위로 핀을 묶습니다.
  final String province;
  final double latitude;
  final double longitude;
  final List<int> months;

  Color get color => AppColors.category(category);

  bool isInSeason(int month) => months.contains(month);

  String get monthsLabel =>
      months.length == 12 ? '연중' : months.map((m) => '$m월').join(' · ');

  /// [month]부터 세어 처음 맞는 제철 달. 이미 제철이면 [month] 그대로입니다.
  int nextSeasonMonth(int month) {
    for (var offset = 0; offset < 12; offset++) {
      final candidate = (month - 1 + offset) % 12 + 1;
      if (months.contains(candidate)) return candidate;
    }
    return month;
  }
}

List<FoodSpot> filterSpots(
  List<FoodSpot> spots, {
  required int month,
  String category = allCategory,
}) {
  return spots
      .where(
        (spot) =>
            spot.isInSeason(month) &&
            (category == allCategory || spot.category == category),
      )
      .toList();
}

/// 음식 이름·지역·시도·카테고리에 [query]가 들어간 음식을 찾습니다.
///
/// 비교 규칙(입력 중인 한글, 초성, 영타, 띄어쓰기)은 [HangulQuery]를 따릅니다.
/// [month]에 제철인 음식이 먼저, 그다음 이름이 검색어로 시작하는 음식이 먼저
/// 오도록 정렬합니다.
List<FoodSpot> searchSpots(
  List<FoodSpot> spots,
  String query, {
  required int month,
}) {
  final needle = HangulQuery(query);
  if (needle.isEmpty) return const [];

  final results = spots
      .where(
        (spot) => [
          spot.name,
          spot.region,
          spot.province,
          spot.category,
        ].any(needle.matches),
      )
      .toList();

  int rank(FoodSpot spot) =>
      (spot.isInSeason(month) ? 0 : 2) + (needle.isPrefixOf(spot.name) ? 0 : 1);

  results.sort((a, b) {
    final byRank = rank(a).compareTo(rank(b));
    if (byRank != 0) return byRank;
    final byName = a.name.compareTo(b.name);
    return byName != 0 ? byName : a.region.compareTo(b.region);
  });
  return results;
}

/// [searchSpots] 결과를 음식 이름별로 묶습니다(`배`, `배즙`, `배추`는 따로).
///
/// 이름이 [query]와 정확히 같은 그룹이 맨 앞이고, 나머지 그룹과 그룹 안 순서는
/// [results] 순서(제철·앞글자 일치 우선)를 따릅니다.
List<({String name, List<FoodSpot> spots})> groupSearchResults(
  List<FoodSpot> results,
  String query,
) {
  final byName = <String, List<FoodSpot>>{};
  for (final spot in results) {
    byName.putIfAbsent(spot.name.trim(), () => []).add(spot);
  }
  final needle = HangulQuery(query);
  final groups = [
    for (final MapEntry(:key, :value) in byName.entries)
      (name: key, spots: value),
  ];
  return [
    ...groups.where((group) => needle.isExactly(group.name)),
    ...groups.where((group) => !needle.isExactly(group.name)),
  ];
}
