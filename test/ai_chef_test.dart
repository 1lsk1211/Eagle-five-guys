import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:seasonal_table_seasonal_food/data/ai_chef.dart';
import 'package:seasonal_table_seasonal_food/kakao_config.dart';
import 'package:seasonal_table_seasonal_food/main.dart';

void main() {
  const question = ChatTurn(text: '가을 보양식 추천', fromUser: true);

  http.Response jsonResponse(Object body, int status) => http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  FunctionsClient functionsWith(MockClientHandler handler) {
    final functions = FunctionsClient(
      'https://example.supabase.co/functions/v1',
      const {},
      httpClient: MockClient(handler),
    );
    addTearDown(functions.dispose);
    return functions;
  }

  test('sends the month, seasonal foods and question to ai-chef', () async {
    late http.Request request;
    final chef = AiChef(
      functions: functionsWith((req) async {
        request = req;
        return jsonResponse({'reply': '  전어 구이를 추천해요.  '}, 200);
      }),
    );

    final answer = await chef.ask(
      [question],
      month: 10,
      foods: ['사과', '전어', '사과'],
    );

    expect(answer, '전어 구이를 추천해요.');
    expect(request.url.path, endsWith('/ai-chef'));
    final sent = jsonDecode(request.body) as Map<String, dynamic>;
    expect(sent['month'], 10);
    expect(sent['foods'], ['사과', '전어']);
    expect(sent['history'], [
      {'text': '가을 보양식 추천', 'fromUser': true},
    ]);
  });

  test('turns function errors into Korean messages', () async {
    Future<String> askWith(int status, [Object body = const {}]) => AiChef(
      functions: functionsWith((_) async => jsonResponse(body, status)),
    ).ask([question], month: 10, foods: const []);

    await expectLater(
      askWith(429, {'error': 'rate_limited'}),
      throwsA(
        isA<AiChefException>().having(
          (e) => e.message,
          'message',
          contains('요청이 많아요'),
        ),
      ),
    );
    await expectLater(
      AiChef(
        functions: functionsWith(
          (_) async => throw http.ClientException('offline'),
        ),
      ).ask([question], month: 10, foods: const []),
      throwsA(
        isA<AiChefException>().having(
          (e) => e.message,
          'message',
          contains('인터넷'),
        ),
      ),
    );
    await expectLater(
      askWith(500, {'error': 'not_configured'}),
      throwsA(
        isA<AiChefException>().having(
          (e) => e.message,
          'message',
          contains('키가 설정되지'),
        ),
      ),
    );
  });

  testWidgets('home AI chef explains missing Supabase settings', (
    tester,
  ) async {
    KakaoConfig.useLiveMap = false;
    await tester.pumpWidget(
      SeasonalTableApp(initialDate: DateTime(2026, 10, 3)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-홈')));
    await tester.pumpAndSettle();

    // AI 카드는 식단 카드 아래라, 메뉴 바에 안 가리게 위로 옮긴 뒤 씀
    await Scrollable.ensureVisible(
      tester.element(find.byTooltip('보내기')),
      alignment: 0.3,
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '가을 보양식 추천');
    await tester.tap(find.byTooltip('보내기'));
    await tester.pumpAndSettle();

    expect(find.text('AI 제철 셰프'), findsOneWidget);
    expect(find.text('가을 보양식 추천'), findsOneWidget);
    expect(find.textContaining('Supabase 설정'), findsOneWidget);
  });
}
