import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:seasonal_table_seasonal_food/kakao_config.dart';
import 'package:seasonal_table_seasonal_food/main.dart';
import 'package:seasonal_table_seasonal_food/screens/home_screen.dart';

void main() {
  setUp(() {
    KakaoConfig.useLiveMap = false;
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('보고 있는 홈 탭을 다시 누르면 맨 위로 올라감', (tester) async {
    await tester.pumpWidget(
      SeasonalTableApp(initialDate: DateTime(2026, 10, 3)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-홈')));
    await tester.pumpAndSettle();

    final position = tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(HomeScreen),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;
    position.jumpTo(200);
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(0));

    await tester.tap(find.byKey(const ValueKey('nav-홈')));
    await tester.pumpAndSettle();
    expect(position.pixels, 0);

    // 지도 탭도 다시 눌러서 오류 없이 그대로 있는지
    await tester.tap(find.byKey(const ValueKey('nav-지도')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-지도')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
