import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:seasonal_table_seasonal_food/kakao_config.dart';
import 'package:seasonal_table_seasonal_food/main.dart';
import 'package:seasonal_table_seasonal_food/screens/privacy_screen.dart';

void main() {
  setUp(() {
    KakaoConfig.useLiveMap = false;
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('MY에서 개인정보 처리방침을 열 수 있음', (tester) async {
    await tester.pumpWidget(
      SeasonalTableApp(initialDate: DateTime(2026, 10, 3)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-MY')));
    await tester.pumpAndSettle();

    final row = find.text('개인정보 처리방침');
    await tester.scrollUntilVisible(
      row,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(tester.element(row), alignment: 0.3);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(find.byType(PrivacyScreen), findsOneWidget);
    expect(find.text('1. 모으는 정보와 쓰는 곳'), findsOneWidget);
  });

  testWidgets('로그인 안 했으면 회원 탈퇴 버튼이 없음', (tester) async {
    await tester.pumpWidget(
      SeasonalTableApp(initialDate: DateTime(2026, 10, 3)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-MY')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('delete-account'), skipOffstage: false),
      findsNothing,
    );
  });
}
