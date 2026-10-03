import 'package:flutter/painting.dart';

import '../theme.dart';

const allCategory = '전체';
const foodCategories = ['과일', '채소', '수산물', '축산물'];

/// 지도 위 핀 하나 = 특정 지역에서 나는 제철 음식 하나.
///
/// Supabase의 `food_spots` 행과 연결된 `foods` 행을 합친 형태입니다.
class FoodSpot {
  const FoodSpot({
    required this.id,
    required this.name,
    required this.category,
    required this.emoji,
    required this.description,
    required this.region,
    required this.latitude,
    required this.longitude,
    required this.months,
  });

  factory FoodSpot.fromJson(Map<String, dynamic> json) {
    final food = json['foods'] as Map<String, dynamic>;
    return FoodSpot(
      id: (json['id'] as num).toInt(),
      name: food['name'] as String,
      category: food['category'] as String,
      emoji: food['emoji'] as String? ?? '🍽️',
      description: food['description'] as String? ?? '',
      region: json['region'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      months: (json['months'] as List).map((m) => (m as num).toInt()).toList(),
    );
  }

  final int id;
  final String name;
  final String category;
  final String emoji;
  final String description;
  final String region;
  final double latitude;
  final double longitude;
  final List<int> months;

  Color get color => AppColors.category(category);

  bool isInSeason(int month) => months.contains(month);

  String get monthsLabel => months.map((m) => '$m월').join(' · ');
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
