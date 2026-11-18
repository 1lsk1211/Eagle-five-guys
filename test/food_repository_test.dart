import 'package:flutter_test/flutter_test.dart';
import 'package:seasonal_table_seasonal_food/data/food_repository.dart';
import 'package:seasonal_table_seasonal_food/data/food_rows.dart';
import 'package:seasonal_table_seasonal_food/data/local_foods.dart';
import 'package:seasonal_table_seasonal_food/data/region_coords.dart';
import 'package:seasonal_table_seasonal_food/models/food_spot.dart';
import 'package:seasonal_table_seasonal_food/utils/dates.dart';

void main() {
  final row = {
    'id': 42,
    'name': '사과',
    'category': 'fruit',
    'description': null,
    'food_seasons': [
      {'month': 10, 'is_peak': true},
      {'month': 9, 'is_peak': false},
    ],
    'food_regions': [
      {
        'regions': {'id': 120, 'name': '경상북도 > 영양군'},
      },
    ],
  };

  group('FoodRepository', () {
    test(
      'first run downloads everything and saves it with the version',
      () async {
        final cache = _MemoryCache();
        var downloads = 0;
        final data = await FoodRepository(
          loadRows: () async {
            downloads++;
            return [row];
          },
          loadVersion: () async => 3,
          cache: cache,
        ).load();
        expect(data.source, FoodDataSource.supabase);
        expect(data.offline, isFalse);
        expect(downloads, 1);
        expect(cache.saved?.version, 3);
        expect(cache.saved?.rows, [row]);
      },
    );

    test(
      'later runs show the saved copy without waiting for the server',
      () async {
        final cache = _MemoryCache()..saved = CachedFoodRows([row], version: 3);
        var downloads = 0;
        final data = await FoodRepository(
          loadRows: () async {
            downloads++;
            return [row];
          },
          loadVersion: () async => throw StateError('should not be called'),
          cache: cache,
        ).load();
        expect(data.source, FoodDataSource.cached);
        expect(data.offline, isFalse);
        expect(data.notice, isNull);
        expect(data.spots.single.id, 42120);
        expect(downloads, 0);
      },
    );

    test('refresh skips the download when the version is unchanged', () async {
      final cache = _MemoryCache()..saved = CachedFoodRows([row], version: 3);
      var downloads = 0;
      final repository = FoodRepository(
        loadRows: () async {
          downloads++;
          return [row];
        },
        loadVersion: () async => 3,
        cache: cache,
      );
      final current = await repository.load();
      expect(await repository.refresh(current), isNull);
      expect(downloads, 0);
    });

    test('refresh downloads again when the version changed', () async {
      final cache = _MemoryCache()..saved = CachedFoodRows([row], version: 3);
      final repository = FoodRepository(
        loadRows: () async => [
          {...row, 'id': 43},
        ],
        loadVersion: () async => 4,
        cache: cache,
      );
      final current = await repository.load();
      final fresh = await repository.refresh(current);
      expect(fresh?.source, FoodDataSource.supabase);
      expect(fresh?.spots.single.id, 43120);
      expect(cache.saved?.version, 4);
      // 받은 뒤에는 같은 버전이니 다시 받지 않음
      expect(await repository.refresh(fresh!), isNull);
    });

    test('an old saved copy without a version is downloaded once', () async {
      final cache = _MemoryCache()..saved = CachedFoodRows([row]);
      final repository = FoodRepository(
        loadRows: () async => [row],
        loadVersion: () async => 1,
        cache: cache,
      );
      final fresh = await repository.refresh(await repository.load());
      expect(fresh?.source, FoodDataSource.supabase);
      expect(cache.saved?.version, 1);
    });

    test(
      'refresh keeps the saved copy and marks offline without internet',
      () async {
        final cache = _MemoryCache()..saved = CachedFoodRows([row], version: 3);
        var online = false;
        final repository = FoodRepository(
          loadRows: () async => [row],
          loadVersion: () async => online ? 3 : throw Exception('offline'),
          cache: cache,
        );
        final current = await repository.load();
        final offline = await repository.refresh(current);
        expect(offline?.source, FoodDataSource.cached);
        expect(offline?.offline, isTrue);
        expect(offline?.notice, isNotNull);
        expect(
          [for (final s in offline!.spots) s.id],
          [for (final s in current.spots) s.id],
        );
        // 계속 끊겨 있으면 화면을 또 바꾸지 않음
        expect(await repository.refresh(offline), isNull);

        // 인터넷이 돌아오면 버전이 같아도 지도를 다시 켬
        online = true;
        final back = await repository.refresh(offline);
        expect(back?.offline, isFalse);
        expect(back?.notice, isNull);
      },
    );

    test('still downloads when the version table is missing', () async {
      final cache = _MemoryCache();
      final data = await FoodRepository(
        loadRows: () async => [row],
        loadVersion: () async => throw Exception('relation does not exist'),
        cache: cache,
      ).load();
      expect(data.source, FoodDataSource.supabase);
      expect(cache.saved?.version, isNull);
    });

    test('falls back to local data when nothing is cached', () async {
      final data = await FoodRepository(
        loadRows: () async => throw Exception('offline'),
        cache: _MemoryCache(),
      ).load();
      expect(data.source, FoodDataSource.local);
    });

    test('uses local data when Supabase is not initialized', () async {
      final data = await FoodRepository().load();
      expect(data.source, FoodDataSource.local);
      expect(data.spots, localFoodSpots);
    });

    test('parses rows from Supabase', () async {
      final data = await FoodRepository(loadRows: () async => [row]).load();
      expect(data.source, FoodDataSource.supabase);
      final spot = data.spots.single;
      expect(spot.id, 42120);
      expect(spot.name, '사과');
      expect(spot.category, '과일');
      expect(spot.emoji, '🍎');
      expect(spot.region, '영양');
      expect(spot.province, '경북');
      // 9월은 peak가 아니라 제철에서 빠집니다.
      expect(spot.months, [10]);
      expect(spot.description, '10월에 가장 맛있는 경상북도 영양군의 과일');
    });

    test('reads food_groups and falls back to name without it', () async {
      final data = await FoodRepository(
        loadRows: () async => [
          {
            ...row,
            'id': 7,
            'name': '영양 사과',
            'food_groups': {'name': '사과', 'description': ' '},
          },
          row,
        ],
      ).load();
      expect([for (final s in data.spots) s.groupName], ['사과', '사과']);
      final grouped = data.spots.first;
      expect(grouped.mainName, '사과');
      // 빈 설명은 없는 것으로 봅니다.
      expect(grouped.groupDescription, isNull);
      expect(data.spots.last.mainName, isNull);
    });

    test('uses every season month when no month is a peak', () async {
      final data = await FoodRepository(
        loadRows: () async => [
          {
            ...row,
            'food_seasons': [
              {'month': 10, 'is_peak': false},
              {'month': 9, 'is_peak': false},
            ],
          },
        ],
      ).load();
      expect(data.spots.single.months, [9, 10]);
    });

    test('skips foods without seasons or known regions', () async {
      final data = await FoodRepository(
        loadRows: () async => [
          row,
          {...row, 'id': 1, 'food_seasons': []},
          {
            ...row,
            'id': 2,
            'food_regions': [
              {
                'regions': {'id': 999, 'name': '없는도 > 없는군'},
              },
            ],
          },
        ],
      ).load();
      expect(data.spots.map((s) => s.id), [42120]);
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

    final octoberFruit = filterSpots(localFoodSpots, month: 10, category: '과일');
    expect(octoberFruit.map((s) => s.name), ['대추']);
  });

  test('foodEmoji does not confuse 배추 with 배', () {
    expect(foodEmoji('고랭지배추', '채소'), '🥬');
    expect(foodEmoji('나주배', '과일'), '🍐');
    expect(foodEmoji('송이주', '기타'), '🍶');
    expect(foodEmoji('양난', '기타'), '🍽️');
  });

  test('shortRegionName trims province and suffix', () {
    expect(shortRegionName('경상북도 > 영양군'), '영양');
    expect(shortRegionName('대구광역시'), '대구');
    expect(shortRegionName('전남광주통합특별시 > 여수시'), '여수');
  });

  test('shortProvinceName shortens the province part', () {
    expect(shortProvinceName('경상북도 > 영양군'), '경북');
    expect(shortProvinceName('대구광역시'), '대구');
    expect(shortProvinceName('강원특별자치도 > 홍천군'), '강원');
    expect(shortProvinceName('전남광주통합특별시 > 여수시'), '전남');
  });

  test('every province with coordinates has a pin position', () {
    for (final name in regionCoords.keys) {
      expect(provinceCoords, contains(shortProvinceName(name)), reason: name);
    }
    for (final spot in localFoodSpots) {
      expect(provinceCoords, contains(spot.province), reason: spot.name);
    }
  });

  test('addMonths clamps to the last day of the month', () {
    expect(addMonths(DateTime(2026, 1, 31), 1), DateTime(2026, 2, 28));
    expect(addMonths(DateTime(2026, 1, 15), -1), DateTime(2025, 12, 15));
  });
}

class _MemoryCache implements FoodRowsCache {
  CachedFoodRows? saved;

  @override
  Future<CachedFoodRows?> read() async => saved;

  @override
  Future<void> write(List<Map<String, dynamic>> rows, {int? version}) async =>
      saved = CachedFoodRows(rows, version: version);
}
