import 'package:flutter/painting.dart';

import '../theme.dart';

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

  String get monthsLabel => months.length == 12
      ? '연중'
      : months.map((m) => '$m월').join(' · ');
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
