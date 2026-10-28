import 'package:flutter/material.dart';

/// 제철밥상 컬러 팔레트 (디자인 시안 `제철밥상.pdf` 기준).
///
/// 콘셉트: 흰 바탕에 따뜻한 회백색 면을 깔고, 잘 익은 감빛 주황을 주색으로
/// 씁니다. 농산물은 연살구, 수산물은 연하늘 타일로 구분합니다.
/// 글자에 쓰는 색은 모두 흰 바탕에서 WCAG AA(4.5:1) 이상, 테두리·아이콘처럼
/// 글자가 아닌 UI 요소는 3:1 이상이 되도록 맞췄습니다(괄호 안은 흰 바탕 기준).
abstract final class AppColors {
  // 주색 — 감빛 주황
  static const primary = Color(0xFFC3410D); // (5.1:1) 버튼·선택·강조
  static const primaryDeep = Color(0xFFA8380B); // (6.3:1) 연살구 위 글자
  static const secondary = Color(0xFFE8A27C); // 장식용(글자에 쓰지 않음)

  // 포인트 — 이전 이름을 쓰는 곳(오늘 표시 링 등)은 주색을 그대로 씁니다.
  static const accent = primary;
  static const accentDeep = primaryDeep;

  // 바탕
  static const background = Colors.white;

  // 면 색
  static const surfaceSoft = Color(0xFFF4F3EE); // 따뜻한 회백색 카드·섹션 바탕
  static const accentSoft = Color(0xFFFBE9DF); // 연살구(농산물 타일·배지)
  static const accentSoftBorder = Color(0xFFF3D3C2);
  static const accentTile = Color(0xFFF8DDCD);
  static const neutralSoft = Color(0xFFEEEBE4); // 회색 배지·꺼진 달 칸

  // 수산물 — 바다색
  static const sea = Color(0xFF1F57A8); // (7:1)
  static const seaSoft = Color(0xFFE3EDF9);

  // 요일·상태
  static const sunday = Color(0xFFB8321A); // (6:1)
  static const saturday = Color(0xFF1B5B9B); // (7:1)
  static const success = Color(0xFF157F3D); // (5.1:1) 연결됨 표시

  // 텍스트·아이콘
  static const textStrong = Color(0xFF1C1B19); // (17:1) 제목
  static const text = Color(0xFF2A2926);
  static const textBody = Color(0xFF3D3C38);
  static const textMuted = Color(0xFF5A5954); // (7:1) 설명
  static const textSubtle = Color(0xFF6E6D69); // (5.2:1) 가장 옅은 글자
  static const icon = Color(0xFF4A4945);
  static const inactive = Color(0xFF8E8C86); // (3.4:1) 비선택 탭 아이콘
  static const chevron = Color(0xFFB5B3AD); // 장식용 화살표(정보 없음)

  // 선
  static const border = Color(0xFFE3E1DA); // 카드 테두리·구분선(장식)
  static const divider = Color(0xFFEDEBE6); // 섹션 사이 가는 선
  static const borderStrong = Color(0xFF8E8C86); // (3.4:1) 입력칸 테두리

  static const shadow = Color(0x141C1B19);

  // 지도
  static const mapWater = Color(0xFFE6EFF6);
  static const mapLandEdge = Color(0xFFC4CAD1);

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

const cardShadow = [
  BoxShadow(color: AppColors.shadow, blurRadius: 14, offset: Offset(0, 4)),
];

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    primary: AppColors.primary,
    onPrimary: Colors.white,
    secondary: AppColors.secondary,
    tertiary: AppColors.sea,
    surface: AppColors.background,
    onSurface: AppColors.textStrong,
    error: const Color(0xFFB3261E),
    brightness: Brightness.light,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    useMaterial3: true,
    // 모든 Material 버튼의 터치 영역을 48×48 이상으로 유지합니다.
    materialTapTargetSize: MaterialTapTargetSize.padded,
    dividerColor: AppColors.border,
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.textStrong,
      contentTextStyle: TextStyle(color: Colors.white, fontSize: 14),
    ),
    tooltipTheme: const TooltipThemeData(
      decoration: BoxDecoration(
        color: AppColors.textStrong,
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      textStyle: TextStyle(color: Colors.white, fontSize: 12),
    ),
  );
}
