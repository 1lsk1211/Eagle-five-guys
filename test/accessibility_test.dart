import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:seasonal_table_seasonal_food/data/account.dart';
import 'package:seasonal_table_seasonal_food/kakao_config.dart';
import 'package:seasonal_table_seasonal_food/main.dart';
import 'package:seasonal_table_seasonal_food/screens/login_screen.dart';

/// Flutter 기본 접근성 가이드라인 검사.
///
/// - 누르는 요소는 Android 48×48, iOS 44×44 이상
/// - 누르는 요소에는 스크린리더가 읽을 이름이 있음
/// - 글자 대비 4.5:1(큰 글자 3:1) 이상
Future<void> expectAccessible(WidgetTester tester) async {
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
}

void main() {
  setUp(() => KakaoConfig.useLiveMap = false);

  final fixedDate = DateTime(2026, 10, 3);

  for (final tab in ['홈', '캘린더', '지도', 'MY']) {
    testWidgets('$tab 탭이 접근성 가이드라인을 지킴', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(SeasonalTableApp(initialDate: fixedDate));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();

      await expectAccessible(tester);
      handle.dispose();
    });
  }

  testWidgets('하단 탭은 선택 상태와 이름을 스크린리더에 알려 줌', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(SeasonalTableApp(initialDate: fixedDate));
    await tester.pumpAndSettle();

    // 시작 탭은 지도
    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp('^지도 탭'))),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    // "MY"는 "내 정보"로 읽힘
    expect(find.bySemanticsLabel(RegExp('^내 정보 탭')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('지도 날짜 칸은 월·일·요일로 읽힘', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(SeasonalTableApp(initialDate: fixedDate));
    await tester.pumpAndSettle();

    expect(
      tester.getSemantics(find.bySemanticsLabel('10월 3일 토요일')),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    handle.dispose();
  });

  testWidgets('지도 대신 목록으로 음식을 고를 수 있음', (tester) async {
    await tester.pumpWidget(SeasonalTableApp(initialDate: fixedDate));
    await tester.pumpAndSettle();

    await tester.tap(find.text('목록'));
    await tester.pumpAndSettle();
    expect(find.textContaining('10월 제철 음식'), findsOneWidget);
  });

  for (final signUp in [false, true]) {
    testWidgets('로그인 화면(${signUp ? '회원가입' : '로그인'})이 가이드라인을 지킴', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final account = Account();
      addTearDown(account.dispose);
      await tester.pumpWidget(MaterialApp(home: LoginScreen(account: account)));
      if (signUp) {
        await tester.tap(find.text('회원가입').first);
        await tester.pumpAndSettle();
      }

      await expectAccessible(tester);
      handle.dispose();
    });
  }
}
