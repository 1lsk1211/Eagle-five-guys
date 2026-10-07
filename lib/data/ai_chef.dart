import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../ai_config.dart';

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

/// NVIDIA Build API(OpenAI 호환)로 제철 식재료 기반 메뉴를 추천받습니다.
class AiChef {
  AiChef({
    http.Client? client,
    this._apiKey = AiConfig.apiKey,
    this._model = AiConfig.model,
  }) : _client = client ?? http.Client();

  static final _endpoint = Uri.parse(
    'https://integrate.api.nvidia.com/v1/chat/completions',
  );

  /// 토큰을 아끼려고 보내는 제철 식재료와 대화 기록의 수를 제한합니다.
  static const _maxFoods = 40;
  static const _maxTurns = 6;

  final http.Client _client;
  final String _apiKey;
  final String _model;

  Future<String> ask(
    List<ChatTurn> history, {
    required int month,
    required List<String> foods,
  }) async {
    if (_apiKey.isEmpty) {
      throw const AiChefException('env.json에 NVIDIA_API_KEY를 넣어 주세요.');
    }

    final foodList = foods.toSet().take(_maxFoods).join(', ');
    final recent = history.length > _maxTurns
        ? history.sublist(history.length - _maxTurns)
        : history;
    final body = {
      'model': _model,
      'max_tokens': 700,
      'temperature': 0.6,
      'messages': [
        {
          'role': 'system',
          'content':
              '당신은 제철밥상 앱의 요리 도우미예요. '
              '$month월 제철 식재료: $foodList. '
              '이 재료를 우선 활용해 메뉴 2~3개와 간단한 조리 순서를 알려 주세요. '
              '한국어로, 마크다운 기호(#, *, |) 없이 짧은 줄로 답하세요.',
        },
        for (final turn in recent)
          {
            'role': turn.fromUser ? 'user' : 'assistant',
            'content': turn.text,
          },
      ],
    };

    final http.Response response;
    try {
      response = await _client
          .post(
            _endpoint,
            headers: {
              'Authorization': 'Bearer $_apiKey',
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw const AiChefException('응답이 너무 늦어요. 잠시 후 다시 시도해 주세요.');
    } on http.ClientException {
      // 네트워크 오류(SocketException 등)는 ClientException으로 감싸져 옵니다.
      throw const AiChefException('인터넷 연결을 확인해 주세요.');
    }

    switch (response.statusCode) {
      case 200:
        break;
      case 401 || 403:
        throw const AiChefException('NVIDIA API 키가 올바르지 않아요.');
      case 429:
        throw const AiChefException('요청이 많아요. 잠시 후 다시 시도해 주세요.');
      default:
        throw AiChefException('AI 응답을 받지 못했어요. (${response.statusCode})');
    }

    final json = jsonDecode(utf8.decode(response.bodyBytes));
    final content = (json['choices'] as List?)?.firstOrNull?['message']?['content'];
    if (content is! String || content.trim().isEmpty) {
      throw const AiChefException('AI가 빈 답을 보냈어요. 다시 시도해 주세요.');
    }
    return content.trim();
  }
}
