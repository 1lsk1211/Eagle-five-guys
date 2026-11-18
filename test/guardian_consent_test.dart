import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:seasonal_table_seasonal_food/data/body_profile_store.dart';
import 'package:seasonal_table_seasonal_food/models/body_profile.dart';
import 'package:seasonal_table_seasonal_food/screens/body_profile_screen.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final year = DateTime.now().year;

  test('올해 14세까지는 보호자 동의를 받음 (생일 전이면 만 13세)', () {
    expect(BodyProfile.mayNeedGuardian(year - 10), isTrue);
    expect(BodyProfile.mayNeedGuardian(year - 14), isTrue);
    expect(BodyProfile.mayNeedGuardian(year - 15), isFalse);
  });

  /// 목록이 화면 밖 칸은 안 만들어서, 저장 버튼·보호자 카드까지 다 보이게 화면을 길게
  void tallScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> fill(WidgetTester tester, int birthYear) async {
    await tester.enterText(
      find.widgetWithText(TextField, '태어난 해'),
      '$birthYear',
    );
    await tester.enterText(find.widgetWithText(TextField, '키'), '140');
    await tester.enterText(find.widgetWithText(TextField, '몸무게'), '35');
    await tester.pumpAndSettle();
  }

  FilledButton saveButton(WidgetTester tester) =>
      tester.widget<FilledButton>(find.widgetWithText(FilledButton, '저장'));

  testWidgets('만 14세 미만이면 보호자 동의를 체크해야 저장할 수 있음', (tester) async {
    tallScreen(tester);
    final store = BodyProfileStore();
    await tester.pumpWidget(
      MaterialApp(home: BodyProfileScreen(store: store)),
    );
    await fill(tester, year - 10);

    expect(find.text('만 14세 미만은 보호자가 대신 입력해 주세요.'), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);

    final consent = find.byKey(const ValueKey('guardian-consent'));
    await tester.scrollUntilVisible(
      consent,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(consent);
    await tester.pumpAndSettle();
    expect(saveButton(tester).onPressed, isNotNull);
  });

  testWidgets('15세 이상이면 보호자 안내가 안 뜸', (tester) async {
    tallScreen(tester);
    await tester.pumpWidget(
      MaterialApp(home: BodyProfileScreen(store: BodyProfileStore())),
    );
    await fill(tester, year - 20);

    expect(find.byKey(const ValueKey('guardian-consent')), findsNothing);
    expect(saveButton(tester).onPressed, isNotNull);
  });
}
