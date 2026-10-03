import 'package:flutter_test/flutter_test.dart';
import 'package:seasonal_table_seasonal_food/data/food_repository.dart';
import 'package:seasonal_table_seasonal_food/data/local_foods.dart';
import 'package:seasonal_table_seasonal_food/models/food_spot.dart';
import 'package:seasonal_table_seasonal_food/utils/dates.dart';

void main() {
  final row = {
    'id': 42,
    'region': '여수',
    'latitude': 34.76,
    'longitude': 127.66,
    'months': [9, 10],
    'foods': {
      'name': '고등어',
      'category': '수산물',
      'emoji': '🐟',
      'description': '고소한 고등어',
    },
  };

  group('FoodRepository', () {
    test('uses local data when Supabase is not initialized', () async {
      final data = await FoodRepository().load();
      expect(data.source, FoodDataSource.local);
      expect(data.spots, localFoodSpots);
    });

    test('parses rows from Supabase', () async {
      final data = await FoodRepository(loadRows: () async => [row]).load();
      expect(data.source, FoodDataSource.supabase);
      expect(data.spots.single.id, 42);
      expect(data.spots.single.name, '고등어');
      expect(data.spots.single.months, [9, 10]);
    });

    test('falls back to local data when loading fails', () async {
      final data = await FoodRepository(
        loadRows: () async => throw Exception('network down'),
      ).load();
      expect(data.source, FoodDataSource.local);
      expect(data.notice, contains('network down'));
    });

    test('falls back to local data when the table is empty', () async {
      final data = await FoodRepository(loadRows: () async => []).load();
      expect(data.source, FoodDataSource.local);
      expect(data.notice, isNotNull);
    });
  });

  test('filterSpots filters by month and category', () {
    final october = filterSpots(localFoodSpots, month: 10);
    expect(october.every((s) => s.months.contains(10)), isTrue);

    final octoberFruit = filterSpots(
      localFoodSpots,
      month: 10,
      category: '과일',
    );
    expect(octoberFruit.map((s) => s.name), ['대추']);
  });

  test('addMonths clamps to the last day of the month', () {
    expect(addMonths(DateTime(2026, 1, 31), 1), DateTime(2026, 2, 28));
    expect(addMonths(DateTime(2026, 1, 15), -1), DateTime(2025, 12, 15));
  });
}
