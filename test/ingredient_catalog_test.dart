import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:seasonal_table_seasonal_food/data/body_profile_store.dart';
import 'package:seasonal_table_seasonal_food/data/feedback_uploader.dart';
import 'package:seasonal_table_seasonal_food/data/meal_plan_api.dart';
import 'package:seasonal_table_seasonal_food/data/meal_plan_cache.dart';
import 'package:seasonal_table_seasonal_food/data/taste_model.dart';
import 'package:seasonal_table_seasonal_food/models/food_spot.dart';
import 'package:seasonal_table_seasonal_food/models/ingredient_option.dart';
import 'package:seasonal_table_seasonal_food/screens/meal_input_screen.dart';
import 'package:seasonal_table_seasonal_food/screens/meal_result_screen.dart';

FoodSpot spot(
  String name,
  List<int> months, {
  int id = 1,
  String category = '채소',
  List<int>? availableMonths,
}) => FoodSpot(
  id: id,
  name: name,
  category: category,
  emoji: '🥬',
  description: '',
  region: '청송',
  province: '경북',
  latitude: 36.43,
  longitude: 129.05,
  months: months,
  availableMonths: availableMonths,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final spots = [
    spot('토마토', [7], id: 1),
    spot('딸기', [12], id: 2, category: '과일'),
    spot('시금치', [12], id: 3, availableMonths: [10, 11, 12]),
    spot('감귤', [11], id: 4, category: '과일'),
  ];

  test('전체 재료를 제철 → 나오는 철 → 나머지 순으로 나눔', () {
    final catalog = buildIngredientCatalog(spots, month: 11);
    expect([for (final o in catalog) o.name], ['감귤', '시금치', '딸기', '토마토']);
    expect([for (final o in catalog) o.badge], [
      '지금 제철',
      '나오는 철',
      '12월부터',
      '제철 아님',
    ]);
  });

  testWidgets('전체 재료에서 고른 재료가 입력 화면에 담김', (tester) async {
    final services = MealPlanServices(
      api: const DemoMealPlanApi(delay: Duration.zero),
      cache: MealPlanCache(),
      taste: TasteModel(),
      feedback: FeedbackUploader(),
      bodyProfile: BodyProfileStore(),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: MealInputScreen(
          services: services,
          month: 11,
          seasonalNames: const ['감귤'],
          knownNames: const ['감귤', '시금치'],
          catalog: buildIngredientCatalog(spots, month: 11),
          now: DateTime(2026, 11, 16, 12),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final open = find.byKey(const ValueKey('open-catalog'));
    await tester.scrollUntilVisible(
      open,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(tester.element(open), alignment: 0.3);
    await tester.pumpAndSettle();
    await tester.tap(open);
    await tester.pumpAndSettle();

    expect(find.text('전체 재료'), findsOneWidget);
    expect(find.text('나오는 철'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('catalog-시금치')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('catalog-done')));
    await tester.pumpAndSettle();

    expect(find.text('고른 다른 재료 (누르면 빠져요)'), findsOneWidget);
    expect(find.text('시금치'), findsOneWidget);
  });
}
