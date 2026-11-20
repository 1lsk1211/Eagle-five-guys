import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:seasonal_table_seasonal_food/kakao_config.dart';
import 'package:seasonal_table_seasonal_food/main.dart';
import 'package:seasonal_table_seasonal_food/widgets/common.dart';

void main() {
  setUp(() {
    KakaoConfig.useLiveMap = false;
    SharedPreferences.setMockInitialValues({});
  });

  /// 맨 위 화면의 세로 목록 (입력칸 안의 Scrollable은 빼고)
  Finder pageList() => find
      .descendant(
        of: find.byType(ListView).last,
        matching: find.byType(Scrollable),
      )
      .first;

  /// 위로 띄운 화면에서 [finder]를 화면 위쪽으로 옮긴 뒤 누름
  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(finder, 200, scrollable: pageList());
    await Scrollable.ensureVisible(tester.element(finder), alignment: 0.3);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('홈에서 식단 짜기 → 결과 → 👍 하면 취향을 배움', (tester) async {
    await tester.pumpWidget(
      SeasonalTableApp(initialDate: DateTime(2026, 10, 3)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-홈')));
    await tester.pumpAndSettle();

    // 홈 카드 (메뉴 바에 안 가리게 위로 옮긴 뒤 누름)
    final card = find.byKey(const ValueKey('meal-plan-card'));
    await Scrollable.ensureVisible(tester.element(card), alignment: 0.2);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();

    // 처음이면 내 정보 화면이 먼저 뜨고, 건너뛸 수 있음
    expect(find.text('내 정보'), findsWidgets);
    await tapVisible(tester, find.text('건너뛰기 (성인 평균 기준으로 계산)'));

    // 재료 입력
    expect(find.text('제철 식단 짜기'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('pantry-search')), '상추');
    await tester.tap(find.byTooltip('재료 추가'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('상추 빼기'), findsOneWidget);
    await tapVisible(tester, find.byKey(const ValueKey('meal-plan-submit')));

    // 결과 화면 (예시 계산기)
    expect(find.textContaining('추천 식단'), findsOneWidget);
    expect(find.textContaining('예시 성분표'), findsOneWidget);
    expect(find.text('한 끼 영양 충족률'), findsOneWidget);

    await tapVisible(tester, find.byKey(const ValueKey('feedback-like')));
    expect(find.text('취향을 배웠어요 (좋아요)'), findsOneWidget);
  });

  testWidgets('제철 재료를 안 골라도 기본 재료만으로 식단을 짤 수 있음', (tester) async {
    await tester.pumpWidget(
      SeasonalTableApp(initialDate: DateTime(2026, 10, 3)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-홈')));
    await tester.pumpAndSettle();
    final card = find.byKey(const ValueKey('meal-plan-card'));
    await Scrollable.ensureVisible(tester.element(card), alignment: 0.2);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('건너뛰기 (성인 평균 기준으로 계산)'));

    // 처음부터 골라져 있는 제철 재료도 빼서 아무것도 안 고른 상태로 만듦
    final selectedSeasonal = find.byWidgetPredicate(
      (w) => w is SelectChip && w.selected,
    );
    while (selectedSeasonal.evaluate().isNotEmpty) {
      await tapVisible(tester, selectedSeasonal.first);
    }

    final submit = find.byKey(const ValueKey('meal-plan-submit'));
    expect(tester.widget<ButtonStyleButton>(submit).onPressed, isNotNull);
    await tapVisible(tester, submit);
    expect(find.textContaining('추천 식단'), findsOneWidget);
  });

  testWidgets('빼고 싶은 재료는 스위치를 켜야 입력칸이 열림', (tester) async {
    await tester.pumpWidget(
      SeasonalTableApp(initialDate: DateTime(2026, 10, 3)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-홈')));
    await tester.pumpAndSettle();
    final card = find.byKey(const ValueKey('meal-plan-card'));
    await Scrollable.ensureVisible(tester.element(card), alignment: 0.2);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('건너뛰기 (성인 평균 기준으로 계산)'));

    // 입력칸 안엔 예시만, 빈 목록 안내 문구는 없음
    expect(find.text('예: 상추, 닭'), findsOneWidget);
    expect(find.text('아직 추가한 재료가 없어요.'), findsNothing);
    expect(find.text('기본 재료는 집에 있어요'), findsNothing);

    final field = find.byKey(const ValueKey('exclude-field'));
    expect(field, findsNothing);
    await tapVisible(tester, find.byKey(const ValueKey('exclude-switch')));
    expect(field, findsOneWidget);
    expect(find.text('예: 땅콩, 새우'), findsOneWidget);

    // 다시 끄면 입력칸이 닫힘
    await tapVisible(tester, find.byKey(const ValueKey('exclude-switch')));
    expect(field, findsNothing);
  });

  testWidgets('내 정보를 저장하면 하루 필요 열량을 보여줌', (tester) async {
    await tester.pumpWidget(
      SeasonalTableApp(initialDate: DateTime(2026, 10, 3)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-MY')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('내 정보 입력하기'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, '태어난 해'),
      '${DateTime.now().year - 25}',
    );
    await tester.enterText(find.widgetWithText(TextField, '키'), '162');
    await tester.enterText(find.widgetWithText(TextField, '몸무게'), '55');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('하루 약 2000kcal'),
      200,
      scrollable: pageList(),
    );
    expect(find.textContaining('하루 약 2000kcal'), findsOneWidget);
  });
}
