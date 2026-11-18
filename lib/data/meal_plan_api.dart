import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/meal_plan.dart';
import '../supabase_service.dart';
import '../utils/intake_target.dart';
import '../utils/meal_nutrition.dart';
import 'demo_composition.dart';
import 'meal_recommend_parser.dart';

/// 화면에 그대로 보여줄 문구를 담은 오류
class MealPlanException implements Exception {
  const MealPlanException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 서버를 못 써서 예시 계산기로 바꿔야 할 때 (인터넷 끊김, 설정 없음, 내 정보 없음)
///
/// [reason]은 결과 화면 위에 안내로 보여줌
class MealPlanUnavailable implements Exception {
  const MealPlanUnavailable(this.reason);

  final String reason;

  @override
  String toString() => reason;
}

/// 식단 후보 받아오기
///
/// - [ServerMealPlanApi]: Supabase 서버 함수 `meal-recommend` (AI 메뉴 + 실제 성분표 계산)
/// - [DemoMealPlanApi]: 앱 안 예시 계산기
/// - [FallbackMealPlanApi]: 서버 먼저, 못 쓰면 예시 계산기 (앱 기본값)
abstract interface class MealPlanApi {
  Future<MealPlanResult> plan(MealPlanRequest request);

  static MealPlanApi create() => FallbackMealPlanApi();
}

/// 서버를 먼저 부르고, 인터넷이 없거나 설정이 없으면 예시 계산기로 바꿈
///
/// 서버가 답은 했는데 실패한 경우(시간 초과, 메뉴 못 만듦 등)는 그대로 오류로 보여줌
class FallbackMealPlanApi implements MealPlanApi {
  FallbackMealPlanApi({
    MealPlanApi? primary,
    this.fallback = const DemoMealPlanApi(),
  }) : primary = primary ?? ServerMealPlanApi();

  final MealPlanApi primary;
  final MealPlanApi fallback;

  @override
  Future<MealPlanResult> plan(MealPlanRequest request) async {
    try {
      return await primary.plan(request);
    } on MealPlanUnavailable catch (error) {
      final demo = await fallback.plan(request);
      return MealPlanResult(
        candidates: demo.candidates,
        demo: true,
        notice: error.reason,
      );
    }
  }
}

/// Supabase 서버 함수 `meal-recommend` 호출
///
/// 서버가 AI로 메뉴를 받고, 성분표로 영양을 계산해서 안 맞으면 AI에게 한 번 고쳐 받음.
/// 그래서 오래 걸릴 수 있음 (서버 한도 130초)
class ServerMealPlanApi implements MealPlanApi {
  /// [functions]를 안 주면 앱의 Supabase client 사용 (테스트에서 바꿔 끼움)
  ServerMealPlanApi({this._functions});

  static const functionName = 'meal-recommend';

  /// 서버 한도(130초)보다 조금 길게
  static const timeout = Duration(seconds: 140);

  final FunctionsClient? _functions;

  FunctionsClient? get _client =>
      _functions ??
      (SupabaseService.isInitialized ? SupabaseService.client.functions : null);

  @override
  Future<MealPlanResult> plan(MealPlanRequest request) async {
    final client = _client;
    if (client == null) {
      throw const MealPlanUnavailable('서버 설정이 없어서 앱 안 예시 성분표로 계산했어요.');
    }
    if (request.profile == null) {
      throw const MealPlanUnavailable(
        '내 정보가 없어서 성인 평균·예시 성분표로 계산했어요. 내 정보를 넣으면 AI가 실제 성분표로 짜 줘요.',
      );
    }
    final FunctionResponse response;
    try {
      response = await client
          .invoke(functionName, body: request.toRecommendJson())
          .timeout(timeout);
    } on TimeoutException {
      throw const MealPlanException('응답이 너무 늦어요. 잠시 후 다시 시도해 주세요.');
    } on FunctionsFetchException {
      throw const MealPlanUnavailable('인터넷이 연결되지 않아 앱 안 예시 성분표로 계산했어요.');
    } on FunctionException catch (error) {
      throw MealPlanException(describeError(error.status, error.details));
    }
    final data = response.data;
    final result = data is Map<String, dynamic>
        ? parseRecommendResponse(data, request)
        : null;
    if (result == null || result.candidates.isEmpty) {
      throw const MealPlanException('추천할 메뉴를 만들지 못했어요. 재료를 바꿔 다시 시도해 주세요.');
    }
    return result;
  }

  /// 서버 오류 코드 → 화면 문구
  static String describeError(int status, Object? details) {
    final code = details is Map ? details['error'] : null;
    return switch ((status, code)) {
      (_, 'profile_required') => '식단을 짜려면 내 정보(성별·태어난 해)가 필요해요.',
      (_, 'no_targets_for_age') => '만 3세 이상만 추천할 수 있어요. 내 정보를 확인해 주세요.',
      (_, 'bad_request') => '요청에 문제가 있어요. 잠시 후 다시 시도해 주세요.',
      (_, 'not_configured') => '식단 서버 설정이 아직 안 됐어요.',
      (_, 'db_unavailable') => '성분표를 불러오지 못했어요. 잠시 후 다시 시도해 주세요.',
      (_, 'no_menus' || 'invalid_json') => '추천할 메뉴를 만들지 못했어요. 다시 시도해 주세요.',
      (_, 'upstream_error' || 'upstream_unreachable') =>
        'AI 추천을 지금 쓸 수 없어요. 잠시 후 다시 시도해 주세요.',
      (429, _) || (_, 'rate_limited') => '요청이 많아요. 잠시 후 다시 시도해 주세요.',
      (504, _) || (_, 'timeout') => '응답이 너무 늦어요. 잠시 후 다시 시도해 주세요.',
      (404, _) => '식단 서버가 아직 준비되지 않았어요. (meal-recommend 함수 배포 필요)',
      _ => '식단을 받지 못했어요. ($status)',
    };
  }
}

/// 서버 없이 앱 안에서 만드는 예시 식단
///
/// 메뉴 후보는 정해진 틀(구이 정식·샐러드 덮밥·볶음)로 만들고,
/// 영양 계산·그램 보정·부족 추천은 서버와 같은 공식([meal_nutrition.dart])을 씀
class DemoMealPlanApi implements MealPlanApi {
  const DemoMealPlanApi({this.delay = const Duration(milliseconds: 600)});

  /// 로딩 화면이 보이게 일부러 기다리는 시간
  final Duration delay;

  @override
  Future<MealPlanResult> plan(MealPlanRequest request) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);

    final excluded = request.exclude.map((e) => e.trim()).toSet();
    bool allowed(String name) =>
        !excluded.any((e) => e.isNotEmpty && name.contains(e));

    // 재료 모으기 (같은 재료는 한 번만)
    final pool = <String, PlannedItem>{};
    void add(String name, IngredientSource source, {double? grams}) {
      final composition = findComposition(name);
      final key = composition?.name ?? name.trim();
      if (key.isEmpty || pool.containsKey(key) || !allowed(key)) return;
      pool[key] = PlannedItem(
        name: key,
        grams: grams ?? composition?.defaultGrams ?? 80.0,
        source: source,
        composition: composition,
        available: grams,
      );
    }

    for (final item in request.pantry) {
      add(item.name, IngredientSource.pantry, grams: item.grams);
    }
    for (final name in request.seasonal) {
      add(name, IngredientSource.seasonal);
    }
    if (request.basics) {
      for (final name in basicIngredientNames) {
        add(name, IngredientSource.basic);
      }
    }

    List<PlannedItem> byRole(IngredientRole role) => [
      for (final item in pool.values)
        if (item.composition?.role == role) item,
    ];
    final grains = byRole(IngredientRole.grain);
    final proteins = byRole(IngredientRole.protein);
    final vegetables = byRole(IngredientRole.vegetable);
    final fruits = byRole(IngredientRole.fruit);
    final unknown = [
      for (final item in pool.values)
        if (item.composition == null) item,
    ];
    if (pool.isEmpty || (proteins.isEmpty && vegetables.isEmpty)) {
      throw const MealPlanException('재료가 너무 적어요. 단백질이나 채소 재료를 하나 이상 넣어 주세요.');
    }

    // 집 재료를 우선, 그다음 제철, 기본 재료 순
    int rank(PlannedItem item) => item.source.index;
    for (final list in [proteins, vegetables, fruits, grains]) {
      list.sort((a, b) => rank(a).compareTo(rank(b)));
    }

    final templates = <_Template>[
      _Template.grilled,
      _Template.saladBowl,
      _Template.stirFry,
    ];
    final candidates = <MealCandidate>[];
    for (final (index, template) in templates.indexed) {
      final protein = proteins.isEmpty
          ? null
          : proteins[index % proteins.length];
      final items = template.pick(
        protein: protein,
        vegetables: vegetables,
        fruits: fruits,
        grain: grains.isEmpty ? null : grains.first,
        snack: request.slot == MealSlot.snack,
      );
      // 제철 재료는 꼭 넣기 (예시 틀에 안 들어갔으면 곁들임으로)
      for (final item in pool.values) {
        if (item.source == IngredientSource.seasonal && !items.contains(item)) {
          items.add(item);
        }
      }
      items.addAll(unknown.where((u) => !items.contains(u)));
      if (items.isEmpty) continue;

      // 후보마다 그램을 따로 바꾸니 복사해서 씀
      final copies = [
        for (final item in items)
          PlannedItem(
            name: item.name,
            grams: item.grams,
            source: item.source,
            composition: item.composition,
            available: item.available,
            category: item.category,
          ),
      ];
      adjustGrams(copies, request.target);
      final results = evaluate(sumNutrients(copies), request.target);
      final names = [for (final item in copies) item.name];
      candidates.add(
        MealCandidate(
          name: template.title(protein?.name, names),
          cooking: template.cooking,
          dishes: template.dishes(protein?.name, names),
          steps: template.steps(protein?.name),
          ingredients: [for (final item in copies) item.toIngredient()],
          nutrients: results,
          nutritionScore: nutritionScore(results),
          suggestions: suggestFor(
            results,
            used: names.toSet(),
            seasonal: request.seasonal.toSet(),
            exclude: excluded,
          ),
        ),
      );
    }
    if (candidates.isEmpty) {
      throw const MealPlanException('추천할 메뉴를 만들지 못했어요. 재료를 바꿔 다시 시도해 주세요.');
    }
    return MealPlanResult(candidates: candidates, demo: true);
  }
}

/// 예시 식단 틀 3가지
enum _Template {
  grilled('구이'),
  saladBowl('샐러드'),
  stirFry('볶음');

  const _Template(this.cooking);

  final String cooking;

  List<PlannedItem> pick({
    required PlannedItem? protein,
    required List<PlannedItem> vegetables,
    required List<PlannedItem> fruits,
    required PlannedItem? grain,
    required bool snack,
  }) {
    // 간식이면 가볍게: 과일 + 단백질 조금
    if (snack) {
      return [?protein, ...fruits.take(1), ...vegetables.take(1)];
    }
    return switch (this) {
      _Template.grilled => [
        ?protein,
        ...vegetables.take(2),
        ?grain,
        ...fruits.take(1),
      ],
      _Template.saladBowl => [
        ?protein,
        ...vegetables.take(1),
        ...fruits.take(2),
        ?grain,
      ],
      _Template.stirFry => [?protein, ...vegetables.reversed.take(2), ?grain],
    };
  }

  String title(String? protein, List<String> names) {
    final main = protein ?? (names.isEmpty ? '제철' : names.first);
    final veg = names.where((n) => n != main && n != '쌀밥').firstOrNull;
    return switch (this) {
      _Template.grilled => '$main 구이 정식',
      _Template.saladBowl => veg == null ? '$main 샐러드 덮밥' : '$main $veg 샐러드 덮밥',
      _Template.stirFry => '$main 볶음 한 그릇',
    };
  }

  List<String> dishes(String? protein, List<String> names) {
    final main = protein ?? '채소';
    final others = names.where((n) => n != protein && n != '쌀밥').toList();
    return switch (this) {
      _Template.grilled => [
        '$main 구이',
        if (others.isNotEmpty) '${others.first} 곁들임',
        if (names.contains('쌀밥')) '밥',
      ],
      _Template.saladBowl => ['$main 샐러드', if (names.contains('쌀밥')) '밥'],
      _Template.stirFry => ['$main 채소볶음', if (names.contains('쌀밥')) '밥'],
    };
  }

  List<String> steps(String? protein) {
    final main = protein ?? '재료';
    return switch (this) {
      _Template.grilled => [
        '$main에 소금·후추로 밑간해 팬에 노릇하게 구워요.',
        '채소는 씻어서 먹기 좋게 썰어 곁들여요.',
        '과일은 후식으로 내요.',
      ],
      _Template.saladBowl => [
        '${_eul(main)} 익혀 한입 크기로 썰어요.',
        '채소와 과일을 썰어 그릇에 담고 ${_eul(main)} 올려요.',
        '올리브유·식초·소금으로 가볍게 드레싱해요.',
      ],
      _Template.stirFry => [
        '${_gwa(main)} 채소를 비슷한 크기로 썰어요.',
        '달군 팬에 기름을 두르고 ${_eul(main)} 먼저 볶아요.',
        '채소를 넣고 간장 조금으로 간해 밥에 곁들여요.',
      ],
    };
  }
}

/// 받침 있으면 [withFinal], 없으면 [withoutFinal] (`두부를`, `닭가슴살을`)
String _josa(String word, String withFinal, String withoutFinal) {
  if (word.isEmpty) return withoutFinal;
  final last = word.codeUnitAt(word.length - 1);
  if (last < 0xAC00 || last > 0xD7A3) return withoutFinal;
  return (last - 0xAC00) % 28 == 0 ? withoutFinal : withFinal;
}

String _eul(String word) => '$word${_josa(word, '을', '를')}';
String _gwa(String word) => '$word${_josa(word, '과', '와')}';
