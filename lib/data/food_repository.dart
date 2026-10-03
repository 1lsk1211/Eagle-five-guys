import '../models/food_spot.dart';
import '../supabase_service.dart';
import 'local_foods.dart';

enum FoodDataSource { supabase, local }

class FoodData {
  const FoodData(this.spots, this.source, {this.notice});

  final List<FoodSpot> spots;
  final FoodDataSource source;

  /// 기본 데이터로 대체된 이유 등 사용자에게 알려줄 내용.
  final String? notice;
}

typedef FoodRowsLoader = Future<List<Map<String, dynamic>>> Function();

/// 제철 음식 데이터를 가져옵니다.
///
/// 앱 시작 시 한 번 전체를 받아오고, 날짜·카테고리 필터는 앱 안에서 합니다.
/// Supabase를 쓸 수 없으면 [localFoodSpots]로 대체해 앱이 멈추지 않게 합니다.
class FoodRepository {
  FoodRepository({FoodRowsLoader? loadRows})
    : _loadRows =
          loadRows ??
          (SupabaseService.isInitialized ? _loadFromSupabase : null);

  final FoodRowsLoader? _loadRows;

  static const _columns =
      'id, region, latitude, longitude, months, '
      'foods(name, category, emoji, description)';

  static Future<List<Map<String, dynamic>>> _loadFromSupabase() async {
    return await SupabaseService.client
        .from('food_spots')
        .select(_columns)
        .order('id')
        .timeout(const Duration(seconds: 10));
  }

  Future<FoodData> load() async {
    final loadRows = _loadRows;
    if (loadRows == null) {
      return const FoodData(localFoodSpots, FoodDataSource.local);
    }

    try {
      final rows = await loadRows();
      final spots = rows.map(FoodSpot.fromJson).toList();
      if (spots.isEmpty) {
        return const FoodData(
          localFoodSpots,
          FoodDataSource.local,
          notice: 'Supabase에 데이터가 없어 기본 데이터를 표시합니다.',
        );
      }
      return FoodData(spots, FoodDataSource.supabase);
    } catch (error) {
      return FoodData(
        localFoodSpots,
        FoodDataSource.local,
        notice: '데이터를 불러오지 못해 기본 데이터를 표시합니다. ($error)',
      );
    }
  }
}
