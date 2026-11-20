import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:seasonal_table_seasonal_food/data/feedback_uploader.dart';
import 'package:seasonal_table_seasonal_food/data/taste_model.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('로그인했으면 서버 표 모양(user_id·menu_name·ingredients·rating)으로 보냄', () async {
    final sent = <Map<String, Object>>[];
    final uploader = FeedbackUploader(
      userId: () => 'user-1',
      insert: (rows) async => sent.addAll(rows),
    );
    await uploader.record(
      menuName: '고등어 무조림 정식',
      ingredients: ['고등어', '무', '무', ' ', '간장'],
      kind: FeedbackKind.like,
    );
    await uploader.record(
      menuName: '가지볶음',
      ingredients: ['가지'],
      kind: FeedbackKind.dislike,
    );
    await uploader.record(
      menuName: '두부조림',
      ingredients: ['두부'],
      kind: FeedbackKind.cooked,
    );

    expect(sent, hasLength(3));
    expect(sent[0]['user_id'], 'user-1');
    expect(sent[0]['menu_name'], '고등어 무조림 정식');
    expect(sent[0]['ingredients'], ['고등어', '무', '간장']);
    expect(sent[0]['rating'], 1);
    expect(sent[1]['rating'], -1);
    // "이걸로 만들었어요"도 좋아요로
    expect(sent[2]['rating'], 1);
    expect(
      sent[0].keys,
      unorderedEquals([
        'user_id',
        'menu_name',
        'ingredients',
        'rating',
        'created_at',
      ]),
    );
  });

  test('로그인 안 했으면 아무것도 안 모으고 안 보냄', () async {
    var calls = 0;
    final uploader = FeedbackUploader(
      userId: () => null,
      insert: (rows) async => calls++,
    );
    await uploader.record(
      menuName: '가지볶음',
      ingredients: ['가지'],
      kind: FeedbackKind.like,
    );
    expect(calls, 0);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('meal_feedback_queue_v2'), isNull);
  });

  test('보내기 실패하면 모아 뒀다가 다음에 보내고, 옛 형식 기록은 지움', () async {
    SharedPreferences.setMockInitialValues({
      'meal_feedback_queue': ['{"anonymous_id":"x"}'],
    });
    var fail = true;
    final sent = <Map<String, Object>>[];
    final uploader = FeedbackUploader(
      userId: () => 'user-1',
      insert: (rows) async {
        if (fail) throw Exception('offline');
        sent.addAll(rows);
      },
    );
    await uploader.record(
      menuName: '가지볶음',
      ingredients: ['가지'],
      kind: FeedbackKind.like,
    );
    expect(sent, isEmpty);

    fail = false;
    await uploader.flush();
    expect(sent, hasLength(1));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('meal_feedback_queue'), isNull);
    expect(prefs.getStringList('meal_feedback_queue_v2'), isNull);
  });

  test('다른 계정이 모아 둔 기록은 보내지 않음', () async {
    var user = 'user-1';
    var fail = true;
    final sent = <Map<String, Object>>[];
    final uploader = FeedbackUploader(
      userId: () => user,
      insert: (rows) async {
        if (fail) throw Exception('offline');
        sent.addAll(rows);
      },
    );
    await uploader.record(
      menuName: '가지볶음',
      ingredients: ['가지'],
      kind: FeedbackKind.like,
    );
    user = 'user-2';
    fail = false;
    await uploader.flush();
    expect(sent, isEmpty);
  });

  test('메뉴 이름은 40자, 재료는 20개까지만', () async {
    final sent = <Map<String, Object>>[];
    final uploader = FeedbackUploader(
      userId: () => 'user-1',
      insert: (rows) async => sent.addAll(rows),
    );
    await uploader.record(
      menuName: '가' * 50,
      ingredients: [for (var i = 0; i < 30; i++) '재료$i'],
      kind: FeedbackKind.like,
    );
    expect((sent.single['menu_name'] as String).length, 40);
    expect(sent.single['ingredients'] as List, hasLength(20));
  });

  test('같은 메뉴를 여러 번 누르면 마지막 평가 하나만 보냄 (묶음 전체 실패 방지)', () async {
    var fail = true;
    final batches = <List<Map<String, Object>>>[];
    final uploader = FeedbackUploader(
      userId: () => 'user-1',
      insert: (rows) async {
        if (fail) throw Exception('offline');
        batches.add(rows);
      },
    );
    await uploader.record(
      menuName: '두부조림',
      ingredients: ['두부'],
      kind: FeedbackKind.like,
    );
    await uploader.record(
      menuName: '가지볶음',
      ingredients: ['가지'],
      kind: FeedbackKind.like,
    );
    await uploader.record(
      menuName: '두부조림',
      ingredients: ['두부'],
      kind: FeedbackKind.dislike,
    );

    fail = false;
    await uploader.flush();
    final rows = batches.single;
    expect(rows.map((r) => r['menu_name']), ['두부조림', '가지볶음']);
    expect(rows.first['rating'], -1);
  });

  test('취향 초기화: 서버의 내 기록과 폰에 모아 둔 것을 지움', () async {
    final deleted = <String>[];
    var sent = 0;
    var online = false;
    final uploader = FeedbackUploader(
      userId: () => 'user-1',
      insert: (rows) async {
        if (!online) throw Exception('offline');
        sent += rows.length;
      },
      deleteAll: (userId) async => deleted.add(userId),
    );
    // 인터넷 없을 때 눌러서 폰에 쌓인 것
    await uploader.record(
      menuName: '가지볶음',
      ingredients: ['가지'],
      kind: FeedbackKind.dislike,
    );

    expect(await uploader.clearAll(), isTrue);
    expect(deleted, ['user-1']);

    // 지운 뒤엔 예전 것이 다시 올라가지 않음
    online = true;
    await uploader.flush();
    expect(sent, 0);
  });

  test('취향 초기화: 서버에서 못 지우면 false, 폰에 모아 둔 것도 그대로', () async {
    var sent = 0;
    var online = false;
    final uploader = FeedbackUploader(
      userId: () => 'user-1',
      insert: (rows) async {
        if (!online) throw Exception('offline');
        sent += rows.length;
      },
      deleteAll: (_) async => throw Exception('offline'),
    );
    await uploader.record(
      menuName: '가지볶음',
      ingredients: ['가지'],
      kind: FeedbackKind.dislike,
    );

    expect(await uploader.clearAll(), isFalse);
    online = true;
    await uploader.flush();
    expect(sent, 1);
  });

  test('로그인 안 했으면 서버는 안 건드리고 폰만 지움', () async {
    var calls = 0;
    final uploader = FeedbackUploader(
      userId: () => null,
      deleteAll: (_) async => calls++,
    );
    expect(uploader.signedIn, isFalse);
    expect(await uploader.clearAll(), isTrue);
    expect(calls, 0);
  });
}
