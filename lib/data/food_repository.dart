import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/food_spot.dart';
import '../supabase_service.dart';
import 'food_rows.dart';
import 'local_foods.dart';

/// [supabase]: 방금 서버에서 받음 · [cached]: 인터넷이 안 돼 마지막으로 받은 데이터를 씀
/// · [local]: 받은 적도 없어 앱에 들어 있는 예시 데이터를 씀.
enum FoodDataSource { supabase, cached, local }

/// 서버에서 받은 원본 행을 기기에 저장해 두고, 인터넷이 끊겼을 때 다시 꺼내 씁니다.
abstract interface class FoodRowsCache {
  Future<List<Map<String, dynamic>>?> read();
  Future<void> write(List<Map<String, dynamic>> rows);
}

/// [SharedPreferences]에 JSON 문자열 하나로 저장하는 기본 캐시.
class PrefsFoodRowsCache implements FoodRowsCache {
  const PrefsFoodRowsCache();

  static const _key = 'food_rows_cache_v1';

  @override
  Future<List<Map<String, dynamic>>?> read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return null;
      return [
        for (final row in jsonDecode(raw) as List)
          Map<String, dynamic>.from(row as Map),
      ];
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(List<Map<String, dynamic>> rows) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(rows));
    } catch (_) {
      // 저장에 실패해도 지금 화면에는 영향이 없으니 넘어갑니다.
    }
  }
}

class FoodData {
  const FoodData(this.spots, this.source, {this.notice, this.offline = false});

  final List<FoodSpot> spots;
  final FoodDataSource source;

  /// 서버에 닿지 못해(인터넷 끊김 등) 대신 데이터를 보여주는 중이면 true.
  /// 이때는 카카오 지도도 불러올 수 없어 앱에 그려 둔 지도를 씁니다.
  final bool offline;

  /// 기본 데이터로 대체된 이유 등 사용자에게 알려줄 내용.
  final String? notice;
}

typedef FoodRowsLoader = Future<List<Map<String, dynamic>>> Function();

/// 제철 음식 데이터를 가져옵니다.
///
/// 앱 시작 시 한 번 전체를 받아오고, 날짜·카테고리 필터는 앱 안에서 합니다.
/// 받아온 데이터는 기기에 저장해 두었다가, 인터넷이 끊기면 그걸로 똑같은 화면을 보여줍니다.
/// 저장된 것도 없으면 [localFoodSpots]로 대체해 앱이 멈추지 않게 합니다.
class FoodRepository {
  FoodRepository({FoodRowsLoader? loadRows, FoodRowsCache? cache})
    : _loadRows =
          loadRows ??
          (SupabaseService.isInitialized ? _loadFromSupabase : null),
      // 테스트처럼 loadRows를 직접 넣으면, 따로 주지 않는 한 캐시를 쓰지 않습니다.
      // Supabase 초기화가 인터넷 문제로 늦어져도 저장된 데이터는 쓸 수 있게,
      // 초기화 여부가 아니라 설정 여부로 정합니다.
      _cache =
          cache ??
          (loadRows == null && SupabaseService.isConfigured
              ? const PrefsFoodRowsCache()
              : null);

  final FoodRowsLoader? _loadRows;
  final FoodRowsCache? _cache;

  static const _columns =
      'id, name, category, description, '
      'food_groups(name, description), '
      'food_seasons(month, is_peak), food_regions(regions(id, name))';

  /// PostgREST는 한 번에 최대 1000행만 돌려주므로 나눠서 받아옵니다.
  static const _pageSize = 1000;

  static Future<List<Map<String, dynamic>>> _loadFromSupabase() async {
    final rows = <Map<String, dynamic>>[];
    while (true) {
      final page = await SupabaseService.client
          .from('foods')
          .select(_columns)
          .eq('is_visible', true)
          .order('id')
          .range(rows.length, rows.length + _pageSize - 1)
          .timeout(const Duration(seconds: 10));
      rows.addAll(page);
      if (page.length < _pageSize) return rows;
    }
  }

  Future<FoodData> load() async {
    final loadRows = _loadRows;
    if (loadRows == null) {
      // 설정은 돼 있는데 초기화에 실패했다면(시작할 때 인터넷 끊김 등) 저장된 데이터를 씁니다.
      if (SupabaseService.isConfigured) {
        final cached = await _loadCached();
        if (cached != null) return cached;
      }
      return const FoodData(localFoodSpots, FoodDataSource.local);
    }

    try {
      final rows = await loadRows();
      final spots = rows.expand(spotsFromFoodRow).toList();
      if (spots.isEmpty) {
        return const FoodData(
          localFoodSpots,
          FoodDataSource.local,
          notice: 'Supabase에 데이터가 없어 기본 데이터를 표시합니다.',
        );
      }
      await _cache?.write(rows);
      return FoodData(spots, FoodDataSource.supabase);
    } catch (error) {
      final cached = await _loadCached();
      if (cached != null) return cached;
      return FoodData(
        localFoodSpots,
        FoodDataSource.local,
        notice: '데이터를 불러오지 못해 기본 데이터를 표시합니다. ($error)',
        offline: true,
      );
    }
  }

  Future<FoodData?> _loadCached() async {
    final rows = await _cache?.read();
    if (rows == null) return null;
    final spots = rows.expand(spotsFromFoodRow).toList();
    if (spots.isEmpty) return null;
    return FoodData(
      spots,
      FoodDataSource.cached,
      notice: '인터넷에 연결되지 않아 마지막으로 받은 데이터를 보여줘요.',
      offline: true,
    );
  }
}
