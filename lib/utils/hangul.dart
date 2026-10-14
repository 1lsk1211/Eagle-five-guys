/// 한글 검색용 유틸.
///
/// 한글은 입력하는 동안 `삭` → `사고` → `사과`처럼 마지막 글자가 계속 바뀌므로
/// 글자 단위로 비교하면 중간 단계에서 결과가 사라집니다. 그래서 글자를 자모로
/// 풀어(`사과` → `ㅅㅏㄱㅗㅏ`) 비교합니다.
library;

const _syllableStart = 0xAC00;
const _syllableEnd = 0xD7A3;

const _initials = [
  'ㄱ', 'ㄲ', 'ㄴ', 'ㄷ', 'ㄸ', 'ㄹ', 'ㅁ', 'ㅂ', 'ㅃ', 'ㅅ', //
  'ㅆ', 'ㅇ', 'ㅈ', 'ㅉ', 'ㅊ', 'ㅋ', 'ㅌ', 'ㅍ', 'ㅎ',
];
const _medials = [
  'ㅏ', 'ㅐ', 'ㅑ', 'ㅒ', 'ㅓ', 'ㅔ', 'ㅕ', 'ㅖ', 'ㅗ', 'ㅗㅏ', //
  'ㅗㅐ', 'ㅗㅣ', 'ㅛ', 'ㅜ', 'ㅜㅓ', 'ㅜㅔ', 'ㅜㅣ', 'ㅠ', 'ㅡ', 'ㅡㅣ',
  'ㅣ',
];
const _finals = [
  '', 'ㄱ', 'ㄲ', 'ㄱㅅ', 'ㄴ', 'ㄴㅈ', 'ㄴㅎ', 'ㄷ', 'ㄹ', 'ㄹㄱ', //
  'ㄹㅁ', 'ㄹㅂ', 'ㄹㅅ', 'ㄹㅌ', 'ㄹㅍ', 'ㄹㅎ', 'ㅁ', 'ㅂ', 'ㅂㅅ', 'ㅅ',
  'ㅆ', 'ㅇ', 'ㅈ', 'ㅊ', 'ㅋ', 'ㅌ', 'ㅍ', 'ㅎ',
];

/// 낱자로 입력된 겹자모(`ㅘ`, `ㄳ`)를 키보드로 치는 순서대로 풉니다.
const _compoundJamo = {
  'ㅘ': 'ㅗㅏ', 'ㅙ': 'ㅗㅐ', 'ㅚ': 'ㅗㅣ', 'ㅝ': 'ㅜㅓ', 'ㅞ': 'ㅜㅔ', //
  'ㅟ': 'ㅜㅣ', 'ㅢ': 'ㅡㅣ', 'ㄳ': 'ㄱㅅ', 'ㄵ': 'ㄴㅈ', 'ㄶ': 'ㄴㅎ',
  'ㄺ': 'ㄹㄱ', 'ㄻ': 'ㄹㅁ', 'ㄼ': 'ㄹㅂ', 'ㄽ': 'ㄹㅅ', 'ㄾ': 'ㄹㅌ',
  'ㄿ': 'ㄹㅍ', 'ㅀ': 'ㄹㅎ', 'ㅄ': 'ㅂㅅ',
};

/// 두벌식 자판에서 영문 키가 가리키는 자모. 한/영 전환 없이 친 `tkrhk`를
/// `사과`로 찾을 때 씁니다.
const _dubeolsik = {
  'q': 'ㅂ', 'w': 'ㅈ', 'e': 'ㄷ', 'r': 'ㄱ', 't': 'ㅅ', 'y': 'ㅛ', //
  'u': 'ㅕ', 'i': 'ㅑ', 'o': 'ㅐ', 'p': 'ㅔ', 'a': 'ㅁ', 's': 'ㄴ',
  'd': 'ㅇ', 'f': 'ㄹ', 'g': 'ㅎ', 'h': 'ㅗ', 'j': 'ㅓ', 'k': 'ㅏ',
  'l': 'ㅣ', 'z': 'ㅋ', 'x': 'ㅌ', 'c': 'ㅊ', 'v': 'ㅍ', 'b': 'ㅠ',
  'n': 'ㅜ', 'm': 'ㅡ', 'Q': 'ㅃ', 'W': 'ㅉ', 'E': 'ㄸ', 'R': 'ㄲ',
  'T': 'ㅆ', 'O': 'ㅒ', 'P': 'ㅖ',
};

final _latinOnly = RegExp(r'^[a-zA-Z]+$');
final _consonantsOnly = RegExp(r'^[ㄱ-ㅎ]+$');

/// 한글 음절을 자모로 풉니다. `사과` → `ㅅㅏㄱㅗㅏ`. 한글이 아닌 글자는 그대로입니다.
String decomposeHangul(String text) {
  final buffer = StringBuffer();
  for (final char in text.split('')) {
    final code = char.codeUnitAt(0);
    if (code >= _syllableStart && code <= _syllableEnd) {
      final index = code - _syllableStart;
      buffer
        ..write(_initials[index ~/ 588])
        ..write(_medials[index % 588 ~/ 28])
        ..write(_finals[index % 28]);
    } else {
      buffer.write(_compoundJamo[char] ?? char);
    }
  }
  return buffer.toString();
}

/// 음절마다 초성만 남깁니다. `사과` → `ㅅㄱ`.
String hangulInitials(String text) => text.split('').map((char) {
  final code = char.codeUnitAt(0);
  if (code < _syllableStart || code > _syllableEnd) return char;
  return _initials[(code - _syllableStart) ~/ 588];
}).join();

/// 한글을 고려해 비교하는 검색어.
///
/// - 입력 중인 글자도 맞춥니다: `삭`, `사고` → `사과`
/// - 자음만 입력하면 초성으로 찾습니다: `ㅅㄱ` → `사과`
/// - 한/영 전환 없이 친 영문도 맞춥니다: `tkrhk` → `사과`
/// - 띄어쓰기와 영문 대소문자는 무시합니다.
class HangulQuery {
  factory HangulQuery(String query) {
    var text = query.replaceAll(RegExp(r'\s+'), '');
    if (_latinOnly.hasMatch(text)) {
      text = text
          .split('')
          .map((key) => _dubeolsik[key] ?? _dubeolsik[key.toLowerCase()]!)
          .join();
    }
    final key = decomposeHangul(text.toLowerCase());
    return HangulQuery._(key, initialsOnly: _consonantsOnly.hasMatch(key));
  }

  const HangulQuery._(this._key, {required this.initialsOnly});

  final String _key;

  /// 자음만 입력해 초성으로 비교하는지 여부.
  final bool initialsOnly;

  bool get isEmpty => _key.isEmpty;

  bool matches(String text) => _keyOf(text).contains(_key);

  bool isPrefixOf(String text) => _keyOf(text).startsWith(_key);

  bool isExactly(String text) => _keyOf(text) == _key;

  String _keyOf(String text) {
    final compact = text.replaceAll(RegExp(r'\s+'), '').toLowerCase();
    return initialsOnly ? hangulInitials(compact) : decomposeHangul(compact);
  }
}
