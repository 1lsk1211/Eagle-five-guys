import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:seasonal_table_seasonal_food/kakao_config.dart';
import 'package:seasonal_table_seasonal_food/main.dart';

void main() {
  setUp(() => KakaoConfig.useLiveMap = false);

  testWidgets('seasonal map shows the map experience', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SeasonalTableApp());

    expect(find.text('제철밥상'), findsOneWidget);
    expect(find.text('여수 고등어'), findsOneWidget);
    expect(find.text('2025년 9월'), findsOneWidget);

    await tester.tap(find.text('16'));
    await tester.pump();
    expect(find.text('16'), findsOneWidget);

    await tester.tap(find.text('캘린더'));
    await tester.pump();
    expect(find.text('제철 캘린더'), findsOneWidget);
    expect(find.text('2025년 9월'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.chevron_right_rounded).first);
    await tester.pump();
    expect(find.text('2025년 10월'), findsOneWidget);
  });
}
