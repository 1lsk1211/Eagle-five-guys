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

  testWidgets('이달에 끝나는 음식은 3개만 보이고 더 보기로 펼침', (tester) async {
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

    final more = find.byKey(const ValueKey('ending-more'));
    await tester.scrollUntilVisible(
      more,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('17개 더 보기'), findsOneWidget);
    expect(find.text('이달까지'), findsNWidgets(3));

    await Scrollable.ensureVisible(tester.element(more), alignment: 0.3);
    await tester.pumpAndSettle();
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.text('접기', skipOffstage: false), findsOneWidget);

    expect(openedCalendar, isFalse);
  });
}
