import 'package:flutter/material.dart';

/// 제철밥상 색 팔레트 (라이트·다크)
///
/// 콘셉트: 따뜻한 베이지 바탕 + 둥근 크림 카드 + 차분한 세이지(주색).
/// 포인트는 살구색 조금. 농산물은 베이지, 수산물은 연하늘 타일로 구분.
/// 다크 모드는 거의 검정 바탕 + 짙은 회갈색 카드 + 밝은 세이지
///
/// 글자 색은 두 모드 모두 바탕 대비 WCAG AA(4.5:1) 이상,
/// 테두리·아이콘 같은 글자 아닌 요소는 3:1 이상으로 맞춤
/// (test/accessibility_test.dart 팔레트 대비 테스트로 확인)
///
/// 지금 모드 색은 [AppColors.dark]로 정해지고, 앱 맨 위
/// (`SeasonalTableApp`)가 설정·휴대폰 모드에 맞춰 바꿈
abstract final class AppColors {
  /// 지금 다크 모드인지. 바꾼 뒤엔 화면 전체를 다시 그려야 함
  static bool dark = false;

  static Palette get _c => dark ? Palette.dark : Palette.light;

  /// 모드 상관없이 특정 팔레트가 필요할 때 (테마 만들기, 테스트)
  static Palette paletteFor({required bool dark}) =>
      dark ? Palette.dark : Palette.light;

  // 주색: 세이지 초록
  static Color get primary => _c.primary; // 버튼·선택·강조
  static Color get onPrimary => _c.onPrimary; // 주색 위 글자·아이콘
  static Color get primaryDeep => _c.primaryDeep; // 연살구 위 글자

  // 예전 이름 쓰는 곳(오늘 표시 링 등)은 주색 그대로
  static Color get accent => _c.primary;

  // 바탕
  static Color get background => _c.background; // 화면 바탕
  static Color get card => _c.card; // 둥근 카드

  // 면 색
  static Color get surfaceSoft => _c.surfaceSoft; // 카드 안 옅은 면
  static Color get accentSoft => _c.accentSoft; // 연살구(농산물 타일·배지)
  static Color get accentSoftBorder => _c.accentSoftBorder;

  // 채운 버튼·MY 알림 카드·식단 결과 카드: 세이지 그라데이션 + 흰 글자
  // (이름은 예전 감빛 시절 그대로 warm)
  // 밝은 쪽도 흰 큰 글자가 읽히게 (흰 글자 대비 3.7:1, 큰 글자 기준 3:1 이상)
  static Color get warmStrong =>
      dark ? const Color(0xFF5F7553) : const Color(0xFF748B6A);
  static Color get warm =>
      dark ? const Color(0xFF4A5E40) : const Color(0xFF58704C);
  static Color get warmInk => const Color(0xFFFFFFFF);

  /// 세이지 카드 속 흰 배지·흰 버튼 위 진한 초록 글자. 바탕이 늘 흰색이라
  /// 다크 모드에서도 같은 색 (흰색 대비 8:1)
  static Color get warmDeep => const Color(0xFF3F5236);

  // 홈 "제철 식단 짜기" 강조 카드: 세이지 바탕 + 흰 글자, 흰 버튼 위 글자는 sageDeep
  static Color get sage =>
      dark ? const Color(0xFF4A5E40) : const Color(0xFF58704C);
  static Color get sageDeep => const Color(0xFF3F5236);

  // 홈 AI 셰프 카드: 베이지 바탕 + 진한 글자
  static Color get beige =>
      dark ? const Color(0xFF2E2A24) : const Color(0xFFE8DECF);
  static Color get beigeBorder =>
      dark ? const Color(0xFF4A443B) : const Color(0xFFD9CCB8);

  // 곧 끝나는 제철 카드: 연한 세이지 바탕 + 진한 글자
  static Color get sageSoft =>
      dark ? const Color(0xFF283024) : const Color(0xFFDDE5D4);

  // 살구 포인트 (D-10 배지)
  static Color get apricotSoft =>
      dark ? const Color(0xFF4A2E20) : const Color(0xFFF6D9C8);
  static Color get apricotInk =>
      dark ? const Color(0xFFF2B79A) : const Color(0xFF8A3F1C);

  static Color get neutralSoft => _c.neutralSoft; // 회색 배지·꺼진 달 칸

  // 수산물: 바다색
  static Color get sea => _c.sea;
  static Color get seaSoft => _c.seaSoft;

  // 요일·상태
  static Color get sunday => _c.sunday;
  static Color get saturday => _c.saturday;
  static Color get success => _c.success; // 연결됨 표시
  static Color get successDeep => _c.successDeep; // 연초록 배지 위 글자
  static Color get successSoft => _c.successSoft;

  // 가장 진한 색 ("지금 제철" 태그, 지도 정보 알약 등). 위 글자는 흰색
  static Color get ink => _c.ink;

  // 텍스트·아이콘
  static Color get textStrong => _c.textStrong; // 제목
  static Color get text => _c.text;
  static Color get textBody => _c.textBody; // 본문
  static Color get textMuted => _c.textMuted; // 설명
  static Color get textSubtle => _c.textSubtle; // 가장 옅은 글자
  static Color get icon => _c.icon;
  static Color get inactive => _c.inactive; // 비선택 탭 아이콘
  static Color get chevron => _c.chevron; // 장식용 화살표

  // 선
  static Color get border => _c.border; // 카드 테두리(장식)
  static Color get divider => _c.divider; // 가는 구분선
  static Color get borderStrong => _c.borderStrong; // 입력칸 테두리

  static Color get shadow => _c.shadow;

  // 지도
  static Color get mapWater => _c.mapWater;
  static Color get mapLand => _c.mapLand;
  static Color get mapLandEdge => _c.mapLandEdge;

  /// 수산물(바다색)인지 농산물(감빛)인지 구분
  static bool isSea(String category) => category == '수산물';

  /// 상세 화면 배지에 쓰는 큰 구분
  static String kindLabel(String category) => isSea(category) ? '수산물' : '농산물';

  /// 카테고리 대표색. 지도 핀 테두리·점처럼 글자 없이 쓰는 진한 색
  static Color category(String category) => isSea(category) ? sea : primary;

  /// 카테고리 아이콘 타일 배경 (연살구 / 연하늘)
  static Color categoryTile(String category) =>
      isSea(category) ? seaSoft : accentSoft;

  /// 타일 위 글자 색
  static Color categoryInk(String category) =>
      isSea(category) ? sea : primaryDeep;

  /// HTML(카카오 지도 핀)에 넣을 `#RRGGBB` 문자열
  static String hex(Color color) =>
      '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}';
}

/// 한 모드의 색 묶음
class Palette {
  const Palette({
    required this.primary,
    required this.onPrimary,
    required this.primaryDeep,
    required this.secondary,
    required this.background,
    required this.card,
    required this.surfaceSoft,
    required this.accentSoft,
    required this.accentSoftBorder,
    required this.neutralSoft,
    required this.sea,
    required this.seaSoft,
    required this.sunday,
    required this.saturday,
    required this.success,
    required this.successDeep,
    required this.successSoft,
    required this.ink,
    required this.textStrong,
    required this.text,
    required this.textBody,
    required this.textMuted,
    required this.textSubtle,
    required this.icon,
    required this.inactive,
    required this.chevron,
    required this.border,
    required this.divider,
    required this.borderStrong,
    required this.shadow,
    required this.mapWater,
    required this.mapLand,
    required this.mapLandEdge,
  });

  final Color primary;
  final Color onPrimary;
  final Color primaryDeep;
  final Color secondary;
  final Color background;
  final Color card;
  final Color surfaceSoft;
  final Color accentSoft;
  final Color accentSoftBorder;
  final Color neutralSoft;
  final Color sea;
  final Color seaSoft;
  final Color sunday;
  final Color saturday;
  final Color success;
  final Color successDeep;
  final Color successSoft;
  final Color ink;
  final Color textStrong;
  final Color text;
  final Color textBody;
  final Color textMuted;
  final Color textSubtle;
  final Color icon;
  final Color inactive;
  final Color chevron;
  final Color border;
  final Color divider;
  final Color borderStrong;
  final Color shadow;
  final Color mapWater;
  final Color mapLand;
  final Color mapLandEdge;

  /// 라이트: 베이지 바탕 + 크림 카드 + 세이지
  static const light = Palette(
    primary: Color(0xFF58704C), // 카드 5.4:1, 바탕 4.7:1
    onPrimary: Color(0xFFFFFFFF),
    primaryDeep: Color(0xFF3F5236),
    secondary: Color(0xFFA8B89A),
    background: Color(0xFFF3EEE6),
    card: Color(0xFFFFFDF9),
    surfaceSoft: Color(0xFFF8F4EE),
    accentSoft: Color(0xFFECE3D5),
    accentSoftBorder: Color(0xFFDDD0BD),
    neutralSoft: Color(0xFFECE6DC),
    sea: Color(0xFF1F57A8),
    seaSoft: Color(0xFFE3EDF9),
    sunday: Color(0xFFB8321A),
    saturday: Color(0xFF1B5B9B),
    success: Color(0xFF157F3D),
    successDeep: Color(0xFF116A32),
    successSoft: Color(0xFFE4F2E8),
    ink: Color(0xFF1C1B19),
    textStrong: Color(0xFF1C1B19),
    text: Color(0xFF2A2926),
    textBody: Color(0xFF3D3C38),
    textMuted: Color(0xFF5A5954),
    textSubtle: Color(0xFF6B6A63),
    icon: Color(0xFF4A4945),
    inactive: Color(0xFF8E8C86),
    chevron: Color(0xFFB5B3AD),
    border: Color(0xFFE5DDD0),
    divider: Color(0xFFEEE8DE),
    borderStrong: Color(0xFF8E8C86),
    shadow: Color(0x141C1B19),
    mapWater: Color(0xFFE6EFF6),
    mapLand: Color(0xFFFFFFFF),
    mapLandEdge: Color(0xFFC4CAD1),
  );

  /// 다크: 거의 검정 바탕 + 짙은 회갈색 카드 + 밝은 세이지
  static const dark = Palette(
    primary: Color(0xFFA9C29A), // 카드 위 8.5:1, 위 글자는 검정
    onPrimary: Color(0xFF141312),
    primaryDeep: Color(0xFFB8CFA8),
    secondary: Color(0xFF5F7553),
    background: Color(0xFF141312),
    card: Color(0xFF211F1D),
    surfaceSoft: Color(0xFF2A2826),
    accentSoft: Color(0xFF2A3125),
    accentSoftBorder: Color(0xFF3E4936),
    neutralSoft: Color(0xFF2C2A27),
    sea: Color(0xFF7FB0EE),
    seaSoft: Color(0xFF172538),
    sunday: Color(0xFFF07A5E),
    saturday: Color(0xFF7FB0EE),
    success: Color(0xFF5BC27F),
    successDeep: Color(0xFF7DD39A),
    successSoft: Color(0xFF163322),
    ink: Color(0xFF2A2725),
    textStrong: Color(0xFFF2F0EA),
    text: Color(0xFFE6E3DC),
    textBody: Color(0xFFD8D5CE),
    textMuted: Color(0xFFB3B0A8),
    textSubtle: Color(0xFF9C9992),
    icon: Color(0xFFC9C6BF),
    inactive: Color(0xFF8A877F),
    chevron: Color(0xFF6E6B65),
    border: Color(0xFF3A3835),
    divider: Color(0xFF2E2C29),
    borderStrong: Color(0xFF8A877F),
    shadow: Color(0x66000000),
    mapWater: Color(0xFF1B2633),
    mapLand: Color(0xFF2A2826),
    mapLandEdge: Color(0xFF4A5560),
  );
}

/// 카드 그림자 (지금 모드 색)
List<BoxShadow> get cardShadow => [
  BoxShadow(
    color: AppColors.shadow,
    blurRadius: 14,
    offset: const Offset(0, 4),
  ),
];

/// Material 위젯(버튼·스낵바 등) 기본 색. 라이트·다크 따로 만듦
ThemeData buildAppTheme({bool dark = false}) {
  final p = AppColors.paletteFor(dark: dark);
  final scheme = ColorScheme.fromSeed(
    seedColor: p.primary,
    primary: p.primary,
    onPrimary: p.onPrimary,
    secondary: p.secondary,
    tertiary: p.sea,
    surface: p.background,
    onSurface: p.textStrong,
    error: dark ? const Color(0xFFFF8A80) : const Color(0xFFB3261E),
    brightness: dark ? Brightness.dark : Brightness.light,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: p.background,
    useMaterial3: true,
    // 모든 Material 버튼 터치 영역을 48×48 이상으로
    materialTapTargetSize: MaterialTapTargetSize.padded,
    dividerColor: p.border,
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xFF3A3835) : p.ink,
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF3A3835) : p.ink,
        borderRadius: const BorderRadius.all(Radius.circular(8)),
      ),
      textStyle: const TextStyle(color: Colors.white, fontSize: 12),
    ),
  );
}
