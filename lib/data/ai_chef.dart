import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../supabase_service.dart';

/// 대화 한 마디. [fromUser]가 false면 AI의 답입니다.
class ChatTurn {
  const ChatTurn({required this.text, required this.fromUser});

  final String text;
  final bool fromUser;
}

/// 사용자에게 그대로 보여줄 수 있는 문구를 담은 오류.
class AiChefException implements Exception {
  const AiChefException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 제철 식재료 기반 메뉴를 추천받습니다.
///
/// NVIDIA API 키를 앱에 넣지 않으려고, 실제 호출은 Supabase Edge Function
/// (`supabase/functions/ai-chef`)이 서버에서 합니다.
class AiChef {
  /// [functions]를 주지 않으면 앱의 Supabase client를 씁니다(테스트에서 바꿔 끼움).
  AiChef({FunctionsClient? functions}) : _functions = functions;

  static const functionName = 'ai-chef';

  /// 토큰을 아끼려고 보내는 제철 식재료와 대화 기록의 수를 제한합니다.
  /// 서버(Edge Function)에서도 같은 제한을 한 번 더 겁니다.
  static const _maxFoods = 40;
  static const _maxTurns = 6;

  final FunctionsClient? _functions;

  FunctionsClient? get _client =>
      _functions ??
      (SupabaseService.isInitialized ? SupabaseService.client.functions : null);

  Future<String> ask(
    List<ChatTurn> history, {
    required int month,
    required List<String> foods,
  }) async {
    final client = _client;
    if (client == null) {
      throw const AiChefException(
        'AI 셰프를 쓰려면 env.json에 Supabase 설정이 필요해요.',
      );
    }

    final recent = history.length > _maxTurns
        ? history.sublist(history.length - _maxTurns)
        : history;

    final FunctionResponse response;
    try {
      response = await client
          .invoke(
            functionName,
            body: {
              'month': month,
              'foods': foods.toSet().take(_maxFoods).toList(),
              'history': [
                for (final turn in recent)
                  {'text': turn.text, 'fromUser': turn.fromUser},
              ],
            },
          )
          .timeout(const Duration(seconds: 65));
    } on TimeoutException {
      throw const AiChefException('응답이 너무 늦어요. 잠시 후 다시 시도해 주세요.');
    } on FunctionsFetchException {
      // 응답을 받기 전에 실패(네트워크 끊김 등)
      throw const AiChefException('인터넷 연결을 확인해 주세요.');
    } on FunctionException catch (error) {
      throw AiChefException(_describe(error));
    }

    final data = response.data;
    final reply = data is Map ? data['reply'] : null;
    if (reply is! String || reply.trim().isEmpty) {
      throw const AiChefException('AI가 빈 답을 보냈어요. 다시 시도해 주세요.');
    }
    return reply.trim();
  }

  static String _describe(FunctionException error) {
    final details = error.details;
    final code = details is Map ? details['error'] : null;
    return switch ((error.status, code)) {
      (429, _) => '요청이 많아요. 잠시 후 다시 시도해 주세요.',
      (504, _) => '응답이 너무 늦어요. 잠시 후 다시 시도해 주세요.',
      (404, _) => 'AI 서버가 아직 준비되지 않았어요. (ai-chef 함수 배포 필요)',
      (_, 'not_configured') => 'AI 서버에 NVIDIA API 키가 설정되지 않았어요.',
      _ => 'AI 응답을 받지 못했어요. (${error.status})',
    };
  }
}
