import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seasonal_table_seasonal_food/models/food_spot.dart';
import 'package:seasonal_table_seasonal_food/screens/calendar_screen.dart';

void main() {
  FoodSpot spot(int id, String name, String region, String category) =>
      FoodSpot(
        id: id,
        name: name,
        category: category,
        emoji: '🐙',
        description: '$region $name',
        region: region,
        province: '전남',
        latitude: 34.8 + id / 100,
        longitude: 126.4,
        months: const [10],
      );

  // 낙지가 4개 지역에서 나는 10월
  final spots = [
    spot(1, '낙지', '영암', '수산물'),
    spot(2, '낙지', '장흥', '수산물'),
    spot(3, '낙지 ', '신안', '수산물'), // 데이터에 끝 공백이 섞여 있음
    spot(4, '낙지', '무안', '수산물'),
    spot(5, '전복', '완도', '수산물'),
    spot(6, '고구마', '해남', '채소'),
  ];

  test('groupSpotsByName merges the same food from different regions', () {
    final groups = groupSpotsByName(spots);
    expect([for (final g in groups) g.name], ['낙지', '전복', '고구마']);
    expect(
      [for (final s in groups.first.spots) s.region],
      ['영암', '장흥', '신안', '무안'],
    );
  });

  testWidgets('calendar lists a food once with its regions', (tester) async {
    FoodSpot? shown;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CalendarScreen(
            selectedDate: DateTime(2026, 10, 28),
            today: DateTime(2026, 10, 28),
            onDateChanged: (_) {},
            seasonalSpots: spots,
            onShowDetails: (spot) => shown = spot,
          ),
        ),
      ),
    );

    expect(find.text('10월의 제철 식재료 3가지'), findsOneWidget);
    expect(find.text('수산물 2'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('낙지'),
      200,
      scrollable: find.byType(Scrollable).first, // 화면 전체 목록
    );
    expect(find.text('낙지'), findsOneWidget);
    expect(find.text('영암 · 장흥 · 신안 · 무안'), findsOneWidget);
    expect(find.text('4곳'), findsOneWidget);

    // 낙지를 누르면 지역 목록이 열리고, 지역을 고르면 그 지역 상세를 보여줌
    await tester.tap(find.text('낙지'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('무안'));
    await tester.pumpAndSettle();
    expect(shown?.region, '무안');
  });
}
