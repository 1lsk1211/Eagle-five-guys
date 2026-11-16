import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:seasonal_table_seasonal_food/models/food_spot.dart';
import 'package:seasonal_table_seasonal_food/screens/home_screen.dart';

FoodSpot spot(int id) => FoodSpot(
  id: id,
  name: '음식$id',
  category: '채소',
  emoji: '🥬',
  description: '',
  region: '청송',
  province: '경북',
  latitude: 36.43,
  longitude: 129.05,
  months: const [11],
);

void main() {
  final spots = [for (var i = 1; i <= 20; i++) spot(i)];

  test('개수 제한보다 많을 때만 섞고, 같은 값이면 같은 순서', () {
    expect(shuffledIfOver(spots.take(3).toList(), 3, 7), spots.take(3));
    final a = shuffledIfOver(spots, 8, 7);
    final b = shuffledIfOver(spots, 8, 7);
    expect(a, b);
    expect(a.toSet(), spots.toSet());
    expect(a, isNot(spots));
  });

  testWidgets('오늘의 제철은 8개만 보이고 전체 보기로 캘린더에 감', (tester) async {
    var openedCalendar = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeScreen(
            selectedDate: DateTime(2026, 11, 16),
            onDateChanged: (_) {},
            seasonalSpots: spots,
            onShowDetails: (_) {},
            onOpenCalendar: () => openedCalendar = true,
            onAskChef: (_) {},
            shuffleSeed: 7,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('오늘의 제철'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(
      tester.element(find.text('오늘의 제철')),
      alignment: 0.2,
    );
    await tester.pumpAndSettle();

    // 가로 목록을 끝까지 밀면 "전체 보기" 칸이 나옴
    final seeAll = find.byKey(const ValueKey('season-see-all'));
    final row = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
    );
    await tester.scrollUntilVisible(seeAll, 200, scrollable: row.last);
    expect(find.text('20개'), findsOneWidget);

    await tester.tap(seeAll);
    expect(openedCalendar, isTrue);
  });
}
