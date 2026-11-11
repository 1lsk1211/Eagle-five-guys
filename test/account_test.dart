import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seasonal_table_seasonal_food/data/account.dart';
import 'package:seasonal_table_seasonal_food/screens/login_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('validates username, email and password like the web page', () {
    expect(validateUsername('abc'), isNotNull);
    expect(validateUsername('abcd'), isNull);
    expect(validateUsername('a' * 21), isNotNull);
    expect(validateEmail('me@example.com'), isNull);
    expect(validateEmail('me@example'), isNotNull);
    expect(validatePassword('1234567'), isNotNull);
    expect(validatePassword('12345678'), isNull);
  });

  test('turns Supabase auth errors into Korean messages', () {
    expect(
      describeAuthError(
        const AuthApiException(
          'Invalid login credentials',
          code: 'invalid_credentials',
        ),
      ),
      '아이디 또는 비밀번호가 맞지 않아요.',
    );
    expect(
      describeAuthError(
        const AuthApiException(
          'User already registered',
          code: 'user_already_exists',
        ),
      ),
      '이미 가입된 이메일이에요.',
    );
    expect(
      describeAuthError(AuthRetryableFetchException()),
      '인터넷 연결을 확인해 주세요.',
    );
  });

  test('is unavailable and signed out without Supabase', () async {
    final account = Account();
    expect(account.isAvailable, isFalse);
    expect(account.isSignedIn, isFalse);
    expect(account.username, isNull);
    await expectLater(
      account.signIn(username: 'abcd', password: '123456'),
      throwsA(isA<AccountException>()),
    );
    account.dispose();
  });

  testWidgets('login screen validates input before calling Supabase', (
    WidgetTester tester,
  ) async {
    final account = Account();
    addTearDown(account.dispose);
    await tester.pumpWidget(MaterialApp(home: LoginScreen(account: account)));

    final submitLogin = find.widgetWithText(FilledButton, '로그인');
    await tester.tap(submitLogin);
    await tester.pump();
    expect(find.text('아이디와 비밀번호를 입력해 주세요.'), findsOneWidget);

    await tester.tap(find.text('회원가입').first);
    await tester.pumpAndSettle();
    expect(find.text('중복 확인'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'abc');
    await tester.tap(find.text('중복 확인'));
    await tester.pump();
    expect(find.text('아이디는 4~20자여야 해요.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'seasonal');
    await tester.tap(find.widgetWithText(FilledButton, '가입하기'));
    await tester.pump();
    expect(find.text('아이디 중복 확인을 먼저 해 주세요.'), findsOneWidget);
  });
}
