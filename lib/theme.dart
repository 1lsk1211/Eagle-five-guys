import 'package:flutter/material.dart';

/// 제철밥상 컬러 팔레트 (라이트·다크).
///
/// 콘셉트: 연회색 바탕 위에 흰 둥근 카드를 올리고, 잘 익은 감빛 주황을 주색으로
/// 씁니다. 농산물은 연살구, 수산물은 연하늘 타일로 구분합니다.
/// 다크 모드는 거의 검정 바탕에 짙은 회갈색 카드, 감빛은 조금 밝게 씁니다.
///
/// 글자에 쓰는 색은 두 모드 모두 쓰이는 바탕에서 WCAG AA(4.5:1) 이상,
/// 테두리·아이콘처럼 글자가 아닌 UI 요소는 3:1 이상이 되도록 맞췄습니다.
/// (test/accessibility_test.dart의 팔레트 대비 테스트로 확인합니다.)
///
/// 지금 모드의 색은 [AppColors.dark]에 따라 정해지며, 앱 맨 위
/// (`SeasonalTableApp`)가 설정·휴대폰 모드에 맞춰 바꿉니다.
abstract final class AppColors {
  /// 지금 다크 모드인지. 바꾼 뒤에는 화면 전체를 다시 그려야 합니다.
  static bool dark = false;

  static Palette get _c => dark ? Palette.dark : Palette.light;

  /// 모드와 상관없이 특정 팔레트가 필요할 때(테마 만들기, 테스트).
  static Palette paletteFor({required bool dark}) =>
      dark ? Palette.dark : Palette.light;

  // 주색 — 감빛 주황
  static Color get primary => _c.primary; // 버튼·선택·강조
  static Color get onPrimary => _c.onPrimary; // 주색 위 글자·아이콘
  static Color get primaryDeep => _c.primaryDeep; // 연살구 위 글자
  static Color get secondary => _c.secondary; // 장식용

  // 이전 이름을 쓰는 곳(오늘 표시 링 등)은 주색을 그대로 씁니다.
  static Color get accent => _c.primary;
  static Color get accentDeep => _c.primaryDeep;

  // 바탕
  static Color get background => _c.background; // 화면 바탕
  static Color get card => _c.card; // 둥근 카드

  // 면 색
  static Color get surfaceSoft => _c.surfaceSoft; // 카드 안 옅은 면
  static Color get accentSoft => _c.accentSoft; // 연살구(농산물 타일·배지)
  static Color get accentSoftBorder => _c.accentSoftBorder;
  // 홈 강조 카드(AI 도우미·곧 끝나는 제철): MY 알림 카드처럼 감빛 그라데이션 + 흰 글자.
  static Color get warmStrong =>
      dark ? const Color(0xFFA35F3C) : const Color(0xFFD98E63);
  static Color get warm =>
      dark ? const Color(0xFF8A3F1C) : const Color(0xFFB85529);
  static Color get warmInk => const Color(0xFFFFFFFF);
  static Color get accentTile => _c.accentTile; // 어두운 카드 위 연살구 글자
  static Color get neutralSoft => _c.neutralSoft; // 회색 배지·꺼진 달 칸

  // 수산물 — 바다색
  static Color get sea => _c.sea;
  static Color get seaSoft => _c.seaSoft;

  // 요일·상태
  static Color get sunday => _c.sunday;
  static Color get saturday => _c.saturday;
  static Color get success => _c.success; // 연결됨 표시
  static Color get successDeep => _c.successDeep; // 연초록 배지 위 글자
  static Color get successSoft => _c.successSoft;

  // 강조용 어두운 카드(AI 도우미 등). 두 모드 모두 어두워서 위 글자는 흰색.
  static Color get ink => _c.ink;
  static Color get inkWarm => _c.inkWarm;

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

  /// 수산물인지(바다색) 아닌지(농산물, 감빛)로 나눕니다.
  static bool isSea(String category) => category == '수산물';

  /// 상세 화면 배지에 쓰는 큰 구분.
  static String kindLabel(String category) => isSea(category) ? '수산물' : '농산물';

  /// 카테고리 대표색. 지도 핀 테두리·점처럼 글자 없이 쓰는 진한 색입니다.
  static Color category(String category) => isSea(category) ? sea : primary;

  /// 카테고리 아이콘 타일 배경(연살구 / 연하늘).
  static Color categoryTile(String category) =>
      isSea(category) ? seaSoft : accentSoft;

  /// 타일 위에 올리는 글자 색.
  static Color categoryInk(String category) =>
      isSea(category) ? sea : primaryDeep;

  /// HTML(카카오 지도 핀)에 넣을 `#RRGGBB` 문자열.
  static String hex(Color color) =>
      '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}';
}

/// 한 모드의 색 묶음.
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
    required this.accentTile,
    required this.neutralSoft,
    required this.sea,
    required this.seaSoft,
    required this.sunday,
    required this.saturday,
    required this.success,
    required this.successDeep,
    required this.successSoft,
    required this.ink,
    required this.inkWarm,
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
  final Color accentTile;
  final Color neutralSoft;
  final Color sea;
  final Color seaSoft;
  final Color sunday;
  final Color saturday;
  final Color success;
  final Color successDeep;
  final Color successSoft;
  final Color ink;
  final Color inkWarm;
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

  /// 라이트 — 연회색 바탕 + 흰 카드 + 감빛.
  static const light = Palette(
    primary: Color(0xFFC3410D), // 흰 바탕 5.1:1
    onPrimary: Color(0xFFFFFFFF),
    primaryDeep: Color(0xFFA8380B),
    secondary: Color(0xFFE8A27C),
    background: Color(0xFFF2F1ED),
    card: Color(0xFFFFFFFF),
    surfaceSoft: Color(0xFFF4F3EE),
    accentSoft: Color(0xFFFBE9DF),
    accentSoftBorder: Color(0xFFF3D3C2),
    accentTile: Color(0xFFF8DDCD),
    neutralSoft: Color(0xFFEEEBE4),
    sea: Color(0xFF1F57A8),
    seaSoft: Color(0xFFE3EDF9),
    sunday: Color(0xFFB8321A),
    saturday: Color(0xFF1B5B9B),
    success: Color(0xFF157F3D),
    successDeep: Color(0xFF116A32),
    successSoft: Color(0xFFE4F2E8),
    ink: Color(0xFF1C1B19),
    inkWarm: Color(0xFF5A2410),
    textStrong: Color(0xFF1C1B19),
    text: Color(0xFF2A2926),
    textBody: Color(0xFF3D3C38),
    textMuted: Color(0xFF5A5954),
    textSubtle: Color(0xFF6E6D69),
    icon: Color(0xFF4A4945),
    inactive: Color(0xFF8E8C86),
    chevron: Color(0xFFB5B3AD),
    border: Color(0xFFE3E1DA),
    divider: Color(0xFFEDEBE6),
    borderStrong: Color(0xFF8E8C86),
    shadow: Color(0x141C1B19),
    mapWater: Color(0xFFE6EFF6),
    mapLand: Color(0xFFFFFFFF),
    mapLandEdge: Color(0xFFC4CAD1),
  );

  /// 다크 — 거의 검정 바탕 + 짙은 회갈색 카드 + 조금 밝은 감빛.
  static const dark = Palette(
    primary: Color(0xFFEA7A44), // 카드 위 5.8:1, 위 글자는 검정
    onPrimary: Color(0xFF141312),
    primaryDeep: Color(0xFFF09A6E),
    secondary: Color(0xFF9C5A38),
    background: Color(0xFF141312),
    card: Color(0xFF211F1D),
    surfaceSoft: Color(0xFF2A2826),
    accentSoft: Color(0xFF3B2418),
    accentSoftBorder: Color(0xFF553324),
    accentTile: Color(0xFFF8DDCD),
    neutralSoft: Color(0xFF2C2A27),
    sea: Color(0xFF7FB0EE),
    seaSoft: Color(0xFF172538),
    sunday: Color(0xFFF07A5E),
    saturday: Color(0xFF7FB0EE),
    success: Color(0xFF5BC27F),
    successDeep: Color(0xFF7DD39A),
    successSoft: Color(0xFF163322),
    ink: Color(0xFF2A2725),
    inkWarm: Color(0xFF4A1E0C),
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

/// 카드 그림자(지금 모드 색).
List<BoxShadow> get cardShadow => [
  BoxShadow(
    color: AppColors.shadow,
    blurRadius: 14,
    offset: const Offset(0, 4),
  ),
];

/// Material 위젯(버튼·스낵바 등)의 기본 색. 라이트와 다크를 따로 만듭니다.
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
    // 모든 Material 버튼의 터치 영역을 48×48 이상으로 유지합니다.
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
