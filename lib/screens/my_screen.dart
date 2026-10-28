import 'package:flutter/material.dart';

import '../data/account.dart';
import '../data/food_repository.dart';
import '../data/saved_foods.dart';
import '../models/food_spot.dart';
import '../supabase_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'login_screen.dart';

class MyScreen extends StatelessWidget {
  const MyScreen({
    super.key,
    required this.data,
    required this.onReload,
    required this.savedFoods,
    required this.onOpenSaved,
    required this.onShowDetails,
    required this.month,
    required this.account,
  });

  final FoodData data;
  final VoidCallback onReload;
  final SavedFoods savedFoods;
  final VoidCallback onOpenSaved;

  /// 관심 식재료 카드를 누르면 상세를 엽니다.
  final ValueChanged<FoodSpot> onShowDetails;

  /// 지금 보고 있는 달. "지금 제철"/"N월부터"를 정합니다.
  final int month;
  final Account account;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      children: [
        const PageTitle(
          title: 'MY',
          semanticsLabel: '내 정보',
          subtitle: '제철밥상을 더 편하게 이용해 보세요.',
        ),
        const SizedBox(height: 18),
        _ProfileCard(account: account),
        const SectionDivider(space: 36),
        ListenableBuilder(
          listenable: savedFoods,
          builder: (context, _) => _FavoriteFoods(
            spots: savedFoods.savedIn(data.spots),
            month: month,
            onEdit: onOpenSaved,
            onShowDetails: onShowDetails,
          ),
        ),
        const SectionDivider(space: 36),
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
        color: connected ? AppColors.success : AppColors.inactive,
      ),
      title: 'Supabase · $status',
      subtitle: '$detail\n$source ${data.spots.length}개 사용 중$notice',
      subtitleMaxLines: 5,
      onTap: onReload,
      trailing: const Tooltip(
        message: '다시 불러오기',
        child: Icon(Icons.refresh_rounded, color: AppColors.icon),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.account});

  final Account account;

  void _openLogin(BuildContext context) {
    if (!account.isAvailable) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('로그인하려면 Supabase 설정이 필요해요.')),
        );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => LoginScreen(account: account)),
    );
  }

  Future<void> _signOut(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await account.signOut();
      messenger.showSnackBar(const SnackBar(content: Text('로그아웃했어요.')));
    } on AccountException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: account,
      builder: (context, _) {
        final signedIn = account.isSignedIn;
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
                  color: AppColors.accentSoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.person_rounded,
                  color: AppColors.primary,
                  size: 28,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      signedIn ? '${account.username ?? ''}님, 반가워요!' : '반가워요!',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textStrong,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      signedIn
                          ? '나만의 제철 식재료를 찾아보세요.'
                          : '로그인하고 제철밥상을 더 편하게 이용해 보세요.',
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (signedIn)
                OutlinedButton(
                  onPressed: () => _signOut(context),
                  child: const Text('로그아웃'),
                )
              else
                FilledButton(
                  onPressed: () => _openLogin(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                  ),
                  child: const Text('로그인'),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// "관심 식재료" — 상세에서 하트(♥)를 누른 음식. 가로로 넘겨 봅니다.
class _FavoriteFoods extends StatelessWidget {
  const _FavoriteFoods({
    required this.spots,
    required this.month,
    required this.onEdit,
    required this.onShowDetails,
  });

  final List<FoodSpot> spots;
  final int month;
  final VoidCallback onEdit;
  final ValueChanged<FoodSpot> onShowDetails;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          title: '관심 식재료 ${spots.length}',
          action: '편집',
          onAction: onEdit,
        ),
        const SizedBox(height: 6),
        if (spots.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            decoration: BoxDecoration(
              color: AppColors.surfaceSoft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Text(
              '아직 관심 식재료가 없어요.\n음식 상세에서 ♥를 눌러 추가해 보세요.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          )
        else
          SizedBox(
            height: 168,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: spots.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) => _FavoriteCard(
                spot: spots[index],
                month: month,
                onTap: () => onShowDetails(spots[index]),
              ),
            ),
          ),
      ],
    );
  }
}

class _FavoriteCard extends StatelessWidget {
  const _FavoriteCard({
    required this.spot,
    required this.month,
    required this.onTap,
  });

  final FoodSpot spot;
  final int month;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final inSeason = spot.isInSeason(month);
    final status = inSeason
        ? '지금 제철'
        : '${spot.nextSeasonMonth(month)}월부터';
    return Semantics(
      container: true,
      button: true,
      label: '${spot.regionalName}, $status',
      hint: '자세히 보기',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: 118,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 100,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.categoryTile(spot.category),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(spot.emoji, style: const TextStyle(fontSize: 44)),
              ),
              const SizedBox(height: 10),
              Text(
                spot.groupName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textStrong,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                status,
                style: TextStyle(
                  color: inSeason
                      ? AppColors.categoryInk(spot.category)
                      : AppColors.textMuted,
                  fontSize: 12,
                  fontWeight: inSeason ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
