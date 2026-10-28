import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:seasonal_table_seasonal_food/data/local_foods.dart';
import 'package:seasonal_table_seasonal_food/kakao_config.dart';
import 'package:seasonal_table_seasonal_food/main.dart';
import 'package:seasonal_table_seasonal_food/models/food_spot.dart';

void main() {
  setUp(() => KakaoConfig.useLiveMap = false);

  // 2026-10-03(토) 기준. 그 주는 9/27(일) ~ 10/3(토).
  final fixedDate = DateTime(2026, 10, 3);

  testWidgets('map shows foods in season for the selected date', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(SeasonalTableApp(initialDate: fixedDate));
    await tester.pumpAndSettle();

    expect(find.text('제철밥상'), findsOneWidget);
    expect(find.text('2026년 10월'), findsOneWidget);
    // 10월 제철 중 첫 번째 데이터
    expect(find.text('평창 송어'), findsOneWidget);
    expect(find.text('고랭지 배추'), findsNothing);

    // 9월로 이동하면 9월 제철인 고랭지 배추가 지도에 나타남
    await tester.tap(find.text('28'));
    await tester.pumpAndSettle();
    expect(find.text('2026년 9월'), findsOneWidget);
    expect(find.text('태백 고랭지 배추'), findsOneWidget);

    // 카테고리 필터가 간이 지도에도 적용됨
    await tester.tap(find.text('과일'));
    await tester.pumpAndSettle();
    expect(find.text('괴산 대추'), findsOneWidget);
    expect(find.text('고랭지 배추'), findsNothing);
  });

  testWidgets('calendar moves months and lists seasonal foods', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(SeasonalTableApp(initialDate: fixedDate));
    await tester.pumpAndSettle();

    await tester.tap(find.text('캘린더'));
    await tester.pumpAndSettle();
    expect(find.text('제철 캘린더'), findsOneWidget);
    expect(find.text('2026년 10월'), findsOneWidget);

    await tester.tap(find.byTooltip('다음 달'));
    await tester.pumpAndSettle();
    expect(find.text('2026년 11월'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('감귤'),
      find.byType(ListView),
      const Offset(0, -200),
    );
    expect(find.text('감귤'), findsOneWidget);
  });

  testWidgets('calendar filters seasonal foods by category', (
    WidgetTester tester,
  ) async {
    final october = filterSpots(localFoodSpots, month: 10);
    final fruits = october.where((s) => s.category == '과일').toList();
    final others = october.where((s) => s.category != '과일').toList();

    await tester.pumpWidget(SeasonalTableApp(initialDate: fixedDate));
    await tester.pumpAndSettle();
    await tester.tap(find.text('캘린더'));
    await tester.pumpAndSettle();

    final list = find.byType(ListView);
    await tester.dragUntilVisible(
      find.text('과일 ${fruits.length}'),
      list,
      const Offset(0, -200),
    );
    expect(find.text('전체 ${october.length}'), findsOneWidget);
    // 전체에서는 카테고리 소제목으로 묶어 보여줍니다.
    expect(find.text('🍎 과일 ${fruits.length}'), findsOneWidget);

    await tester.tap(find.text('과일 ${fruits.length}'));
    await tester.pumpAndSettle();
    for (final spot in fruits) {
      expect(find.text(spot.name), findsOneWidget);
    }
    for (final spot in others) {
      expect(find.text(spot.name), findsNothing);
    }
    expect(find.text('🍎 과일 ${fruits.length}'), findsNothing);
  });

  testWidgets('MY shows data source status', (WidgetTester tester) async {
    await tester.pumpWidget(SeasonalTableApp(initialDate: fixedDate));
    await tester.pumpAndSettle();

    await tester.tap(find.text('MY'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Supabase'), findsWidgets);
    expect(find.textContaining('앱 기본 데이터'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_outlined), findsOneWidget);
  });

  testWidgets('MY explains that login needs Supabase', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(SeasonalTableApp(initialDate: fixedDate));
    await tester.pumpAndSettle();

    await tester.tap(find.text('MY'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await tester.pump();
    expect(find.text('로그인하려면 Supabase 설정이 필요해요.'), findsOneWidget);
  });

  testWidgets('home shows the week first and opens the new detail sheet', (
    WidgetTester tester,
  ) async {
    final first = filterSpots(localFoodSpots, month: 10).first;

    await tester.pumpWidget(SeasonalTableApp(initialDate: fixedDate));
    await tester.pumpAndSettle();
    await tester.tap(find.text('홈'));
    await tester.pumpAndSettle();

    expect(find.text('오늘의 제철'), findsOneWidget);
    expect(find.text('이달에 끝나요'), findsOneWidget);
    // 레시피 영역은 없어졌어요.
    expect(find.textContaining('레시피'), findsNothing);
    // 주간 캘린더가 AI 도우미보다 위에 있어요.
    expect(
      tester.getTopLeft(find.text('2026년 10월')).dy,
      lessThan(tester.getTopLeft(find.text('AI 제철 도우미')).dy),
    );

    await tester.ensureVisible(find.text(first.groupName).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(first.groupName).first);
    await tester.pumpAndSettle();
    expect(find.text('제철 시기'), findsOneWidget);
    expect(find.text(first.regionalName), findsWidgets);
    expect(find.byTooltip('관심 식재료에 추가'), findsOneWidget);
  });
}
