import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seasonal_table_seasonal_food/data/local_foods.dart';
import 'package:seasonal_table_seasonal_food/kakao_config.dart';
import 'package:seasonal_table_seasonal_food/main.dart';
import 'package:seasonal_table_seasonal_food/models/food_spot.dart';

void main() {
  group('searchSpots', () {
    List<String> names(String query, {int month = 10}) => [
      for (final spot in searchSpots(localFoodSpots, query, month: month))
        spot.name,
    ];

    test('matches name, region, province and category', () {
      expect(names('송어'), ['송어']);
      expect(names('완도'), ['전복']);
      expect(names('강원'), containsAll(['송어', '고랭지 배추']));
      expect(names('과일'), containsAll(['대추', '딸기', '참외', '감귤']));
    });

    test('ignores spaces and returns nothing for a blank query', () {
      expect(names('고랭지배추'), ['고랭지 배추']);
      expect(names('   '), isEmpty);
      expect(names('없는음식'), isEmpty);
    });

    test('puts foods in season first', () {
      // 10월 기준 대추는 제철, 딸기·참외는 아님
      expect(names('과일').first, '대추');
      expect(names('과일', month: 2).take(2), ['감귤', '딸기']);
    });
  });

  test('nextSeasonMonth wraps around the year', () {
    final strawberry = localFoodSpots.firstWhere((s) => s.name == '딸기');
    expect(strawberry.nextSeasonMonth(2), 2);
    expect(strawberry.nextSeasonMonth(10), 1);
  });

  testWidgets('picking a search result shows it on the map', (tester) async {
    KakaoConfig.useLiveMap = false;
    await tester.pumpWidget(
      SeasonalTableApp(initialDate: DateTime(2026, 10, 3)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('검색'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '딸기');
    await tester.pumpAndSettle();
    expect(find.text('검색 결과 1개'), findsOneWidget);
    expect(find.text('1월부터'), findsOneWidget);

    // 10월엔 제철이 아니므로 다음 제철인 2027년 1월로 이동
    await tester.tap(find.text('논산 딸기'));
    await tester.pumpAndSettle();
    expect(find.text('2027년 1월'), findsOneWidget);
    expect(find.text('논산 딸기'), findsOneWidget);
  });
}
