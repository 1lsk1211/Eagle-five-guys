import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:seasonal_table_seasonal_food/data/local_foods.dart';
import 'package:seasonal_table_seasonal_food/data/saved_foods.dart';
import 'package:seasonal_table_seasonal_food/kakao_config.dart';
import 'package:seasonal_table_seasonal_food/main.dart';

void main() {
  setUp(() {
    KakaoConfig.useLiveMap = false;
    SharedPreferences.setMockInitialValues({});
  });

  final first = localFoodSpots[0];
  final second = localFoodSpots[1];

  test('toggle saves and survives reloading', () async {
    final saved = SavedFoods();
    await saved.load();
    await saved.toggle(first);
    await saved.toggle(second);
    expect(saved.isSaved(first), isTrue);

    final reloaded = SavedFoods();
    await reloaded.load();
    // 최근에 저장한 음식이 먼저
    expect(reloaded.savedIn(localFoodSpots), [second, first]);

    await reloaded.toggle(second);
    expect(reloaded.isSaved(second), isFalse);
    expect(reloaded.savedIn(localFoodSpots), [first]);
  });

  test('saved foods match by name and region, not id', () async {
    final saved = SavedFoods();
    await saved.load();
    await saved.toggle(first);
    expect(saved.savedIn([second]), isEmpty);
    expect(saved.count, 1);
  });

  testWidgets('MY opens the saved foods list', (tester) async {
    SharedPreferences.setMockInitialValues({
      'saved_foods': [SavedFoods.keyOf(first)],
    });
    await tester.pumpWidget(
      SeasonalTableApp(initialDate: DateTime(2026, 10, 3)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('nav-MY')));
    await tester.pumpAndSettle();

    // 메뉴 카드는 아래쪽이라 떠 있는 메뉴 바에 안 가리게 화면 위쪽으로 옮긴 뒤 누름
    final savedMenu = find.text('저장한 제철 음식');
    await tester.scrollUntilVisible(
      savedMenu,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(tester.element(savedMenu), alignment: 0.3);
    await tester.pumpAndSettle();
    await tester.tap(savedMenu);
    await tester.pumpAndSettle();
    expect(find.text('${first.region} ${first.name}'), findsOneWidget);

    await tester.tap(find.byTooltip('저장 취소'));
    await tester.pumpAndSettle();
    expect(find.textContaining('아직 저장한 음식이 없어요'), findsOneWidget);
  });
}
