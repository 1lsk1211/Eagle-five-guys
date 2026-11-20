import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/food_spot.dart';
import '../supabase_service.dart';
import 'food_rows.dart';
import 'local_foods.dart';

/// [supabase]: 방금 서버에서 받음 · [cached]: 폰에 저장해 둔 데이터 사용
/// · [local]: 받은 적도 없어서 앱에 든 예시 데이터 사용
enum FoodDataSource { supabase, cached, local }

/// 폰에 저장해 둔 원본과, 그때의 DB 버전 숫자
class CachedFoodRows {
  const CachedFoodRows(this.rows, {this.version});

  final List<Map<String, dynamic>> rows;

  /// 저장할 때의 `food_data_version.version`. 모르면(옛 저장본 등) null → 다음에 다시 받음
  final int? version;
}

/// 서버에서 받은 원본을 폰에 저장해 두고, 다음 실행 때 바로 꺼내 씀
abstract interface class FoodRowsCache {
  Future<CachedFoodRows?> read();
  Future<void> write(List<Map<String, dynamic>> rows, {int? version});
}

/// [SharedPreferences]에 JSON 문자열 하나와 버전 숫자로 저장하는 기본 캐시
class PrefsFoodRowsCache implements FoodRowsCache {
  const PrefsFoodRowsCache();

  static const _rowsKey = 'food_rows_cache_v1';
  static const _versionKey = 'food_rows_version_v1';

  @override
  Future<CachedFoodRows?> read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_rowsKey);
      if (raw == null) return null;
      return CachedFoodRows(
        await _offMainThread(raw.length > _bigJson, _decodeRows, raw),
        version: prefs.getInt(_versionKey),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(List<Map<String, dynamic>> rows, {int? version}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // 행을 먼저 저장. 중간에 실패해도 버전이 옛 값이라 다음에 다시 받음
      await prefs.setString(
        _rowsKey,
        await _offMainThread(rows.length > _bigRows, jsonEncode, rows),
      );
      if (version == null) {
        await prefs.remove(_versionKey);
      } else {
        await prefs.setInt(_versionKey, version);
      }
    } catch (_) {
      // 저장 실패해도 지금 화면엔 영향 없어서 넘어감
    }
  }
}

/// 이보다 크면 다른 스레드(isolate)에서 처리. 음식 2천 개쯤을 화면 그리는 스레드에서
/// 풀면 화면이 몇 초씩 멈춰서. 작으면(테스트 등) 그냥 바로 처리
const _bigRows = 300;
const _bigJson = 100000;

Future<R> _offMainThread<Q, R>(bool big, R Function(Q) work, Q input) async =>
    big ? compute(work, input) : work(input);

List<Map<String, dynamic>> _decodeRows(String raw) => [
  for (final row in jsonDecode(raw) as List)
    Map<String, dynamic>.from(row as Map),
];

List<FoodSpot> _spotsFromRows(List<Map<String, dynamic>> rows) =>
    rows.expand(spotsFromFoodRow).toList();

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
typedef FoodVersionLoader = Future<int> Function();

/// 제철 음식 데이터 가져오기
///
/// - 처음 실행: 서버에서 전체를 받아 버전 숫자와 같이 폰에 저장함.
/// - 다음 실행부터: [load]가 저장본으로 바로 화면을 띄우고, [refresh]가 뒤에서
///   버전 숫자만 확인해서 DB가 바뀌었을 때만 전체를 다시 받음.
/// - 저장본도 없고 서버에도 못 닿으면 [localFoodSpots]로 대신해서 앱이 안 멈추게 함
///
/// 날짜·카테고리 필터는 앱 안에서 함
class FoodRepository {
  FoodRepository({
    FoodRowsLoader? loadRows,
    FoodVersionLoader? loadVersion,
    FoodRowsCache? cache,
  }) : _loadRows =
           loadRows ??
           (SupabaseService.isInitialized ? _loadFromSupabase : null),
       _loadVersion =
           loadVersion ??
           (loadRows == null && SupabaseService.isInitialized
               ? _loadVersionFromSupabase
               : null),
       // 테스트처럼 loadRows를 직접 넣으면, 따로 안 주는 한 캐시 안 씀.
       // Supabase 초기화가 인터넷 문제로 늦어도 저장본은 쓸 수 있게
       // 초기화 여부가 아니라 설정 여부로 판단
       _cache =
           cache ??
           (loadRows == null && SupabaseService.isConfigured
               ? const PrefsFoodRowsCache()
               : null);

  final FoodRowsLoader? _loadRows;
  final FoodVersionLoader? _loadVersion;
  final FoodRowsCache? _cache;

  /// 지금 화면에 쓰는 데이터의 DB 버전. 모르면 null
  int? _version;

  /// 마지막으로 받기에 실패한 이유. 기본 데이터로 대체할 때 안내에 씀
  Object? _lastError;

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

  static Future<int> _loadVersionFromSupabase() async {
    final row = await SupabaseService.client
        .from('food_data_version')
        .select('version')
        .single()
        .timeout(const Duration(seconds: 5));
    return (row['version'] as num).toInt();
  }

  /// 화면에 처음 띄울 데이터. 저장본이 있으면 서버 안 기다리고 바로 돌려줌
  Future<FoodData> load() async {
    final cached = await _loadCached();
    if (cached != null) return cached;
    if (_loadRows == null) {
      return const FoodData(localFoodSpots, FoodDataSource.local);
    }
    return await _download() ?? _offlineFallback;
  }

  /// DB가 바뀌었는지 확인. 화면을 바꿔야 하면 새 데이터, 그대로면 null 돌려줌
  ///
  /// 버전 숫자가 저장본과 같으면 전체를 안 받음. 서버에 못 닿으면
  /// 보던 데이터는 그대로 두고 [FoodData.offline]만 켬
  Future<FoodData?> refresh(FoodData current) async {
    final loadRows = _loadRows;
    final hasData = current.source != FoodDataSource.local;
    if (loadRows == null) {
      // 시작할 때 Supabase 초기화에 실패함. 이번 실행 중에는 서버에 닿을 수 없음
      return hasData && !current.offline ? _asOffline(current) : null;
    }

    final loadVersion = _loadVersion;
    if (loadVersion == null) {
      // 버전을 알 수 없으면 인터넷 없이 보던 중일 때만 다시 받아 봄
      if (!current.offline) return null;
      return _download();
    }

    final int remote;
    try {
      remote = await loadVersion();
    } catch (_) {
      return hasData && !current.offline ? _asOffline(current) : null;
    }
    if (hasData && remote == _version) {
      // 그대로임. 인터넷이 돌아왔다면 지도만 다시 켬
      return current.offline ? FoodData(current.spots, current.source) : null;
    }
    return await _download(knownVersion: remote) ??
        (hasData && !current.offline ? _asOffline(current) : null);
  }

  /// 전체를 받아 저장. 못 받으면 null
  ///
  /// 버전을 먼저 읽고 행을 받아서, 그 사이 DB가 바뀌어도 옛 버전으로 저장돼
  /// 다음 확인 때 다시 받음 (새 데이터를 놓치는 일은 없음)
  Future<FoodData?> _download({int? knownVersion}) async {
    final loadRows = _loadRows!;
    try {
      var version = knownVersion;
      if (version == null && _loadVersion != null) {
        try {
          version = await _loadVersion();
        } catch (_) {
          // 버전 테이블이 아직 없어도 데이터는 받음. 다음에 다시 확인
        }
      }
      final rows = await loadRows();
      final spots = await _offMainThread(
        rows.length > _bigRows,
        _spotsFromRows,
        rows,
      );
      if (spots.isEmpty) {
        return const FoodData(
          localFoodSpots,
          FoodDataSource.local,
          notice: 'Supabase에 데이터가 없어 기본 데이터를 표시합니다.',
        );
      }
      await _cache?.write(rows, version: version);
      _version = version;
      return FoodData(spots, FoodDataSource.supabase);
    } catch (error) {
      _lastError = error;
      return null;
    }
  }

  FoodData get _offlineFallback => FoodData(
    localFoodSpots,
    FoodDataSource.local,
    notice: '데이터를 불러오지 못해 기본 데이터를 표시합니다. ($_lastError)',
    offline: true,
  );

  static FoodData _asOffline(FoodData current) => FoodData(
    current.spots,
    current.source,
    notice: '인터넷에 연결되지 않아 마지막으로 받은 데이터를 보여줘요.',
    offline: true,
  );

  Future<FoodData?> _loadCached() async {
    final cached = await _cache?.read();
    if (cached == null) return null;
    final spots = await _offMainThread(
      cached.rows.length > _bigRows,
      _spotsFromRows,
      cached.rows,
    );
    if (spots.isEmpty) return null;
    _version = cached.version;
    return FoodData(spots, FoodDataSource.cached);
  }
}
