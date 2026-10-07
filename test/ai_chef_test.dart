import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:seasonal_table_seasonal_food/data/ai_chef.dart';
import 'package:seasonal_table_seasonal_food/kakao_config.dart';
import 'package:seasonal_table_seasonal_food/main.dart';

void main() {
  const question = ChatTurn(text: '가을 보양식 추천', fromUser: true);

  http.Response reply(String content) => http.Response.bytes(
    utf8.encode(
      jsonEncode({
        'choices': [
          {
            'message': {'role': 'assistant', 'content': content},
          },
        ],
      }),
    ),
    200,
  );

  test('sends the month, seasonal foods and question', () async {
    late Map<String, dynamic> sent;
    late http.Request request;
    final chef = AiChef(
      apiKey: 'nvapi-test',
      model: 'test/model',
      client: MockClient((req) async {
        request = req;
        sent = jsonDecode(req.body) as Map<String, dynamic>;
        return reply('  전어 구이를 추천해요.  ');
      }),
    );

    final answer = await chef.ask(
      [question],
      month: 10,
      foods: ['사과', '전어', '사과'],
    );

    expect(answer, '전어 구이를 추천해요.');
    expect(request.headers['Authorization'], 'Bearer nvapi-test');
    expect(sent['model'], 'test/model');
    final messages = sent['messages'] as List;
    final system = messages.first['content'] as String;
    expect(system, contains('10월 제철 식재료: 사과, 전어.'));
    expect(messages.last, {'role': 'user', 'content': '가을 보양식 추천'});
  });

  test('turns API errors into Korean messages', () async {
    Future<String> askWith(int status) => AiChef(
      apiKey: 'nvapi-test',
      client: MockClient((_) async => http.Response('', status)),
    ).ask([question], month: 10, foods: const []);

    await expectLater(
      askWith(401),
      throwsA(
        isA<AiChefException>().having(
          (e) => e.message,
          'message',
          contains('키'),
        ),
      ),
    );
    await expectLater(
      askWith(429),
      throwsA(
        isA<AiChefException>().having(
          (e) => e.message,
          'message',
          contains('요청이 많아요'),
        ),
      ),
    );
  });

  testWidgets('home AI chef explains a missing API key', (tester) async {
    KakaoConfig.useLiveMap = false;
    await tester.pumpWidget(
      SeasonalTableApp(initialDate: DateTime(2026, 10, 3)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('홈'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '가을 보양식 추천');
    await tester.tap(find.byTooltip('보내기'));
    await tester.pumpAndSettle();

    expect(find.text('AI 제철 셰프'), findsOneWidget);
    expect(find.text('가을 보양식 추천'), findsOneWidget);
    expect(find.textContaining('NVIDIA_API_KEY'), findsOneWidget);
  });
}
