import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../supabase_service.dart';

/// 사용자에게 그대로 보여줄 수 있는 문구를 담은 오류.
class AccountException implements Exception {
  const AccountException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 아이디 규칙이 맞으면 null, 아니면 안내 문구를 돌려줍니다. (웹 index.html과 같은 규칙)
String? validateUsername(String username) {
  if (username.length < 4 || username.length > 20) {
    return '아이디는 4~20자여야 해요.';
  }
  return null;
}

String? validateEmail(String email) {
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
    return '이메일 형식이 올바르지 않아요.';
  }
  return null;
}

String? validatePassword(String password) {
  if (password.length < 6) return '비밀번호는 6자 이상이어야 해요.';
  return null;
}

/// Supabase 인증 오류를 사용자에게 보여줄 문구로 바꿉니다.
String describeAuthError(AuthException error) {
  if (error is AuthRetryableFetchException) return '인터넷 연결을 확인해 주세요.';
  return switch (error.code) {
    'invalid_credentials' => '아이디 또는 비밀번호가 맞지 않아요.',
    'user_already_exists' || 'email_exists' => '이미 가입된 이메일이에요.',
    'weak_password' => '비밀번호가 너무 쉬워요. 더 길게 만들어 주세요.',
    'email_address_invalid' => '이메일 형식이 올바르지 않아요.',
    'over_request_rate_limit' ||
    'over_email_send_rate_limit' => '요청이 많아요. 잠시 후 다시 시도해 주세요.',
    // 가입 순간 다른 사람이 같은 아이디를 쓰면 profiles 트리거가 실패합니다.
    'unexpected_failure' => '이미 사용 중인 아이디예요. 다른 아이디로 가입해 주세요.',
    _ => '문제가 생겼어요. 잠시 후 다시 시도해 주세요. (${error.message})',
  };
}

/// Supabase 로그인 상태. 로그인하지 않아도 앱은 그대로 쓸 수 있습니다.
///
/// 계정은 웹(index.html)과 같은 체계입니다: 이메일로 가입하고,
/// 아이디는 `profiles` 테이블에 저장합니다. 아이디로 로그인할 때는
/// `email_for_username` 함수(supabase_setup.sql)로 이메일을 찾습니다.
class Account extends ChangeNotifier {
  Account({SupabaseClient? client})
    : _client =
          client ??
          (SupabaseService.isInitialized ? SupabaseService.client : null) {
    final auth = _client?.auth;
    if (auth == null) return;
    _subscription = auth.onAuthStateChange.listen(
      (state) => _loadUsername(state.session),
      onError: (Object error) => debugPrint('Auth state error: $error'),
    );
  }

  final SupabaseClient? _client;
  StreamSubscription<AuthState>? _subscription;
  String? _username;

  /// Supabase가 설정되지 않았으면 false. 이때 로그인할 수 없습니다.
  bool get isAvailable => _client != null;

  bool get isSignedIn => _client?.auth.currentSession != null;

  /// 로그인한 사용자의 아이디. 로그아웃 상태거나 아직 불러오는 중이면 null.
  String? get username => _username;

  Future<void> _loadUsername(Session? session) async {
    if (session == null) {
      _username = null;
      notifyListeners();
      return;
    }
    try {
      final row = await _requireClient()
          .from('profiles')
          .select('username')
          .eq('id', session.user.id)
          .maybeSingle();
      _username = row?['username'] as String? ?? session.user.email;
    } catch (error) {
      debugPrint('Failed to load profile: $error');
      _username = session.user.email;
    }
    notifyListeners();
  }

  SupabaseClient _requireClient() {
    final client = _client;
    if (client == null) {
      throw const AccountException('Supabase 설정이 필요해요.');
    }
    return client;
  }

  Future<bool> isUsernameAvailable(String username) async {
    final row = await _run(
      () => _requireClient()
          .from('profiles')
          .select('id')
          .eq('username', username)
          .maybeSingle(),
    );
    return row == null;
  }

  Future<void> signUp({
    required String username,
    required String email,
    required String password,
  }) async {
    await _run(
      () => _requireClient().auth.signUp(
        email: email,
        password: password,
        // 트리거가 이 값으로 profiles 행을 만듭니다.
        data: {'username': username},
      ),
    );
  }

  Future<void> signIn({
    required String username,
    required String password,
  }) async {
    final email = await _run(
      () => _requireClient().rpc(
        'email_for_username',
        params: {'p_username': username},
      ),
    );
    if (email is! String) {
      throw const AccountException('아이디 또는 비밀번호가 맞지 않아요.');
    }
    await _run(
      () => _requireClient().auth.signInWithPassword(
        email: email,
        password: password,
      ),
    );
  }

  Future<void> signOut() => _run(() => _requireClient().auth.signOut());

  /// Supabase 오류를 [AccountException]으로 바꿔 던집니다.
  Future<T> _run<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AccountException {
      rethrow;
    } on AuthException catch (error) {
      throw AccountException(describeAuthError(error));
    } on PostgrestException catch (error) {
      debugPrint('Supabase query failed: ${error.message}');
      // 함수가 아직 없으면(SQL 미실행) 원인을 알 수 있게 알려 줍니다.
      if (error.code == 'PGRST202') {
        throw const AccountException(
          '아이디 로그인 준비가 안 됐어요. supabase_setup.sql의 4번을 실행해 주세요.',
        );
      }
      throw const AccountException('서버에서 오류가 났어요. 잠시 후 다시 시도해 주세요.');
    } catch (error) {
      debugPrint('Account request failed: $error');
      throw const AccountException('인터넷 연결을 확인해 주세요.');
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
