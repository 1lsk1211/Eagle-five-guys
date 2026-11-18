import 'package:flutter/material.dart';

import '../data/account.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'privacy_screen.dart';

/// 로그인과 회원가입을 위쪽 탭으로 바꾸는 화면. 성공하면 닫힘
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.account});

  final Account account;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _signUpMode = false;
  bool _busy = false;
  String? _message;
  bool _messageIsError = true;

  /// 중복 확인을 통과한 아이디. 입력이 바뀌면 다시 확인해야 함
  String? _checkedUsername;

  @override
  void dispose() {
    _username.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _setMode(bool signUp) => setState(() {
    _signUpMode = signUp;
    _message = null;
  });

  void _show(String message, {bool error = true}) => setState(() {
    _message = message;
    _messageIsError = error;
  });

  Future<void> _guard(Future<void> Function() action) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
    } on AccountException catch (error) {
      if (mounted) _show(error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkUsername() async {
    final username = _username.text.trim();
    if (validateUsername(username) case final problem?) return _show(problem);
    await _guard(() async {
      final available = await widget.account.isUsernameAvailable(username);
      if (!mounted) return;
      if (available) {
        _checkedUsername = username;
        _show('사용할 수 있는 아이디예요.', error: false);
      } else {
        _checkedUsername = null;
        _show('이미 사용 중인 아이디예요.');
      }
    });
  }

  Future<void> _submit() async {
    final username = _username.text.trim();
    final email = _email.text.trim();
    final password = _password.text;

    final problem = _signUpMode
        ? validateUsername(username) ??
              (_checkedUsername == username ? null : '아이디 중복 확인을 먼저 해 주세요.') ??
              validateEmail(email) ??
              validatePassword(password)
        : (username.isEmpty || password.isEmpty ? '아이디와 비밀번호를 입력해 주세요.' : null);
    if (problem != null) return _show(problem);

    await _guard(() async {
      if (_signUpMode) {
        await widget.account.signUp(
          username: username,
          email: email,
          password: password,
        );
      } else {
        await widget.account.signIn(username: username, password: password);
      }
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(_signUpMode ? '가입을 환영해요!' : '로그인했어요.')),
        );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          _signUpMode ? '회원가입' : '로그인',
          style: TextStyle(
            color: AppColors.textStrong,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      // 비밀번호 관리자가 아이디·비밀번호를 한 번에 채울 수 있게
      body: AutofillGroup(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('로그인')),
                ButtonSegment(value: true, label: Text('회원가입')),
              ],
              selected: {_signUpMode},
              showSelectedIcon: false,
              onSelectionChanged: _busy
                  ? null
                  : (value) => _setMode(value.first),
            ),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _field(
                    controller: _username,
                    label: '아이디',
                    helper: _signUpMode ? '4~20자' : null,
                    icon: Icons.person_outline_rounded,
                    autofill: _signUpMode
                        ? AutofillHints.newUsername
                        : AutofillHints.username,
                    onChanged: (_) => _checkedUsername = null,
                  ),
                ),
                if (_signUpMode) ...[
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _busy ? null : _checkUsername,
                    style: OutlinedButton.styleFrom(
                      // 입력칸(56)과 높이 맞춤
                      minimumSize: const Size(0, 56),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('중복 확인'),
                  ),
                ],
              ],
            ),
            if (_signUpMode) ...[
              const SizedBox(height: 10),
              _field(
                controller: _email,
                label: '이메일',
                icon: Icons.mail_outline_rounded,
                keyboardType: TextInputType.emailAddress,
                autofill: AutofillHints.email,
              ),
            ],
            const SizedBox(height: 10),
            _field(
              controller: _password,
              label: '비밀번호',
              helper: _signUpMode ? '8자 이상' : null,
              icon: Icons.lock_outline_rounded,
              obscure: true,
              autofill: _signUpMode
                  ? AutofillHints.newPassword
                  : AutofillHints.password,
              onSubmitted: (_) => _submit(),
            ),
            // 오류·안내 문구는 나타나는 순간 스크린리더가 읽게 liveRegion으로
            if (_message case final message?) ...[
              const SizedBox(height: 12),
              Semantics(
                container: true,
                liveRegion: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      _messageIsError
                          ? Icons.error_outline_rounded
                          : Icons.check_circle_outline_rounded,
                      size: 18,
                      color: _messageIsError
                          ? Theme.of(context).colorScheme.error
                          : AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        message,
                        style: TextStyle(
                          color: _messageIsError
                              ? Theme.of(context).colorScheme.error
                              : AppColors.primary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _busy
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.onPrimary,
                      ),
                    )
                  : Text(
                      _signUpMode ? '가입하기' : '로그인',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
            ),
            if (_signUpMode) ...[
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(builder: (_) => const PrivacyScreen()),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textMuted,
                    minimumSize: const Size(0, kMinTapSize),
                  ),
                  child: const Text('가입하면 개인정보 처리방침에 동의하게 돼요 (보기)'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 이름(label)은 입력 중에도 위에 남고, 규칙(helper)은 칸 아래 항상 보임.
  /// placeholder만 쓰면 입력 시작할 때 둘 다 사라짐
  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? helper,
    String? autofill,
    bool obscure = false,
    TextInputType? keyboardType,
    ValueChanged<String>? onChanged,
    ValueChanged<String>? onSubmitted,
  }) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: AppColors.borderStrong),
    );
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      autocorrect: false,
      enableSuggestions: !obscure,
      autofillHints: autofill == null ? null : [autofill],
      enabled: !_busy,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: AppColors.textMuted, fontSize: 14),
        floatingLabelStyle: TextStyle(
          color: AppColors.primary,
          fontWeight: FontWeight.w700,
        ),
        helperText: helper,
        helperStyle: TextStyle(color: AppColors.textSubtle, fontSize: 12),
        prefixIcon: Icon(icon, color: AppColors.icon, size: 20),
        filled: true,
        fillColor: AppColors.card,
        border: border,
        enabledBorder: border,
        disabledBorder: border.copyWith(
          borderSide: BorderSide(color: AppColors.border),
        ),
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: AppColors.primary, width: 2),
        ),
      ),
    );
  }
}
