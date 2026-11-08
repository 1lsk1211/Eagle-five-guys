import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:seasonal_table_seasonal_food/data/account.dart';
import 'package:seasonal_table_seasonal_food/kakao_config.dart';
import 'package:seasonal_table_seasonal_food/main.dart';
import 'package:seasonal_table_seasonal_food/screens/login_screen.dart';
import 'package:seasonal_table_seasonal_food/theme.dart';

/// Flutter 기본 접근성 가이드라인 검사.
///
/// - 누르는 요소는 Android 48×48, iOS 44×44 이상
/// - 누르는 요소에는 스크린리더가 읽을 이름이 있음
/// - 글자 대비 4.5:1(큰 글자 3:1) 이상 ([contrast]가 true일 때)
///
/// 탭 화면은 메뉴 바가 콘텐츠 위에 떠 있어서, 화면 픽셀로 대비를 재는
/// textContrastGuideline이 "바 뒤에 깔린 글자"를 바 색과 비교해 잘못 실패합니다.
/// 그래서 탭 화면의 글자 대비는 아래 팔레트 대비 테스트로 확인합니다.
Future<void> expectAccessible(
  WidgetTester tester, {
  bool contrast = true,
}) async {
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  if (contrast) {
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  }
}

/// WCAG 대비(밝은 색 + 0.05) / (어두운 색 + 0.05).
double contrastOf(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  setUp(() => KakaoConfig.useLiveMap = false);

  final fixedDate = DateTime(2026, 10, 3);

  for (final tab in ['홈', '캘린더', '지도', 'MY']) {
    testWidgets('$tab 탭이 접근성 가이드라인을 지킴', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(SeasonalTableApp(initialDate: fixedDate));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('nav-$tab')));
      await tester.pumpAndSettle();

      await expectAccessible(tester, contrast: false);
      handle.dispose();
    });
  }

  for (final dark in [false, true]) {
    final mode = dark ? '다크' : '라이트';
    final p = AppColors.paletteFor(dark: dark);

    test('$mode 팔레트의 글자색은 쓰이는 바탕에서 4.5:1 이상', () {
      final pairs = <(String, Color, Color)>[
        ('제목 / 카드', p.textStrong, p.card),
        ('본문 / 카드', p.textBody, p.card),
        ('설명 / 카드', p.textMuted, p.card),
        ('설명 / 옅은 면', p.textMuted, p.surfaceSoft),
        ('설명 / 바탕', p.textMuted, p.background),
        ('옅은 글자 / 카드', p.textSubtle, p.card),
        ('옅은 글자 / 옅은 면', p.textSubtle, p.surfaceSoft),
        ('옅은 글자 / 바탕', p.textSubtle, p.background),
        ('주색 글자 / 카드', p.primary, p.card),
        ('주색 글자 / 옅은 면', p.primary, p.surfaceSoft),
        ('주색 글자 / 바탕', p.primary, p.background),
        ('주색 위 글자 (메뉴 바·버튼)', p.onPrimary, p.primary),
        ('흰 글자 / 어두운 카드', Colors.white, p.ink),
        ('진한 주색 / 연살구 배지', p.primaryDeep, p.accentSoft),
        ('바다색 / 연하늘 타일', p.sea, p.seaSoft),
        ('바다색 / 카드', p.sea, p.card),
        ('일요일 / 카드', p.sunday, p.card),
        ('토요일 / 카드', p.saturday, p.card),
        ('연결됨 / 카드', p.success, p.card),
        ('지난달 비교 배지', p.successDeep, p.successSoft),
      ];
      for (final (name, text, background) in pairs) {
        expect(
          contrastOf(text, background),
          greaterThanOrEqualTo(4.5),
          reason: '$mode: $name',
        );
      }
    });

    test('$mode 팔레트에서 글자가 아닌 UI 요소는 카드 위 3:1 이상', () {
      expect(contrastOf(p.inactive, p.card), greaterThanOrEqualTo(3));
      expect(contrastOf(p.borderStrong, p.card), greaterThanOrEqualTo(3));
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
      // 상단 날짜 글자와 주간 캘린더 칸이 같은 이름이라, 버튼인 칸만 봅니다.
      tester.getSemantics(
        find
            .byWidgetPredicate(
              (w) =>
                  w is Semantics &&
                  w.properties.button == true &&
                  w.properties.label == '10월 3일 토요일',
            )
            .first,
      ),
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
