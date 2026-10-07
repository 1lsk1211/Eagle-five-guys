import 'package:flutter/material.dart';

import '../data/food_repository.dart';
import '../data/saved_foods.dart';
import '../supabase_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

class MyScreen extends StatelessWidget {
  const MyScreen({
    super.key,
    required this.data,
    required this.onReload,
    required this.savedFoods,
    required this.onOpenSaved,
  });

  final FoodData data;
  final VoidCallback onReload;
  final SavedFoods savedFoods;
  final VoidCallback onOpenSaved;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      children: [
        const PageTitle(title: 'MY', subtitle: '제철밥상을 더 편하게 이용해 보세요.'),
        const SizedBox(height: 18),
        const _ProfileCard(),
        const SizedBox(height: 20),
        ListenableBuilder(
          listenable: savedFoods,
          builder: (context, _) {
            final count = savedFoods.savedIn(data.spots).length;
            return InfoRow(
              leading: const Icon(
                Icons.bookmark_border_rounded,
                color: AppColors.primary,
              ),
              title: '저장한 제철 음식',
              subtitle: count == 0 ? '아직 저장한 음식이 없어요' : '$count개 저장됨',
              onTap: onOpenSaved,
            );
          },
        ),
        for (final (icon, title, subtitle) in const [
          (Icons.notifications_none_rounded, '알림 설정', '제철 알림을 받아보세요'),
          (Icons.info_outline_rounded, '앱 이용 안내', '제철밥상 서비스 소개'),
        ])
          InfoRow(
            leading: Icon(icon, color: AppColors.primary),
            title: title,
            subtitle: subtitle,
            onTap: () => showComingSoon(context),
          ),
        const SizedBox(height: 8),
        _buildDataStatus(),
      ],
    );
  }

  Widget _buildDataStatus() {
    final connected = SupabaseService.isInitialized;
    final String status;
    final String detail;
    if (connected) {
      status = '연결됨';
      detail = '데이터베이스 client를 사용할 수 있습니다.';
    } else if (SupabaseService.initError != null) {
      status = '연결 실패';
      detail = '${SupabaseService.initError}';
    } else {
      status = '프로젝트 설정이 필요합니다';
      detail = '실행 시 SUPABASE_URL과 SUPABASE_PUBLISHABLE_KEY를 전달하세요.';
    }

    final source = data.source == FoodDataSource.supabase
        ? '서버 데이터'
        : '앱 기본 데이터';
    final notice = data.notice == null ? '' : '\n${data.notice}';

    return InfoRow(
      leading: Icon(
        connected ? Icons.cloud_done_rounded : Icons.cloud_outlined,
        color: connected ? AppColors.primary : AppColors.inactive,
      ),
      title: 'Supabase · $status',
      subtitle: '$detail\n$source ${data.spots.length}개 사용 중$notice',
      subtitleMaxLines: 5,
      onTap: onReload,
      trailing: const Tooltip(
        message: '다시 불러오기',
        child: Icon(Icons.refresh_rounded, color: AppColors.chevron),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.person_rounded,
              color: AppColors.primary,
              size: 28,
            ),
          ),
          const SizedBox(width: 12),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '반가워요!',
                style: TextStyle(
                  color: AppColors.textStrong,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 4),
              Text(
                '나만의 제철 식재료를 찾아보세요.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
