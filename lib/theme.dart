import 'package:flutter/material.dart';

/// 제철밥상 컬러 팔레트.
///
/// 콘셉트: "갓 딴 채소처럼 산뜻한 제철 밥상". 아주 옅은 새싹빛 바탕 위에
/// 흰 카드를 올리고, 깊은 솔잎 초록을 주색으로, 잘 익은 감빛 주황을 포인트로
/// 씁니다. 글자에 쓰는 색은 모두
/// 흰 바탕·앱 바탕에서 WCAG AA(4.5:1) 이상, 테두리·아이콘처럼 글자가 아닌
/// UI 요소는 3:1 이상이 되도록 맞췄습니다(괄호 안은 흰 바탕 기준 대비).
abstract final class AppColors {
  // 주색 — 솔잎 초록
  static const primary = Color(0xFF2D6A3E); // (6.5:1) 버튼·선택·강조 글자
  static const primaryDeep = Color(0xFF1F4D2C); // (9.7:1) 그라데이션 시작·눌림
  static const secondary = Color(0xFF7FA86A); // 장식용 연두(글자에 쓰지 않음)

  // 포인트 — 감빛 주황
  static const accent = Color(0xFFD9733A); // (3.3:1) 오늘 표시 링 등 비글자 요소
  static const accentDeep = Color(0xFFA9502A); // (5.4:1) 주황 글자가 필요할 때

  // 바탕
  static const background = Color(0xFFF2F6F0); // 새싹빛 미색 앱 바탕

  // 연한 면 색
  static const surfaceSoft = Color(0xFFE5EFE1); // 연초록 칩·선택 배경
  static const accentSoft = Color(0xFFFBEEE3); // 연감빛 카드 배경
  static const accentSoftBorder = Color(0xFFF1D9C4);
  static const accentTile = Color(0xFFF7DFCB); // 연감빛 카드 안 이모지 타일
  static const neutralSoft = Color(0xFFEFECE4); // 회색 배지 배경

  // 텍스트·아이콘
  static const textStrong = Color(0xFF1B2A21); // (15:1) 제목
  static const text = Color(0xFF26372C); // (12.4:1)
  static const textBody = Color(0xFF384740); // (9.8:1) 본문
  static const textMuted = Color(0xFF566259); // (6.4:1) 설명
  static const textSubtle = Color(0xFF626C63); // (5.5:1) 가장 옅은 글자
  static const icon = Color(0xFF4D5C52); // (7.1:1)
  static const inactive = Color(0xFF7A857B); // (3.8:1) 비선택 탭 아이콘
  static const chevron = Color(0xFF9AA39A); // 장식용 화살표(정보 없음)

  // 선
  static const border = Color(0xFFE6E2D7); // 카드 구분선(장식)
  static const borderStrong = Color(0xFF838C81); // (3.5:1) 입력칸 테두리

  static const shadow = Color(0x140F2A1A);

  /// 카테고리 대표색. 지도 핀 바탕처럼 글자 없이 쓰는 색이라 채도를 낮춰
  /// 서로 어울리게 맞췄습니다.
  static Color category(String category) => switch (category) {
    '과일' => const Color(0xFFF0A866),
    '채소' => const Color(0xFFA3C585),
    '수산물' => const Color(0xFF8DBEDA),
    '축산물' => const Color(0xFFE8A99E),
    '곡물' => const Color(0xFFDDC284),
    '버섯' => const Color(0xFFC4A68E),
    _ => const Color(0xFFC9CFC4),
  };

  /// 카테고리 아이콘 타일 배경(아주 연한 톤).
  static Color categoryTile(String category) => switch (category) {
    '과일' => const Color(0xFFFCEEDD),
    '채소' => const Color(0xFFEAF2E1),
    '수산물' => const Color(0xFFE5F0F6),
    '축산물' => const Color(0xFFFAE9E5),
    '곡물' => const Color(0xFFF7F0DD),
    '버섯' => const Color(0xFFF3ECE5),
    _ => const Color(0xFFF0F0EA),
  };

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
    tertiary: AppColors.accent,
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
