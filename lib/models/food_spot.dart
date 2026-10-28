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
    this.mainName,
    this.groupDescription,
  });

  final int id;

  /// 세부 품목 이름(`성주 토마토`, `논공 찰토마토`).
  final String name;

  /// 큰 분류 이름(`토마토`). Supabase `food_groups.name`이고, 없으면 [name]을 씁니다.
  final String? mainName;

  /// 큰 분류 설명(`food_groups.description`). 검색 폴더 요약에 보여줍니다.
  final String? groupDescription;
  final String category;
  final String emoji;
  final String description;
  final String region;

  /// 시·도 짧은 이름(`경북`, `부산`). 전국 지도에서는 이 단위로 핀을 묶습니다.
  final String province;
  final double latitude;
  final double longitude;
  final List<int> months;

  /// 검색 결과를 묶는 기준. 같은 큰 분류의 세부 품목은 한 그룹이 됩니다.
  String get groupName => (mainName ?? name).trim();

  /// 화면에 보여줄 `지역 이름`. 이름에 이미 지역이 들어 있으면(`성주 토마토`)
  /// `성주 성주 토마토`가 되지 않도록 이름만 씁니다.
  String get regionalName => name.replaceAll(' ', '').contains(region)
      ? name.trim()
      : '$region ${name.trim()}';

  /// `경북 청송`처럼 시·도와 지역을 붙인 산지 이름. 같으면(`제주`) 한 번만 씁니다.
  String get place =>
      region.startsWith(province) ? region : '$province $region';

  /// `9~11월`, `12~2월`처럼 이어지는 달을 묶은 제철 표시. 1년 내내면 `연중`.
  String get seasonRangeLabel {
    if (months.length == 12) return '연중';
    if (months.isEmpty) return '';
    final set = months.toSet();
    // 제철이 아닌 달 다음부터 세어야 12~2월처럼 해를 넘는 구간이 하나로 묶입니다.
    var start = 1;
    while (set.contains(start)) {
      start++;
    }
    final ranges = <(int, String)>[];
    int? from;
    var prev = 0;
    for (var i = 0; i < 12; i++) {
      final m = (start - 1 + i) % 12 + 1;
      if (set.contains(m)) {
        from ??= m;
        prev = m;
      } else if (from != null) {
        ranges.add((from, from == prev ? '$from월' : '$from~$prev월'));
        from = null;
      }
    }
    if (from != null) {
      ranges.add((from, from == prev ? '$from월' : '$from~$prev월'));
    }
    ranges.sort((a, b) => a.$1.compareTo(b.$1));
    return ranges.map((r) => r.$2).join(', ');
  }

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

/// 음식 이름·큰 분류·지역·시도·카테고리에 [query]가 들어간 음식을 찾습니다.
///
/// 비교 규칙(입력 중인 한글, 초성, 영타, 띄어쓰기)은 [HangulQuery]를 따릅니다.
/// [month]에 제철인 음식이 먼저, 그다음 이름이나 큰 분류가 검색어로 시작하는
/// 음식이 먼저 오도록 정렬합니다.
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
          spot.groupName,
          spot.region,
          spot.province,
          spot.category,
        ].any(needle.matches),
      )
      .toList();

  int rank(FoodSpot spot) =>
      (spot.isInSeason(month) ? 0 : 2) +
      (needle.isPrefixOf(spot.name) || needle.isPrefixOf(spot.groupName)
          ? 0
          : 1);

  results.sort((a, b) {
    final byRank = rank(a).compareTo(rank(b));
    if (byRank != 0) return byRank;
    final byName = a.name.compareTo(b.name);
    return byName != 0 ? byName : a.region.compareTo(b.region);
  });
  return results;
}

/// [searchSpots] 결과를 큰 분류([FoodSpot.groupName])별로 묶습니다.
/// `성주 딸기`, `논산 딸기`는 `딸기` 한 그룹이고, `배`, `배즙`, `배추`는 따로입니다.
///
/// 이름이 [query]와 정확히 같은 그룹이 맨 앞이고, 나머지 그룹과 그룹 안 순서는
/// [results] 순서(제철·앞글자 일치 우선)를 따릅니다.
List<({String name, List<FoodSpot> spots})> groupSearchResults(
  List<FoodSpot> results,
  String query,
) {
  final byName = <String, List<FoodSpot>>{};
  for (final spot in results) {
    byName.putIfAbsent(spot.groupName, () => []).add(spot);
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
