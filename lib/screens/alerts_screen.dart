import 'package:flutter/material.dart';

import '../data/saved_foods.dart';
import '../data/season_alert_center.dart';
import '../models/food_spot.dart';
import '../theme.dart';
import '../utils/dates.dart';
import '../utils/season_alerts.dart';
import '../widgets/common.dart';

/// 폰에서 알림 권한을 거절했을 때 보여줄 말
const alertDeniedMessage = '알림 권한이 꺼져 있어요. 휴대폰 설정에서 알림을 허용해 주세요.';

/// 알림 화면: 제철 알림 켜고 끄기 + 예정된 알림 + 지난 알림
class AlertsScreen extends StatelessWidget {
  const AlertsScreen({
    super.key,
    required this.center,
    required this.savedFoods,
    required this.spots,
    required this.today,
  });

  final SeasonAlertCenter center;
  final SavedFoods savedFoods;

  /// 날짜·카테고리로 안 거른 전체 목록
  final List<FoodSpot> spots;
  final DateTime today;

  /// 며칠 전 알림까지 "지난 알림"에 보여줄지
  static const _pastDays = 30;

  /// 예정된 알림은 가까운 것부터 이만큼만
  static const _maxUpcoming = 12;

  Future<void> _toggle(BuildContext context, bool on) async {
    if (!on) return center.turnOff();
    final messenger = ScaffoldMessenger.of(context);
    if (await center.turnOn()) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text(alertDeniedMessage)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          '알림',
          style: TextStyle(
            color: AppColors.textStrong,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([center, savedFoods]),
        builder: (context, _) {
          final saved = savedFoods.savedIn(spots);
          final start = dateOnly(today);
          final upcoming = center
              .alertsFor(saved, start, addMonths(start, 12))
              .take(_maxUpcoming)
              .toList();
          final past = center
              .alertsFor(
                saved,
                start.subtract(const Duration(days: _pastDays)),
                start,
              )
              .reversed
              .toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              _SettingsCard(
                center: center,
                onToggle: (on) => _toggle(context, on),
              ),
              const SizedBox(height: 12),
              _AlertListCard(
                title: '예정된 알림',
                alerts: upcoming,
                empty: saved.isEmpty
                    ? '관심 식재료가 없어요.\n음식 상세에서 ♥를 누르면 제철에 맞춰 알려 드려요.'
                    : '앞으로 1년 안에 예정된 알림이 없어요.',
                muted: !center.enabled,
              ),
              if (past.isNotEmpty) ...[
                const SizedBox(height: 12),
                _AlertListCard(title: '지난 알림', alerts: past, empty: ''),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.center, required this.onToggle});

  final SeasonAlertCenter center;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final on = center.enabled;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child:
          // 스위치 줄의 누름 효과가 카드 색에 안 가려지게 카드 위에 투명한 면을 하나 둠
          Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                SwitchListTile(
                  key: const ValueKey('alert-enabled'),
                  value: on,
                  onChanged: onToggle,
                  title: Text(
                    '관심 식재료 제철 알림',
                    style: TextStyle(
                      color: AppColors.textStrong,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    on ? '오전 $alertHour시에 폰 알림으로 알려 드려요' : '꺼져 있어요',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                  ),
                ),
                if (on) ...[
                  Divider(height: 1, indent: 16, color: AppColors.divider),
                  SwitchListTile(
                    key: const ValueKey('alert-starting'),
                    value: center.starting,
                    onChanged: center.setStarting,
                    title: Text(
                      '제철 시작',
                      style: TextStyle(color: AppColors.text, fontSize: 14),
                    ),
                    subtitle: Text(
                      '제철이 시작되는 달 1일',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  SwitchListTile(
                    key: const ValueKey('alert-ending'),
                    value: center.ending,
                    onChanged: center.setEnding,
                    title: Text(
                      '제철이 곧 끝남',
                      style: TextStyle(color: AppColors.text, fontSize: 14),
                    ),
                    subtitle: Text(
                      '제철이 끝나기 $endingNoticeDays일 전',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: TextButton(
                        onPressed: () => center.notifier.showNow(
                          '🍎 제철밥상 알림 테스트',
                          '알림이 잘 도착했어요.',
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.primaryDeep,
                          minimumSize: const Size(0, kMinTapSize),
                        ),
                        child: const Text('테스트 알림 보내기'),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
    );
  }
}

class _AlertListCard extends StatelessWidget {
  const _AlertListCard({
    required this.title,
    required this.alerts,
    required this.empty,
    this.muted = false,
  });

  final String title;
  final List<SeasonAlert> alerts;

  /// 알림이 없을 때 보여줄 말
  final String empty;

  /// 알림이 꺼져 있어서 실제로는 안 뜨는 목록인지
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            container: true,
            header: true,
            child: Text(
              title,
              style: TextStyle(
                color: AppColors.textStrong,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (muted && alerts.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '알림을 켜면 아래 날짜에 알려 드려요.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ],
          const SizedBox(height: 8),
          if (alerts.isEmpty)
            Text(
              empty,
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 13,
                height: 1.5,
              ),
            )
          else
            for (final alert in alerts) _AlertRow(alert: alert),
        ],
      ),
    );
  }
}

class _AlertRow extends StatelessWidget {
  const _AlertRow({required this.alert});

  final SeasonAlert alert;

  @override
  Widget build(BuildContext context) {
    final starting = alert.kind == SeasonAlertKind.starting;
    final name = alert.spot.groupName;
    final what = starting ? '$name 제철 시작' : '$name 제철이 곧 끝나요';
    final date = '${alert.at.month}월 ${alert.at.day}일';
    return Semantics(
      container: true,
      label: '$date, $what',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.categoryTile(alert.spot.category),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                alert.spot.emoji,
                style: const TextStyle(fontSize: 20),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    what,
                    style: TextStyle(
                      color: AppColors.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$date · 제철 ${alert.spot.seasonRangeLabel}',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
