import 'package:flutter/material.dart';

import '../data/account.dart';
import '../data/body_profile_store.dart';
import '../data/food_repository.dart';
import '../data/saved_foods.dart';
import '../data/season_alert_center.dart';
import '../models/food_spot.dart';
import '../theme.dart';
import '../theme_mode.dart';
import '../utils/intake_target.dart';
import '../widgets/common.dart';
import 'login_screen.dart';
import 'privacy_screen.dart';

class MyScreen extends StatelessWidget {
  const MyScreen({
    super.key,
    required this.data,
    required this.savedFoods,
    required this.onOpenSaved,
    required this.onShowDetails,
    required this.month,
    required this.account,
    this.themeMode,
    this.bodyProfile,
    this.onEditProfile,
    this.onOpenTaste,
    required this.alerts,
    required this.onOpenAlerts,
    required this.onTurnOnAlerts,
    this.scrollController,
  });

  final FoodData data;
  final SavedFoods savedFoods;
  final VoidCallback onOpenSaved;

  /// 관심 식재료 카드 누르면 상세 열기
  final ValueChanged<FoodSpot> onShowDetails;

  /// 지금 보는 달. "지금 제철"/"N월부터" 판단용
  final int month;
  final Account account;

  /// 화면 모드 설정. 없으면 설정 카드 숨김
  final ThemeModeController? themeMode;

  /// 내 정보 (식단 영양 목표용). 없으면 카드 숨김
  final BodyProfileStore? bodyProfile;
  final VoidCallback? onEditProfile;

  /// "AI가 배우는 중" 화면 열기. 없으면 메뉴 숨김
  final VoidCallback? onOpenTaste;

  /// 제철 알림 설정
  final SeasonAlertCenter alerts;
  final VoidCallback onOpenAlerts;
  final VoidCallback onTurnOnAlerts;

  /// 화면 스크롤. MY 탭을 다시 누르면 맨 위로 올리는 데 씀
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(18, 8, 18, kFloatingNavSpace),
      children: [
        ListenableBuilder(
          listenable: savedFoods,
          builder: (context, _) {
            final saved = savedFoods.savedIn(data.spots);
            final seasonalGroups = {
              for (final spot in data.spots)
                if (spot.isInSeason(month)) spot.groupName,
            };
            return _ProfileCard(
              account: account,
              stats: [
                (saved.length, '관심 식재료'),
                (saved.where((s) => s.isInSeason(month)).length, '지금 제철'),
                (seasonalGroups.length, '이번 달 제철'),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        if ((bodyProfile, onEditProfile) case (
          final store?,
          final onEdit?,
        )) ...[
          ListenableBuilder(
            listenable: store,
            builder: (context, _) =>
                _BodyProfileCard(store: store, onEdit: onEdit),
          ),
          const SizedBox(height: 12),
        ],
        ListenableBuilder(
          listenable: Listenable.merge([savedFoods, alerts]),
          builder: (context, _) {
            final on = alerts.enabled;
            return _AlertPromo(
              names: savedFoods.savedIn(data.spots),
              enabled: on,
              // 켜져 있으면 알림 화면으로, 꺼져 있으면 바로 켜기
              onPressed: on ? onOpenAlerts : onTurnOnAlerts,
            );
          },
        ),
        const SizedBox(height: 12),
        ListenableBuilder(
          listenable: savedFoods,
          builder: (context, _) => AppCard(
            padding: const EdgeInsets.fromLTRB(16, 6, 0, 16),
            child: _FavoriteFoods(
              spots: savedFoods.savedIn(data.spots),
              month: month,
              onEdit: onOpenSaved,
              onShowDetails: onShowDetails,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (themeMode case final controller?) ...[
          _ThemeModeCard(controller: controller),
          const SizedBox(height: 12),
        ],
        // 메뉴 행은 카드 하나에 담고 가는 선으로 나눔
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Column(
            children: [
              if (onOpenTaste case final openTaste?) ...[
                _MenuRow(
                  icon: Icons.psychology_outlined,
                  title: 'AI가 배우는 중',
                  subtitle: '식단 취향 학습 기록',
                  onTap: openTaste,
                ),
                Divider(height: 1, indent: 58, color: AppColors.divider),
              ],
              _MenuRow(
                icon: Icons.favorite_rounded,
                title: '저장한 제철 음식',
                onTap: onOpenSaved,
              ),
              Divider(height: 1, indent: 58, color: AppColors.divider),
              _MenuRow(
                icon: Icons.notifications_none_rounded,
                title: '알림 설정',
                onTap: onOpenAlerts,
              ),
              Divider(height: 1, indent: 58, color: AppColors.divider),
              _MenuRow(
                icon: Icons.privacy_tip_outlined,
                title: '개인정보 처리방침',
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => const PrivacyScreen()),
                ),
              ),
            ],
          ),
        ),
        // 로그인했을 때만 탈퇴 버튼 (눈에 덜 띄게 맨 아래)
        ListenableBuilder(
          listenable: account,
          builder: (context, _) => account.isSignedIn
              ? Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Center(
                    child: TextButton(
                      key: const ValueKey('delete-account'),
                      onPressed: () => _confirmDelete(context),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.textMuted,
                        minimumSize: const Size(0, kMinTapSize),
                      ),
                      child: const Text('회원 탈퇴'),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  /// 회원 탈퇴 확인 → 서버 계정 삭제 → 이 폰의 내 정보도 지움
  Future<void> _confirmDelete(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('회원 탈퇴'),
        content: const Text(
          '탈퇴하면 계정, 저장한 내 정보(키·몸무게 등), 식단 평가 기록이 바로 지워지고 되돌릴 수 없어요.\n'
          '이 폰에만 저장한 관심 식재료와 취향 학습은 남아요.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            key: const ValueKey('delete-account-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.primaryDeep),
            child: const Text('탈퇴하기'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await account.deleteAccount();
    } on AccountException catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
      return;
    }
    // 서버 쪽은 계정과 함께 지워졌고, 이 폰에 남은 내 정보 사본도 지움
    try {
      await bodyProfile?.clear();
    } catch (error) {
      debugPrint('Failed to clear body profile after delete: $error');
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('탈퇴했어요. 그동안 고마웠어요.')));
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.account, required this.stats});

  final Account account;

  /// 프로필 아래 숫자 3칸 요약 (숫자, 이름)
  final List<(int, String)> stats;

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
        return AppCard(
          child: Column(
            children: [
              _buildProfileRow(context, signedIn),
              const SizedBox(height: 14),
              Row(
                children: [
                  for (final (index, (value, label)) in stats.indexed) ...[
                    if (index > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _StatBox(value: value, label: label),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildProfileRow(BuildContext context, bool signedIn) {
    return Row(
      children: [
        Container(
          width: 50,
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.accentSoft,
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.person_rounded, color: AppColors.primary, size: 28),
        ),
        const SizedBox(width: 12),
        // 로그인 전엔 글자 없이 버튼만
        Expanded(
          child: signedIn
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${account.username ?? ''}님, 반가워요!',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textStrong,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '나만의 제철 식재료를 찾아보세요.',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                )
              : const SizedBox.shrink(),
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
              backgroundColor: AppColors.warm,
              foregroundColor: AppColors.warmInk,
            ),
            child: const Text('로그인'),
          ),
      ],
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '$label $value',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$value',
              style: TextStyle(
                color: AppColors.textStrong,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

/// 감빛 그라데이션 안내 카드: 관심 식재료 제철 알림 켜기
class _AlertPromo extends StatelessWidget {
  const _AlertPromo({
    required this.names,
    required this.enabled,
    required this.onPressed,
  });

  final List<FoodSpot> names;

  /// 알림이 켜져 있는지
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final picks = {for (final s in names) s.groupName}.take(2).toList();
    final target = picks.isEmpty ? '관심 식재료의' : picks.join('·');
    final subtitle = enabled
        ? '$target 제철이 시작되면 알려 드리고 있어요'
        : '$target 제철이 시작되면 알려 드려요';
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 14, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        // 홈 강조 카드와 같은 감빛 그라데이션
        gradient: LinearGradient(
          // 글자 있는 왼쪽은 진하게, 오른쪽 위만 밝게 (흰 글자 잘 보이게)
          begin: Alignment.centerLeft,
          end: Alignment.topRight,
          colors: [AppColors.warm, AppColors.warmStrong],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '관심 식재료 제철 알림',
            style: TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
          const SizedBox(height: 4),
          FilledButton(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.warmDeep,
              textStyle: const TextStyle(fontWeight: FontWeight.w800),
              minimumSize: const Size(0, 48),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(enabled ? '알림 설정' : '알림 켜기'),
                const SizedBox(width: 4),
                const Icon(Icons.north_east_rounded, size: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 메뉴 한 줄 (카드 안에서 가는 선으로 나뉨)
class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 19, color: AppColors.primary),
              ),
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
                    if (subtitle case final subtitle?) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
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
    );
  }
}

/// "관심 식재료": 상세에서 하트(♥) 누른 음식. 가로로 넘겨 봄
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
        // 카드 오른쪽 여백이 0이라(가로 목록용) 편집 › 끝을 아래 상자 끝에 맞춤
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: SectionTitle(
            title: '관심 식재료 ${spots.length}',
            action: '편집',
            onAction: onEdit,
          ),
        ),
        const SizedBox(height: 6),
        if (spots.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            margin: const EdgeInsets.only(right: 16),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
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
            height: 160,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: 16),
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
    final status = inSeason ? '지금 제철' : '${spot.nextSeasonMonth(month)}월부터';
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
                style: TextStyle(
                  color: AppColors.textStrong,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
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

/// 화면 모드 고르기: 라이트 / 다크 / 시스템 (휴대폰 설정 따라감)
class _ThemeModeCard extends StatelessWidget {
  const _ThemeModeCard({required this.controller});

  final ThemeModeController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.dark_mode_outlined,
                  size: 19,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Semantics(
                  container: true,
                  header: true,
                  child: Text(
                    '화면 모드',
                    style: TextStyle(
                      color: AppColors.textStrong,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode_outlined, size: 18),
                    label: Text('라이트'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode_outlined, size: 18),
                    label: Text('다크'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.system,
                    icon: Icon(Icons.phone_iphone_rounded, size: 18),
                    label: Text('시스템'),
                  ),
                ],
                selected: {controller.mode},
                showSelectedIcon: false,
                onSelectionChanged: (value) => controller.setMode(value.first),
                style: SegmentedButton.styleFrom(
                  backgroundColor: AppColors.surfaceSoft,
                  foregroundColor: AppColors.textMuted,
                  selectedBackgroundColor: AppColors.warm,
                  selectedForegroundColor: AppColors.warmInk,
                  side: BorderSide(color: AppColors.border),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 내 정보 요약 카드. 누르면 내 정보 화면
class _BodyProfileCard extends StatelessWidget {
  const _BodyProfileCard({required this.store, required this.onEdit});

  final BodyProfileStore store;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final profile = store.profile;
    final detail = profile == null
        ? '입력하면 나에게 맞춘 영양 목표로 식단을 짜요'
        : '${profile.sex.label} · ${profile.age}세 · 하루 약 ${dailyEnergy(profile)}kcal';
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: _MenuRow(
        icon: Icons.monitor_weight_outlined,
        title: profile == null ? '내 정보 입력하기' : '내 정보',
        subtitle: detail,
        onTap: onEdit,
      ),
    );
  }
}
