import 'package:flutter/material.dart';

import '../data/account.dart';
import '../data/food_repository.dart';
import '../data/saved_foods.dart';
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
    required this.account,
  });

  final FoodData data;
  final VoidCallback onReload;
  final SavedFoods savedFoods;
  final VoidCallback onOpenSaved;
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
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.border),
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
