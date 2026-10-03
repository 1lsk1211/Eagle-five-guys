import 'package:flutter/material.dart';

/// 제철밥상 컬러 팔레트 (디자인 시안 `제철밥상.png` 기준).
abstract final class AppColors {
  // 시안 메인 컬러
  static const primary = Color(0xFF2E7D32); // 메인 그린
  static const secondary = Color(0xFFA7C957); // 보조 그린
  static const accent = Color(0xFFFFC567); // 포인트 옐로우
  static const background = Color(0xFFFAF8F3); // 배경

  // 연한 면 색
  static const surfaceSoft = Color(0xFFEAF4DC); // 연초록 칩·선택 배경
  static const accentSoft = Color(0xFFFFF5E0); // 연노랑 카드 배경

  // 텍스트·아이콘
  static const textStrong = Color(0xFF1F3D2B);
  static const text = Color(0xFF2B4A35);
  static const textBody = Color(0xFF3F5446);
  static const textMuted = Color(0xFF6E7B70);
  static const textSubtle = Color(0xFF8F9A8E);
  static const icon = Color(0xFF5E7263);
  static const chevron = Color(0xFFB3BBB0);
  static const inactive = Color(0xFFA3ADA2);

  static const border = Color(0xFFECE9DF);
  static const shadow = Color(0x120F3220);

  static Color category(String category) => switch (category) {
    '과일' => const Color(0xFFFFB547),
    '채소' => secondary,
    '수산물' => const Color(0xFF8EC5E6),
    '축산물' => const Color(0xFFF2A7A0),
    '곡물' => const Color(0xFFE3C98A),
    '버섯' => const Color(0xFFC9A98C),
    _ => const Color(0xFFCCD5C8),
  };

  static Color categoryTile(String category) => switch (category) {
    '과일' => const Color(0xFFFFF3DC),
    '채소' => const Color(0xFFEEF6E0),
    '수산물' => const Color(0xFFE6F3FA),
    '축산물' => const Color(0xFFFCEBE8),
    '곡물' => const Color(0xFFFAF3E0),
    '버섯' => const Color(0xFFF5EDE6),
    _ => const Color(0xFFF2F2EC),
  };
}

const cardShadow = [
  BoxShadow(color: AppColors.shadow, blurRadius: 12, offset: Offset(0, 4)),
];

ThemeData buildAppTheme() {
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      secondary: AppColors.secondary,
      tertiary: AppColors.accent,
      surface: AppColors.background,
      brightness: Brightness.light,
    ),
    scaffoldBackgroundColor: AppColors.background,
    useMaterial3: true,
  );
}
