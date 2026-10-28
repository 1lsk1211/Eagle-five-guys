import 'package:flutter/material.dart';

import '../theme.dart';

/// 손가락으로 누르기 편한 최소 크기(Android 48dp, iOS 44pt 중 큰 쪽).
const double kMinTapSize = 48;

class SectionTitle extends StatelessWidget {
  const SectionTitle({
    super.key,
    required this.title,
    this.icon,
    this.action,
    this.onAction,
  });

  final String title;

  /// 제목 앞에 붙는 초록 아이콘.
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
              style: const TextStyle(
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
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Icon(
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

  /// 제목 글자와 다르게 읽혀야 할 때(예: "MY" → "내 정보").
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
            style: const TextStyle(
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
          style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
      ],
    );
  }
}

/// 아이콘(또는 이모지) + 제목 + 설명 + 화살표로 이루어진 흰색 목록 행.
///
/// [leading]은 장식으로 보고 스크린리더에서 읽지 않습니다(이모지가
/// "빨간 사과"처럼 읽혀 이름과 겹치지 않도록).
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
        color: Colors.white,
        // 흰 바탕 위에서도 카드가 구분되도록 가는 테두리를 둡니다.
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border),
        ),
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
                          style: const TextStyle(
                            color: AppColors.text,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          maxLines: subtitleMaxLines,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  trailing ??
                      const ExcludeSemantics(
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
/// [kMinTapSize] 이상이고, 스크린리더에 "선택됨" 상태를 알려 줍니다.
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

  /// 화면 글자와 다르게 읽혀야 할 때(예: "과일 필터").
  final String? semanticsLabel;

  /// 지도 위처럼 바탕과 구분되도록 그림자를 줄 때.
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
                color: selected ? AppColors.textStrong : Colors.white,
                borderRadius: BorderRadius.circular(100),
                border: Border.all(
                  color: selected ? AppColors.textStrong : AppColors.border,
                ),
                boxShadow: elevated ? cardShadow : null,
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : AppColors.textMuted,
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

/// 섹션 사이 가는 가로선. 흰 화면이 한 덩어리로 보이지 않게 나눕니다.
class SectionDivider extends StatelessWidget {
  const SectionDivider({super.key, this.space = 28});

  /// 선 위아래 여백을 합친 높이.
  final double space;

  @override
  Widget build(BuildContext context) {
    return Divider(height: space, thickness: 1, color: AppColors.divider);
  }
}

void showComingSoon(BuildContext context) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(content: Text('준비 중인 기능이에요.')));
}
