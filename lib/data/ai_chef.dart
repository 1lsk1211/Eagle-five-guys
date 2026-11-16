import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../supabase_service.dart';

/// 대화 한 마디. [fromUser]가 false면 AI 답
class ChatTurn {
  const ChatTurn({required this.text, required this.fromUser});

  final String text;
  final bool fromUser;
}

/// 화면에 그대로 보여줄 문구를 담은 오류
class AiChefException implements Exception {
  const AiChefException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 제철 식재료로 메뉴 추천받기
///
/// NVIDIA API 키를 앱에 안 넣으려고, 실제 호출은 Supabase Edge Function
/// (`supabase/functions/ai-chef`)이 서버에서 함
class AiChef {
  /// [functions]를 안 주면 앱의 Supabase client 사용 (테스트에서 바꿔 끼움)
  AiChef({this._functions});

  static const functionName = 'ai-chef';

  /// 토큰 아끼려고 보내는 식재료·대화 수 제한 (서버에서도 한 번 더 제한)
  static const _maxFoods = 40;
  static const _maxTurns = 6;

  /// 응답이 늦으면 오류를 보여주지 않고 조용히 다시 물어보는 횟수 (처음 포함)
  static const _maxAttempts = 3;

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
      throw const AiChefException('AI 셰프를 쓰려면 env.json에 Supabase 설정이 필요해요.');
    }

    final recent = history.length > _maxTurns
        ? history.sublist(history.length - _maxTurns)
        : history;

    final body = {
      'month': month,
      'foods': foods.toSet().take(_maxFoods).toList(),
      'history': [
        for (final turn in recent)
          {'text': turn.text, 'fromUser': turn.fromUser},
      ],
    };

    // 늦기만 한 거면(시간 초과) 화면에는 계속 "답하는 중"으로 두고 다시 물어봄.
    // 끝까지 안 오면 그때 안내
    FunctionResponse? response;
    for (var attempt = 1; response == null; attempt++) {
      final last = attempt >= _maxAttempts;
      try {
        response = await client
            .invoke(functionName, body: body)
            .timeout(const Duration(seconds: 65));
      } on TimeoutException {
        if (last) {
          throw const AiChefException('응답이 너무 늦어요. 잠시 후 다시 시도해 주세요.');
        }
      } on FunctionsFetchException {
        // 응답 받기 전에 실패 (네트워크 끊김 등)
        throw const AiChefException('인터넷 연결을 확인해 주세요.');
      } on FunctionException catch (error) {
        // 504 = 서버에서 AI 답을 기다리다 시간 초과
        if (error.status != 504 || last) {
          throw AiChefException(_describe(error));
        }
      }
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
