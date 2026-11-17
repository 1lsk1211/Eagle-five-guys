import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:seasonal_table_seasonal_food/data/body_profile_store.dart';
import 'package:seasonal_table_seasonal_food/data/user_body_repository.dart';
import 'package:seasonal_table_seasonal_food/models/body_profile.dart';

/// 서버 대신 메모리에 저장
class FakeRemote implements BodyRemote {
  FakeRemote({this.signedIn = true, this.stored, this.failSave = false});

  @override
  bool signedIn;
  UserBody? stored;
  bool failSave;
  int fetches = 0;

  @override
  Future<UserBody?> fetchMine() async {
    fetches++;
    return stored;
  }

  @override
  Future<void> save(UserBody body) async {
    if (failSave) throw const UserBodyException('인터넷 연결을 확인해 주세요.');
    stored = body;
  }

  @override
  Future<void> deleteMine() async => stored = null;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final year = DateTime.now().year;
  final local = BodyProfile(
    sex: Sex.female,
    birthYear: year - 25,
    heightCm: 162,
    weightKg: 55,
    activity: ActivityLevel.active,
  );

  test('로그인 안 했으면 서버를 안 쓰고 폰에만 저장', () async {
    final remote = FakeRemote(signedIn: false);
    final store = BodyProfileStore(remote: remote);
    await store.save(local);
    expect(remote.stored, isNull);
    expect(store.syncsToAccount, isFalse);

    final reloaded = BodyProfileStore(remote: remote);
    await reloaded.load();
    expect(reloaded.profile?.birthYear, year - 25);
    expect(remote.fetches, 0);
  });

  test('로그인했으면 서버에도 M/F·태어난 해로 저장 (활동량은 안 보냄)', () async {
    final remote = FakeRemote();
    final store = BodyProfileStore(remote: remote);
    await store.save(local);
    expect(remote.stored?.sex, 'F');
    expect(remote.stored?.birthYear, year - 25);
    expect(remote.stored?.heightCm, 162);
  });

  test('서버 값을 불러오고, 활동량은 폰 값을 그대로 씀', () async {
    final remote = FakeRemote(signedIn: false);
    await BodyProfileStore(remote: remote).save(local);

    remote
      ..signedIn = true
      ..stored = UserBody(
        sex: 'M',
        birthYear: year - 30,
        heightCm: 175,
        weightKg: 70,
      );
    final store = BodyProfileStore(remote: remote);
    await store.load();
    expect(store.profile?.sex, Sex.male);
    expect(store.profile?.birthYear, year - 30);
    expect(store.profile?.activity, ActivityLevel.active);
  });

  test('서버가 비어 있고 폰에 있으면 폰 값을 올림', () async {
    final remote = FakeRemote(signedIn: false);
    await BodyProfileStore(remote: remote).save(local);
    remote.signedIn = true;

    await BodyProfileStore(remote: remote).load();
    expect(remote.stored?.birthYear, year - 25);
  });

  test('서버 저장이 실패해도 폰에는 남고, 문구를 그대로 돌려줌', () async {
    final remote = FakeRemote(failSave: true);
    final store = BodyProfileStore(remote: remote);
    await expectLater(
      store.save(local),
      throwsA(
        isA<UserBodyException>().having(
          (e) => e.message,
          'message',
          '인터넷 연결을 확인해 주세요.',
        ),
      ),
    );
    expect(store.profile, isNotNull);
  });

  test('지우면 서버 값도 지움', () async {
    final remote = FakeRemote();
    final store = BodyProfileStore(remote: remote);
    await store.save(local);
    await store.clear();
    expect(remote.stored, isNull);
    expect(store.profile, isNull);
  });
}
