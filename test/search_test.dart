import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seasonal_table_seasonal_food/data/local_foods.dart';
import 'package:seasonal_table_seasonal_food/kakao_config.dart';
import 'package:seasonal_table_seasonal_food/main.dart';
import 'package:seasonal_table_seasonal_food/models/food_spot.dart';
import 'package:seasonal_table_seasonal_food/screens/search_screen.dart';

void main() {
  group('searchSpots', () {
    List<String> names(String query, {int month = 10}) => [
      for (final spot in searchSpots(localFoodSpots, query, month: month))
        spot.name,
    ];

    test('matches name, region, province and category', () {
      expect(names('송어'), ['송어']);
      expect(names('완도'), ['전복']);
      expect(names('강원'), containsAll(['송어', '고랭지 배추']));
      expect(names('과일'), containsAll(['대추', '딸기', '참외', '감귤']));
    });

    test('ignores spaces and returns nothing for a blank query', () {
      expect(names('고랭지배추'), ['고랭지 배추']);
      expect(names('   '), isEmpty);
      expect(names('없는음식'), isEmpty);
    });

    test('keeps matching while Korean is still being typed', () {
      // `사과`의 대체 데이터로 `참외`를 씀: ㅊ → 차 → 참 → 참오 → 참외
      for (final typing in ['차', '참', '참오', '참외']) {
        expect(names(typing), contains('참외'), reason: typing);
      }
      expect(names('대ㄱ'), ['대게']);
    });

    test('matches Korean initials', () {
      // 이름이 초성으로 시작하는 전복이 먼저, 고랭지 배추는 `지 배`가 걸림
      expect(names('ㅈㅂ'), ['전복', '고랭지 배추']);
      expect(names('ㄱㄹㅈㅂㅊ'), ['고랭지 배추']);
      expect(names('ㅈ'), containsAll(['전복', '주꾸미']));
    });

    test('matches Korean typed on an English keyboard', () {
      expect(names('ckadhl'), ['참외']); // 참외
      expect(names('wjsqhr'), ['전복']); // 전복
      expect(names('wnRnal'), ['주꾸미']); // 주꾸미 (Shift+R = ㄲ)
    });

    test('puts foods in season first', () {
      // 10월 기준 대추는 제철, 딸기·참외는 아님
      expect(names('과일').first, '대추');
      expect(names('과일', month: 2).take(2), ['감귤', '딸기']);
    });
  });

  group('groupSearchResults', () {
    FoodSpot spot(
      int id,
      String name,
      String region,
      List<int> months, {
      String? mainName,
      String? groupImageUrl,
      String? groupDescription,
    }) => FoodSpot(
      id: id,
      name: name,
      mainName: mainName,
      groupImageUrl: groupImageUrl,
      groupDescription: groupDescription,
      category: '과일',
      emoji: '🍐',
      description: '',
      region: region,
      province: '경북',
      latitude: 36,
      longitude: 128,
      months: months,
    );

    final pears = [
      spot(1, '배즙', '영천', [10]),
      spot(2, '배', '나주', [9]),
      spot(3, '배 ', '김천', [10]), // 데이터에 끝 공백이 섞여 있음
      spot(4, '배추', '평창', [11]),
      spot(5, '나주배', '나주', [10]),
    ];

    test('groups by name with the exact match first', () {
      final results = searchSpots(pears, '배', month: 10);
      final groups = groupSearchResults(results, '배');
      expect([for (final g in groups) g.name], ['배', '배즙', '나주배', '배추']);
      // 그룹 안은 제철(10월)인 김천이 먼저
      expect([for (final s in groups.first.spots) s.region], ['김천', '나주']);
    });

    test('groups regional varieties under their main name', () {
      final strawberries = [
        spot(10, '성주 딸기', '성주', [3], mainName: '딸기'),
        spot(11, '논공 찰딸기', '달성', [4], mainName: '딸기'),
        spot(12, '산딸기', '고창', [6], mainName: '산딸기'),
      ];
      final results = searchSpots(strawberries, '딸기', month: 3);
      final groups = groupSearchResults(results, '딸기');
      expect([for (final g in groups) g.name], ['딸기', '산딸기']);
      expect([for (final s in groups.first.spots) s.name], ['성주 딸기', '논공 찰딸기']);
    });

    test('regionalName does not repeat a region already in the name', () {
      expect(spot(20, '성주 토마토', '성주', [5]).regionalName, '성주 토마토');
      expect(spot(21, '경남 고성 딸기', '고성', [3]).regionalName, '경남 고성 딸기');
      expect(spot(22, '배', '나주', [9]).regionalName, '나주 배');
    });

    test('keeps search order when nothing matches exactly', () {
      final results = searchSpots(pears, '배ㅈ', month: 10);
      expect(
        [for (final g in groupSearchResults(results, '배ㅈ')) g.name],
        ['배즙'],
      );
    });

    testWidgets('folds foods from several regions into one folder', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: SearchScreen(spots: pears, month: 10)),
      );
      await tester.enterText(find.byType(TextField), '배');
      await tester.pumpAndSettle();

      expect(find.text('음식 4종류 · 5곳'), findsOneWidget);
      // 음식 이름별 폴더(배, 배즙, 나주배, 배추)만 보이고 지역은 아직 안 보임
      for (final name in ['배', '배즙', '나주배', '배추']) {
        expect(find.byKey(ValueKey('search-folder-$name')), findsOneWidget);
      }
      expect(find.text('2곳'), findsOneWidget);
      expect(find.text('나주 배'), findsNothing);
      expect(find.text('영천 배즙'), findsNothing);
      expect(find.text('영천'), findsNothing);

      // 폴더를 열면 지역이 제철 먼저 나옴
      await tester.tap(find.byKey(const ValueKey('search-folder-배')));
      await tester.pumpAndSettle();
      expect(find.text('10월 지금 제철 · 1곳'), findsOneWidget);
      expect(find.text('김천'), findsOneWidget);
      expect(find.text('다른 달에 제철 · 1곳'), findsOneWidget);
      expect(find.text('나주'), findsOneWidget);
    });

    testWidgets('shows variety names inside a main-name folder', (
      tester,
    ) async {
      final strawberries = [
        spot(10, '딸기', '논산', [10], mainName: '딸기'),
        spot(11, '논공 찰딸기', '달성', [10], mainName: '딸기'),
      ];
      await tester.pumpWidget(
        MaterialApp(home: SearchScreen(spots: strawberries, month: 10)),
      );
      await tester.enterText(find.byType(TextField), '딸기');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('search-folder-딸기')));
      await tester.pumpAndSettle();

      // 큰 분류와 이름이 같으면 지역만, 세부 품목이면 이름까지 보여줌
      expect(find.text('논산'), findsOneWidget);
      expect(find.text('달성 논공 찰딸기'), findsOneWidget);
    });

    testWidgets('shows the group description and falls back to the emoji', (
      tester,
    ) async {
      final strawberries = [
        spot(
          10,
          '딸기',
          '논산',
          [10],
          mainName: '딸기',
          // 테스트에서는 네트워크 이미지가 실패하므로 이모지로 대체되는지 봅니다.
          groupImageUrl: 'https://example.com/strawberry.jpg',
          groupDescription: '겨울부터 봄까지 나는 새콤달콤한 과일',
        ),
      ];
      await tester.pumpWidget(
        MaterialApp(home: SearchScreen(spots: strawberries, month: 10)),
      );
      await tester.enterText(find.byType(TextField), '딸기');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('search-folder-딸기')));
      await tester.pumpAndSettle();

      expect(find.text('겨울부터 봄까지 나는 새콤달콤한 과일'), findsOneWidget);
      expect(find.text('🍐'), findsWidgets);
    });

    testWidgets('picking a region in a folder returns that food', (
      tester,
    ) async {
      FoodSpot? picked;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                picked = await Navigator.of(context).push<FoodSpot>(
                  MaterialPageRoute(
                    builder: (_) => SearchScreen(spots: pears, month: 10),
                  ),
                );
              },
              child: const Text('검색 열기'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('검색 열기'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '배');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('search-folder-배')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('나주'));
      await tester.pumpAndSettle();

      // 폴더와 검색 화면이 모두 닫히고 고른 음식이 돌아옴
      expect(picked?.id, 2);
      expect(find.text('검색 열기'), findsOneWidget);
    });
  });

  test('nextSeasonMonth wraps around the year', () {
    final strawberry = localFoodSpots.firstWhere((s) => s.name == '딸기');
    expect(strawberry.nextSeasonMonth(2), 2);
    expect(strawberry.nextSeasonMonth(10), 1);
  });

  testWidgets('picking a search result shows it on the map', (tester) async {
    KakaoConfig.useLiveMap = false;
    await tester.pumpWidget(
      SeasonalTableApp(initialDate: DateTime(2026, 10, 3)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('검색'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '딸기');
    await tester.pumpAndSettle();
    expect(find.text('음식 1종류 · 1곳'), findsOneWidget);
    expect(find.text('과일 · 1월부터 제철'), findsOneWidget);

    // 딸기 폴더를 열어야 지역이 나옴
    await tester.tap(find.byKey(const ValueKey('search-folder-딸기')));
    await tester.pumpAndSettle();
    expect(find.text('1월부터'), findsOneWidget);

    // 10월엔 제철이 아니므로 다음 제철인 2027년 1월로 이동
    await tester.tap(find.text('논산'));
    await tester.pumpAndSettle();
    expect(find.text('2027년 1월'), findsOneWidget);
    expect(find.text('논산 딸기'), findsOneWidget);
  });
}
