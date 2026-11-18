import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/food_spot.dart';
import '../supabase_service.dart';
import 'food_rows.dart';
import 'local_foods.dart';

/// [supabase]: 방금 서버에서 받음 · [cached]: 인터넷이 안 돼서 마지막 저장본 사용
/// · [local]: 받은 적도 없어서 앱에 든 예시 데이터 사용
enum FoodDataSource { supabase, cached, local }

/// 서버에서 받은 원본을 폰에 저장해 두고, 인터넷 끊기면 다시 꺼내 씀
abstract interface class FoodRowsCache {
  Future<List<Map<String, dynamic>>?> read();
  Future<void> write(List<Map<String, dynamic>> rows);
}

/// [SharedPreferences]에 JSON 문자열 하나로 저장하는 기본 캐시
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
      // 저장 실패해도 지금 화면엔 영향 없어서 넘어감
    }
  }
}

class FoodData {
  const FoodData(this.spots, this.source, {this.notice, this.offline = false});

  final List<FoodSpot> spots;
  final FoodDataSource source;

  /// 서버에 못 닿아서(인터넷 끊김 등) 대신 데이터를 보여주는 중이면 true.
  /// 이때는 카카오 지도도 못 불러와서 앱에 그린 지도를 씀
  final bool offline;

  /// 기본 데이터로 바뀐 이유 등 사용자에게 알려줄 내용
  final String? notice;
}

typedef FoodRowsLoader = Future<List<Map<String, dynamic>>> Function();

/// 제철 음식 데이터 가져오기
///
/// 앱 시작할 때 전체를 한 번 받고, 날짜·카테고리 필터는 앱 안에서 함.
/// 받은 데이터는 폰에 저장해 두고 인터넷 끊기면 그걸로 같은 화면을 보여줌.
/// 저장본도 없으면 [localFoodSpots]로 대신해서 앱이 안 멈추게 함
class FoodRepository {
  FoodRepository({FoodRowsLoader? loadRows, FoodRowsCache? cache})
    : _loadRows =
          loadRows ??
          (SupabaseService.isInitialized ? _loadFromSupabase : null),
      // 테스트처럼 loadRows를 직접 넣으면, 따로 안 주는 한 캐시 안 씀.
      // Supabase 초기화가 인터넷 문제로 늦어도 저장본은 쓸 수 있게
      // 초기화 여부가 아니라 설정 여부로 판단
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

  /// PostgREST는 한 번에 최대 1000행이라 나눠서 받음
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
      // 설정은 됐는데 초기화 실패(시작할 때 인터넷 끊김 등)면 저장본 사용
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
