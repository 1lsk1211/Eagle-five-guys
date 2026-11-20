import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:seasonal_table_seasonal_food/data/local_foods.dart';
import 'package:seasonal_table_seasonal_food/kakao_config.dart';
import 'package:seasonal_table_seasonal_food/main.dart';
import 'package:seasonal_table_seasonal_food/models/food_spot.dart';
import 'package:seasonal_table_seasonal_food/screens/calendar_screen.dart';
import 'package:seasonal_table_seasonal_food/theme.dart';
import 'package:seasonal_table_seasonal_food/theme_mode.dart';
import 'package:seasonal_table_seasonal_food/widgets/common.dart';

void main() {
  setUp(() => KakaoConfig.useLiveMap = false);

  // 2026-10-03(토) 기준. 그 주는 9/27(일) ~ 10/3(토).
  final fixedDate = DateTime(2026, 10, 3);

  testWidgets('map shows foods in season for the selected date', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(SeasonalTableApp(initialDate: fixedDate));
    await tester.pumpAndSettle();

    expect(find.text('제철밥상'), findsOneWidget);
    expect(find.text('2026년 10월'), findsOneWidget);
    // 10월 제철이 지도 핀으로 보임. 처음엔 아무것도 안 골라서 아래 카드가 없음
    expect(find.text('송어'), findsOneWidget);
    expect(find.text('고랭지 배추'), findsNothing);
    expect(find.text('평창 송어'), findsNothing);

    // 핀을 누르면 그 음식 카드가 뜸
    await tester.tap(find.text('송어'));
    await tester.pumpAndSettle();
    expect(find.text('평창 송어'), findsOneWidget);

    // 9월로 이동하면 9월 제철인 고랭지 배추가 지도에 나타남
    await tester.tap(find.text('28'));
    await tester.pumpAndSettle();
    expect(find.text('2026년 9월'), findsOneWidget);
    expect(find.text('고랭지 배추'), findsOneWidget);

    // 카테고리 필터가 간이 지도에도 적용됨
    await tester.tap(find.text('과일'));
    await tester.pumpAndSettle();
    expect(find.text('대추'), findsOneWidget);
    expect(find.text('고랭지 배추'), findsNothing);
  });

  testWidgets('today button returns to today after moving far away', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(SeasonalTableApp(initialDate: fixedDate));
    await tester.pumpAndSettle();
    final todayButton = find.byType(TodayButton);

    // 오늘을 보고 있으면 버튼이 없음
    expect(todayButton, findsNothing);

    // 지도 탭: 몇 주 넘기면 버튼이 생기고, 누르면 오늘로 돌아옴
    for (var i = 0; i < 6; i++) {
      await tester.tap(find.byTooltip('다음 주'));
      await tester.pumpAndSettle();
    }
    expect(find.text('2026년 11월'), findsOneWidget);
    expect(todayButton, findsOneWidget);
    // 보이는 알약은 작아도 누르는 영역은 48 이상
    expect(tester.getSize(todayButton).height, greaterThanOrEqualTo(48));
    await tester.tap(todayButton);
    await tester.pumpAndSettle();
    expect(find.text('2026년 10월'), findsOneWidget);
    expect(todayButton, findsNothing);

    // 캘린더 탭: 몇 년 넘겨도 한 번에 돌아옴
    await tester.tap(find.byKey(const ValueKey('nav-캘린더')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 30; i++) {
      await tester.tap(find.byTooltip('다음 달'));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('2029년 4월'), findsOneWidget);
    await tester.tap(todayButton);
    await tester.pumpAndSettle();
    expect(find.text('2026년 10월'), findsOneWidget);
    expect(todayButton, findsNothing);
  });

  testWidgets('calendar moves months and lists seasonal foods', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(SeasonalTableApp(initialDate: fixedDate));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('nav-캘린더')));
    await tester.pumpAndSettle();
    expect(find.text('2026년 10월'), findsOneWidget);

    await tester.tap(find.byTooltip('다음 달'));
    await tester.pumpAndSettle();
    expect(find.text('2026년 11월'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('감귤'),
      find.byType(ListView),
      const Offset(0, -200),
    );
    expect(find.text('감귤'), findsOneWidget);
  });

  testWidgets('calendar filters seasonal foods by category', (
    WidgetTester tester,
  ) async {
    final october = filterSpots(localFoodSpots, month: 10);
    final fruits = october.where((s) => s.category == '과일').toList();
    final others = october.where((s) => s.category != '과일').toList();

    await tester.pumpWidget(SeasonalTableApp(initialDate: fixedDate));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-캘린더')));
    await tester.pumpAndSettle();

    final list = find.byType(ListView);
    await tester.dragUntilVisible(
      find.text('과일 ${fruits.length}'),
      list,
      const Offset(0, -200),
    );
    expect(find.text('전체 ${october.length}'), findsOneWidget);
    // 전체에선 카테고리 소제목으로 묶어서 보여줌.
    // 소제목은 칩 바로 아래(화면 밖일 수도 있음)에 미리 그려져 있음
    expect(
      find.text('🍎 과일 ${fruits.length}', skipOffstage: false),
      findsOneWidget,
    );

    // 칩이 아래쪽 떠 있는 메뉴 바에 안 가리게 화면 위쪽으로 올린 뒤 누름
    final fruitChip = find.text('과일 ${fruits.length}');
    // (drag는 관성 때문에 너무 멀리 밀릴 수 있어서 위치를 정해 바로 옮김)
    await Scrollable.ensureVisible(tester.element(fruitChip), alignment: 0.2);
    await tester.pumpAndSettle();
    await tester.tap(fruitChip);
    await tester.pumpAndSettle();
    // 다른 탭(홈·지도)에도 같은 이름이 있어서 캘린더 화면 안에서만 찾음
    Finder inCalendar(String text) => find.descendant(
      of: find.byType(CalendarScreen),
      matching: find.text(text, skipOffstage: false),
      skipOffstage: false,
    );
    for (final spot in fruits) {
      expect(inCalendar(spot.name), findsOneWidget);
    }
    for (final spot in others) {
      expect(inCalendar(spot.name), findsNothing);
    }
    expect(
      find.text('🍎 과일 ${fruits.length}', skipOffstage: false),
      findsNothing,
    );
  });

  testWidgets('MY explains that login needs Supabase', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(SeasonalTableApp(initialDate: fixedDate));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('nav-MY')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await tester.pump();
    expect(find.text('로그인하려면 Supabase 설정이 필요해요.'), findsOneWidget);
  });

  testWidgets('home shows the week first and opens the new detail sheet', (
    WidgetTester tester,
  ) async {
    final first = filterSpots(localFoodSpots, month: 10).first;

    await tester.pumpWidget(SeasonalTableApp(initialDate: fixedDate));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-홈')));
    await tester.pumpAndSettle();

    // 주간 캘린더가 AI 도우미보다 위
    expect(
      tester.getTopLeft(find.text('2026년 10월')).dy,
      lessThan(tester.getTopLeft(find.text('자유롭게 물어보기')).dy),
    );
    await tester.scrollUntilVisible(
      find.text('오늘의 제철'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('오늘의 제철'), findsOneWidget);
    // 목록이 겹쳐서 "이달에 끝나요"는 없앰
    expect(find.text('이달에 끝나요'), findsNothing);

    await tester.ensureVisible(find.text(first.groupName).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(first.groupName).first);
    await tester.pumpAndSettle();
    expect(find.text('제철 시기'), findsOneWidget);
    expect(find.text(first.regionalName), findsWidgets);
    expect(find.byTooltip('관심 식재료에 추가'), findsOneWidget);
  });

  testWidgets('홈: 근처 제철과 곧 끝나는 제철 네모, 누르면 각 화면으로', (WidgetTester tester) async {
    await tester.pumpWidget(SeasonalTableApp(initialDate: fixedDate));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-홈')));
    await tester.pumpAndSettle();

    final nearby = find.byKey(const ValueKey('nearby-card'));
    final ending = find.byKey(const ValueKey('ending-card'));
    // 메뉴 바에 안 가리게 화면 가운데쯤으로 옮김
    await Scrollable.ensureVisible(tester.element(ending), alignment: 0.3);
    await tester.pumpAndSettle();
    // 위치를 안 정했으면 "위치 정하기"
    expect(find.text('위치 정하기'), findsOneWidget);
    expect(find.text('곧 끝나는 제철'), findsOneWidget);
    expect(find.text('이번 달 제철'), findsNothing);
    // 두 네모는 같은 높이 (아래 빈 곳 없음)
    expect(tester.getSize(nearby).height, tester.getSize(ending).height);

    expect(find.byTooltip('다음 달').hitTestable(), findsNothing);
    await tester.tap(ending);
    await tester.pumpAndSettle();
    expect(find.byTooltip('다음 달').hitTestable(), findsOneWidget);
  });

  testWidgets('좁은 폰(320)·큰 글씨(1.3배)에서도 홈이 안 깨짐', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 1400);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(SeasonalTableApp(initialDate: fixedDate));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-홈')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('ending-card')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // 넘침(overflow)이 있으면 여기서 예외로 실패함
    expect(tester.takeException(), isNull);
    expect(find.text('곧 끝나는 제철'), findsOneWidget);
  });

  testWidgets('MY에서 다크 모드를 고르면 화면 전체가 다크 색으로 바뀜', (WidgetTester tester) async {
    addTearDown(() => AppColors.dark = false);
    final themeMode = ThemeModeController(initial: ThemeMode.light);
    await tester.pumpWidget(
      SeasonalTableApp(initialDate: fixedDate, themeMode: themeMode),
    );
    await tester.pumpAndSettle();
    expect(AppColors.dark, isFalse);

    await tester.tap(find.byKey(const ValueKey('nav-MY')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('화면 모드'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // 떠 있는 메뉴 바에 안 가리게 조금 더 올림
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('다크'));
    await tester.pumpAndSettle();

    expect(themeMode.mode, ThemeMode.dark);
    expect(AppColors.dark, isTrue);
    // 화면 바탕이 다크 팔레트 색으로 바뀌었는지
    expect(
      Theme.of(tester.element(find.byType(Scaffold).first))
          .scaffoldBackgroundColor,
      AppColors.paletteFor(dark: true).background,
    );
    // 고른 탭(MY)은 그대로 유지
    expect(find.text('화면 모드'), findsOneWidget);

    await tester.tap(find.text('라이트'));
    await tester.pumpAndSettle();
    expect(AppColors.dark, isFalse);
  });
}
