import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:seasonal_table_seasonal_food/data/body_profile_store.dart';
import 'package:seasonal_table_seasonal_food/data/feedback_uploader.dart';
import 'package:seasonal_table_seasonal_food/data/location_provider.dart';
import 'package:seasonal_table_seasonal_food/data/meal_plan_api.dart';
import 'package:seasonal_table_seasonal_food/data/meal_plan_cache.dart';
import 'package:seasonal_table_seasonal_food/data/my_place.dart';
import 'package:seasonal_table_seasonal_food/data/saved_foods.dart';
import 'package:seasonal_table_seasonal_food/data/season_alert_center.dart';
import 'package:seasonal_table_seasonal_food/data/season_notifier.dart';
import 'package:seasonal_table_seasonal_food/data/taste_model.dart';
import 'package:seasonal_table_seasonal_food/kakao_config.dart';
import 'package:seasonal_table_seasonal_food/main.dart';
import 'package:seasonal_table_seasonal_food/models/food_spot.dart';
import 'package:seasonal_table_seasonal_food/models/meal_plan.dart';
import 'package:seasonal_table_seasonal_food/screens/alerts_screen.dart';
import 'package:seasonal_table_seasonal_food/screens/home_screen.dart';
import 'package:seasonal_table_seasonal_food/screens/meal_result_screen.dart';
import 'package:seasonal_table_seasonal_food/screens/nearby_screen.dart';
import 'package:seasonal_table_seasonal_food/utils/intake_target.dart';
import 'package:seasonal_table_seasonal_food/utils/nearby.dart';
import 'package:seasonal_table_seasonal_food/utils/season_alerts.dart';

FoodSpot spot(
  String name,
  List<int> months, {
  int id = 1,
  String region = '청송',
  String province = '경북',
  double latitude = 36.43,
  double longitude = 129.05,
}) => FoodSpot(
  id: id,
  name: name,
  category: '과일',
  emoji: '🍎',
  description: '',
  region: region,
  province: province,
  latitude: latitude,
  longitude: longitude,
  months: months,
);

/// 실제 폰 알림 대신 뭘 시켰는지만 기록
class FakeNotifier implements SeasonNotifier {
  FakeNotifier({this.allow = true});

  final bool allow;
  int requests = 0;
  List<SeasonAlert>? scheduled;
  String? shown;

  @override
  Future<bool> requestPermission() async {
    requests++;
    return allow;
  }

  @override
  Future<void> replaceAll(List<SeasonAlert> alerts) async => scheduled = alerts;

  @override
  Future<void> showNow(String title, String body) async => shown = title;
}

class FakeLocation implements LocationProvider {
  const FakeLocation(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  @override
  Future<({double latitude, double longitude})> current() async =>
      (latitude: latitude, longitude: longitude);
}

void main() {
  setUp(() {
    KakaoConfig.useLiveMap = false;
    SharedPreferences.setMockInitialValues({});
  });

  group('제철 알림 날짜 계산', () {
    final from = DateTime(2026, 11, 15);
    final to = DateTime(2027, 11, 15);

    test('시작하는 달 1일, 끝나기 7일 전 오전 9시', () {
      final alerts = seasonAlertsBetween(
        [
          spot('사과', [9, 10, 11]),
        ],
        from,
        to,
      );
      expect(alerts, hasLength(2));
      expect(alerts[0].kind, SeasonAlertKind.ending);
      expect(alerts[0].at, DateTime(2026, 11, 23, 9));
      expect(alerts[1].kind, SeasonAlertKind.starting);
      expect(alerts[1].at, DateTime(2027, 9, 1, 9));
      expect(alerts[1].title, contains('사과 제철이 시작됐어요'));
    });

    test('해를 넘는 제철(12~2월)도 한 번씩만', () {
      final alerts = seasonAlertsBetween(
        [
          spot('귤', [12, 1, 2]),
        ],
        from,
        to,
      );
      expect(
        [for (final a in alerts) a.at],
        [DateTime(2026, 12, 1, 9), DateTime(2027, 2, 21, 9)],
      );
    });

    test('1년 내내 제철이면 알림 없음, 같은 음식은 하나만', () {
      final all = [for (var m = 1; m <= 12; m++) m];
      expect(seasonAlertsBetween([spot('쌀', all)], from, to), isEmpty);
      final twice = [
        spot('사과', [9, 10, 11]),
        spot('사과', [9, 10, 11], id: 2, region: '영주'),
      ];
      expect(seasonAlertsBetween(twice, from, to), hasLength(2));
    });

    test('종류별로 끌 수 있음', () {
      final alerts = seasonAlertsBetween(
        [
          spot('사과', [9, 10, 11]),
        ],
        from,
        to,
        ending: false,
      );
      expect([for (final a in alerts) a.kind], [SeasonAlertKind.starting]);
    });
  });

  group('제철 알림 설정', () {
    test('켜면 권한을 묻고, 관심 식재료로 예약함', () async {
      final notifier = FakeNotifier();
      final center = SeasonAlertCenter(notifier: notifier);
      final saved = [
        spot('사과', [9, 10, 11]),
      ];

      await center.sync(saved, DateTime(2026, 11, 15));
      expect(notifier.scheduled, isNull); // 꺼져 있으면 아무것도 안 함

      expect(await center.turnOn(), isTrue);
      await center.sync(saved, DateTime(2026, 11, 15));
      expect(notifier.requests, 1);
      expect(notifier.scheduled, hasLength(2));

      // 다시 켜도 설정이 남아 있음
      final reloaded = SeasonAlertCenter(notifier: FakeNotifier());
      await reloaded.load();
      expect(reloaded.enabled, isTrue);

      await center.turnOff();
      expect(notifier.scheduled, isEmpty);
    });

    test('권한을 거절하면 꺼진 채로 둠', () async {
      final center = SeasonAlertCenter(notifier: FakeNotifier(allow: false));
      expect(await center.turnOn(), isFalse);
      expect(center.enabled, isFalse);
    });

    testWidgets('알림 화면에서 켜면 예정된 알림과 세부 설정이 보임', (tester) async {
      final notifier = FakeNotifier();
      final center = SeasonAlertCenter(notifier: notifier);
      final apple = spot('사과', [9, 10, 11]);
      final saved = SavedFoods();
      await saved.toggle(apple);

      await tester.pumpWidget(
        MaterialApp(
          home: AlertsScreen(
            center: center,
            savedFoods: saved,
            spots: [apple],
            today: DateTime(2026, 11, 15),
          ),
        ),
      );
      expect(find.text('사과 제철이 곧 끝나요'), findsOneWidget);
      expect(find.byKey(const ValueKey('alert-starting')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('alert-enabled')));
      await tester.pumpAndSettle();
      expect(center.enabled, isTrue);
      expect(find.byKey(const ValueKey('alert-starting')), findsOneWidget);

      await tester.tap(find.text('테스트 알림 보내기'));
      expect(notifier.shown, isNotNull);
    });

    testWidgets('머리글의 종 버튼이 알림 화면을 엶', (tester) async {
      await tester.pumpWidget(
        SeasonalTableApp(initialDate: DateTime(2026, 10, 3)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('알림'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('alert-enabled')), findsOneWidget);
    });
  });

  group('근처 제철', () {
    final near = spot('사과', [11]);
    final far = spot(
      '감귤',
      [11],
      id: 2,
      region: '제주',
      province: '제주',
      latitude: 33.4,
      longitude: 126.55,
    );

    test('거리 계산과 가까운 순 정렬', () {
      // 서울시청 → 부산시청 약 325km
      expect(distanceKm(37.5665, 126.9780, 35.1796, 129.0756), closeTo(325, 5));
      expect(nearestProvince(35.87, 128.60), '대구');
      expect(isInKorea(37.42, -122.08), isFalse);
      final sorted = nearestSpots([far, near], 35.87, 128.60);
      expect(sorted.first.spot, near);
      expect(distanceLabel(0.4), '1km 이내');
      expect(distanceLabel(12.4), '약 12km');
      // 홈 근처 제철 네모의 큰 숫자
      expect(nearbyDistanceNumber(0.04), '0.1');
      expect(nearbyDistanceNumber(0.63), '0.6');
      expect(nearbyDistanceNumber(12.4), '12');
    });

    Future<MyPlace> pumpNearby(
      WidgetTester tester,
      LocationProvider location,
    ) async {
      final place = MyPlace();
      await tester.pumpWidget(
        MaterialApp(
          home: NearbyScreen(
            spots: [far, near],
            month: 11,
            myPlace: place,
            location: location,
            onShowDetails: (_) {},
          ),
        ),
      );
      return place;
    }

    testWidgets('현재 위치를 쓰면 가까운 산지부터 보여줌', (tester) async {
      final place = await pumpNearby(tester, const FakeLocation(35.87, 128.60));
      await tester.tap(find.byKey(const ValueKey('nearby-locate')));
      await tester.pumpAndSettle();

      expect(place.place?.fromGps, isTrue);
      expect(find.text('기준 위치: 내 위치 (대구 근처)'), findsOneWidget);
      final nearY = tester.getTopLeft(find.text(near.regionalName)).dy;
      final farY = tester.getTopLeft(find.text(far.regionalName)).dy;
      expect(nearY, lessThan(farY));
    });

    testWidgets('한국 밖 위치면 시·도를 고르게 안내하고, 고르면 그 기준으로 보여줌', (tester) async {
      final place = await pumpNearby(
        tester,
        const FakeLocation(37.42, -122.08),
      );
      await tester.tap(find.byKey(const ValueKey('nearby-locate')));
      await tester.pumpAndSettle();
      expect(find.textContaining('한국 밖 위치'), findsOneWidget);
      expect(place.place, isNull);

      await tester.tap(find.text('제주'));
      await tester.pumpAndSettle();
      expect(place.place?.label, '제주');
      expect(find.text('기준 위치: 제주'), findsOneWidget);
      final nearY = tester.getTopLeft(find.text(near.regionalName)).dy;
      final farY = tester.getTopLeft(find.text(far.regionalName)).dy;
      expect(farY, lessThan(nearY));
    });
  });

  testWidgets('식단 결과에서 이 메뉴의 자세한 조리법을 AI 셰프에게 물어봄', (tester) async {
    String? question;
    List<String>? foods;
    final services = MealPlanServices(
      api: const DemoMealPlanApi(delay: Duration.zero),
      cache: MealPlanCache(),
      taste: TasteModel(),
      feedback: FeedbackUploader(),
      bodyProfile: BodyProfileStore(),
      onAskChef: (q, f) {
        question = q;
        foods = f;
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: MealResultScreen(
          request: MealPlanRequest(
            month: 11,
            slot: MealSlot.lunch,
            pantry: const [
              PantryItem(name: '상추'),
              PantryItem(name: '닭'),
            ],
            seasonal: const ['포도'],
            target: mealTargets(null, MealSlot.lunch),
          ),
          services: services,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final button = find.byKey(const ValueKey('ask-chef'));
    await tester.scrollUntilVisible(
      button,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(tester.element(button), alignment: 0.3);
    await tester.pumpAndSettle();
    await tester.tap(button);

    expect(foods, contains('포도'));
    // 메뉴 이름, 재료 그램, "이 메뉴 하나만" 요청이 들어감
    expect(question, contains('만드는 법을 자세히'));
    expect(question, matches(RegExp(r'포도 \d+g')));
    expect(question, contains('다른 메뉴 추천은 하지 말고'));
    // AI 셰프 서버가 한 마디를 1000자에서 자르므로 그 안쪽
    expect(question!.length, lessThan(1000));

    // 피드백은 👍/👎 두 개만 ("이걸로 만들었어요" 뺌)
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('feedback-like')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const ValueKey('feedback-like')), findsOneWidget);
    expect(find.byKey(const ValueKey('feedback-dislike')), findsOneWidget);
    expect(find.byKey(const ValueKey('feedback-cooked')), findsNothing);
  });
}
