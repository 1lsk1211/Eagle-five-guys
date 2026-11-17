import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../supabase_service.dart';
import 'ai_chef.dart' show AiChefException;

/// 재료 하나 (1인분, 손질 후 실제로 먹는 양)
class MenuIngredient {
  const MenuIngredient({required this.name, required this.grams});

  final String name;
  final double grams;

  factory MenuIngredient.fromJson(Map<String, dynamic> json) => MenuIngredient(
        name: json['name'] as String,
        grams: (json['grams'] as num).toDouble(),
      );

  Map<String, dynamic> toJson() => {'name': name, 'grams': grams};

  /// 그램 조정할 때 씀
  MenuIngredient withGrams(double value) => MenuIngredient(name: name, grams: value);
}

/// LLM이 제안한 메뉴 하나
class MealMenu {
  const MealMenu({
    required this.name,
    required this.description,
    required this.ingredients,
    required this.steps,
  });

  final String name;
  final String description;
  final List<MenuIngredient> ingredients;
  final List<String> steps;

  factory MealMenu.fromJson(Map<String, dynamic> json) => MealMenu(
        name: json['name'] as String,
        description: (json['description'] as String?) ?? '',
        ingredients: [
          for (final i in json['ingredients'] as List)
            MenuIngredient.fromJson(Map<String, dynamic>.from(i as Map)),
        ],
        steps: [for (final s in (json['steps'] as List? ?? const [])) s as String],
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'description': description,
        'ingredients': [for (final i in ingredients) i.toJson()],
        'steps': steps,
      };
}

/// 제철 재료로 "재료 + 그램"이 들어간 메뉴를 LLM에게 받기
///
/// 실제 호출은 Supabase Edge Function(`supabase/functions/meal-plan`)이 서버에서 함.
/// 영양 계산·그램 조정은 이 파일이 아니라 다음 단계(영양 계산 코드)에서 함.
class MealPlanner {
  MealPlanner({FunctionsClient? functions}) : _functions = functions;

  static const functionName = 'meal-plan';

  final FunctionsClient? _functions;

  FunctionsClient? get _client =>
      _functions ??
      (SupabaseService.isInitialized ? SupabaseService.client.functions : null);

  /// 메뉴 후보 [count]개 받기 (1~3)
  /// [pantry]: 집에 있는 재료와 양. 예) [MenuIngredient(name: '두부', grams: 200)]
  Future<List<MealMenu>> propose({
    required int month,
    required List<String> foods,
    List<MenuIngredient> pantry = const [],
    int count = 3,
  }) {
    return _invoke({
      'month': month,
      'foods': foods.toSet().take(40).toList(),
      'pantry': [for (final p in pantry) p.toJson()],
      'count': count,
    });
  }

  /// 영양 계산 결과를 알려 주고 메뉴를 고쳐 달라고 하기
  /// [feedback] 예) "단백질이 15g 부족하고 나트륨이 600mg 많아요."
  Future<MealMenu> revise({
    required int month,
    required List<String> foods,
    required MealMenu menu,
    required String feedback,
  }) async {
    final menus = await _invoke({
      'month': month,
      'foods': foods.toSet().take(40).toList(),
      'revise': {'menu': menu.toJson(), 'feedback': feedback},
    });
    return menus.first;
  }

  Future<List<MealMenu>> _invoke(Map<String, dynamic> body) async {
    final client = _client;
    if (client == null) {
      throw const AiChefException('식단 추천을 쓰려면 env.json에 Supabase 설정이 필요해요.');
    }

    final FunctionResponse response;
    try {
      response = await client
          .invoke(functionName, body: body)
          // 서버가 최대 60초까지 LLM을 기다리니까 그보다 조금 넉넉하게
          .timeout(const Duration(seconds: 75));
    } on TimeoutException {
      throw const AiChefException('응답이 너무 늦어요. 잠시 후 다시 시도해 주세요.');
    } on FunctionsFetchException {
      throw const AiChefException('인터넷 연결을 확인해 주세요.');
    } on FunctionException catch (error) {
      throw AiChefException(_describe(error));
    }

    final data = response.data;
    final list = data is Map ? data['menus'] : null;
    if (list is! List || list.isEmpty) {
      throw const AiChefException('메뉴를 받지 못했어요. 다시 시도해 주세요.');
    }
    try {
      return [for (final m in list) MealMenu.fromJson(Map<String, dynamic>.from(m as Map))];
    } catch (_) {
      throw const AiChefException('메뉴 형식이 이상해요. 다시 시도해 주세요.');
    }
  }

  static String _describe(FunctionException error) {
    final details = error.details;
    final code = details is Map ? details['error'] : null;
    return switch ((error.status, code)) {
      (429, _) => '요청이 많아요. 잠시 후 다시 시도해 주세요.',
      (504, _) => '응답이 너무 늦어요. 잠시 후 다시 시도해 주세요.',
      (404, _) => '식단 서버가 아직 준비되지 않았어요. (meal-plan 함수 배포 필요)',
      (_, 'not_configured') => 'AI 서버에 NVIDIA API 키가 설정되지 않았어요.',
      (_, 'invalid_json') => 'AI가 메뉴를 형식에 맞게 만들지 못했어요. 다시 시도해 주세요.',
      _ => '메뉴를 받지 못했어요. (${error.status})',
    };
  }
}
