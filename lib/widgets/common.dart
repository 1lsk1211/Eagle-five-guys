import 'package:flutter/material.dart';

import '../theme.dart';

/// 손가락으로 누르기 편한 최소 크기 (Android 48dp, iOS 44pt 중 큰 쪽)
const double kMinTapSize = 48;

/// 화면 아래 떠 있는 메뉴 바 높이
const double kFloatingNavHeight = 64;

/// 떠 있는 메뉴 바에 마지막 항목이 안 가려지게 목록 맨 아래 두는 여백
/// (바 높이 + 아래 띄움 + 여유)
const double kFloatingNavSpace = kFloatingNavHeight + 12 + 20;

class SectionTitle extends StatelessWidget {
  const SectionTitle({
    super.key,
    required this.title,
    this.icon,
    this.action,
    this.onAction,
  });

  final String title;

  /// 제목 앞에 붙는 초록 아이콘
  final IconData? icon;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (icon != null) ...[
          Icon(icon, color: AppColors.primary, size: 18),
          const SizedBox(width: 6),
        ],
        Expanded(
          child: Semantics(
            container: true,
            header: true,
            child: Text(
              title,
              style: TextStyle(
                color: AppColors.textStrong,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ),
        ),
        if (action != null)
          Semantics(
            container: true,
            button: true,
            label: '$title $action',
            excludeSemantics: true,
            onTap: onAction,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onAction,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: kMinTapSize,
                  minHeight: kMinTapSize,
                ),
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        action!,
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: AppColors.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class PageTitle extends StatelessWidget {
  const PageTitle({
    super.key,
    required this.title,
    required this.subtitle,
    this.semanticsLabel,
  });

  final String title;
  final String subtitle;

  /// 제목 글자와 다르게 읽혀야 할 때 (예: "MY" → "내 정보")
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          container: true,
          header: true,
          child: Text(
            title,
            semanticsLabel: semanticsLabel,
            style: TextStyle(
              color: AppColors.textStrong,
              fontSize: 25,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          style: TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
      ],
    );
  }
}

/// 아이콘(또는 이모지) + 제목 + 설명 + 화살표로 된 목록 행
///
/// [leading]은 장식이라 스크린리더에서 안 읽음 (이모지가
/// "빨간 사과"처럼 읽혀서 이름과 겹치지 않게)
class InfoRow extends StatelessWidget {
  const InfoRow({
    super.key,
    required this.leading,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.trailing,
    this.subtitleMaxLines = 2,
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final int subtitleMaxLines;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.card,
        // 바탕 위에서도 카드가 구분되게
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          container: true,
          button: onTap != null,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  ExcludeSemantics(child: leading),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            color: AppColors.text,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          maxLines: subtitleMaxLines,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  trailing ??
                      ExcludeSemantics(
                        child: Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.chevron,
                        ),
                      ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 선택할 수 있는 알약 모양 칩. 보이는 높이는 작아도 누르는 영역은
/// [kMinTapSize] 이상이고, 스크린리더에 "선택됨" 상태를 알려 줌
class SelectChip extends StatelessWidget {
  const SelectChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.semanticsLabel,
    this.elevated = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// 화면 글자와 다르게 읽혀야 할 때 (예: "과일 필터")
  final String? semanticsLabel;

  /// 지도 위처럼 바탕과 구분되게 그림자를 줄 때
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: semanticsLabel,
      excludeSemantics: semanticsLabel != null,
      onTap: semanticsLabel != null ? onTap : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: kMinTapSize,
            minHeight: kMinTapSize,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: selected ? AppColors.primary : AppColors.card,
                borderRadius: BorderRadius.circular(100),
                boxShadow: elevated ? cardShadow : null,
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? AppColors.onPrimary : AppColors.textMuted,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 섹션 사이 가는 가로선. 화면이 한 덩어리로 안 보이게 나눔
class SectionDivider extends StatelessWidget {
  const SectionDivider({super.key, this.space = 28});

  /// 선 위아래 여백까지 합친 높이
  final double space;

  @override
  Widget build(BuildContext context) {
    return Divider(height: space, thickness: 1, color: AppColors.divider);
  }
}

/// 연회색 바탕 위에 올리는 둥근 카드 (대시보드 스타일 기본 단위)
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// 카드 색. 없으면 지금 모드의 카드 색
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? AppColors.card,
        borderRadius: BorderRadius.circular(22),
      ),
      child: child,
    );
  }
}

/// 카드 오른쪽 위 동그란 `↗` 버튼. 보이는 원은 32, 누르는 영역은 48
class CircleArrowButton extends StatelessWidget {
  const CircleArrowButton({
    super.key,
    required this.tooltip,
    required this.onPressed,
    this.icon = Icons.north_east_rounded,
    this.dark = false,
  });

  final String tooltip;
  final VoidCallback onPressed;
  final IconData icon;

  /// 어두운 카드 위에 놓일 때
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 16),
      style: IconButton.styleFrom(
        foregroundColor: dark ? Colors.white : AppColors.textStrong,
        fixedSize: const Size(32, 32),
        minimumSize: const Size(32, 32),
        padding: EdgeInsets.zero,
        side: BorderSide(
          color: dark ? const Color(0x52FFFFFF) : AppColors.border,
        ),
      ),
    );
  }
}

/// 날짜를 멀리 옮겼을 때 오늘로 돌아가는 작은 알약 버튼
class TodayButton extends StatelessWidget {
  const TodayButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    // 보이는 알약은 32 높이, 누르는 영역은 위아래 투명 여백까지 48
    return Semantics(
      container: true,
      button: true,
      label: '오늘로 돌아가기',
      excludeSemantics: true,
      onTap: onPressed,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: kMinTapSize,
            minWidth: kMinTapSize,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Material(
              color: AppColors.accentSoft,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: onPressed,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.today_rounded,
                        size: 15,
                        color: AppColors.primaryDeep,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '오늘',
                        style: TextStyle(
                          color: AppColors.primaryDeep,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

void showComingSoon(BuildContext context) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(content: Text('준비 중인 기능이에요.')));
}
