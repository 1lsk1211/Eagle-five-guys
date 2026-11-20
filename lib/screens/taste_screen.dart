import 'package:flutter/material.dart';

import '../data/feedback_uploader.dart';
import '../data/taste_model.dart';
import '../theme.dart';
import '../utils/meal_features.dart';
import '../widgets/common.dart';

/// "AI가 배우는 중" 화면: 내 취향 가중치와 학습 기록
class TasteScreen extends StatelessWidget {
  const TasteScreen({super.key, required this.taste, this.feedback});

  final TasteModel taste;

  /// 초기화할 때 서버·폰에 모아 둔 평가 기록도 같이 지우려고 씀
  final FeedbackUploader? feedback;

  Future<void> _confirmReset(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('취향 초기화'),
        content: Text(
          feedback?.signedIn ?? false
              ? '지금까지 배운 취향을 모두 지울까요?\n이 계정에 저장된 평가 기록도 함께 지워져요.'
              : '지금까지 배운 취향을 모두 지울까요?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('지우기'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    // 서버 기록을 먼저 지움. 못 지우면 폰 취향도 그대로 둠 (지워도 서버 기록으로 되살아나서)
    final cleared = await feedback?.clearAll() ?? true;
    if (!cleared) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('인터넷 연결 후 다시 시도해 주세요. 아직 아무것도 안 지웠어요.'),
          ),
        );
      }
      return;
    }
    await taste.reset();
  }

  /// 앞 [n]개, 뒤 [n]개의 👍 비율 (학습되면 뒤가 더 높아야 함)
  static (double?, double?) _rates(List<int> picks, int n) {
    double? rate(Iterable<int> xs) =>
        xs.isEmpty ? null : xs.reduce((a, b) => a + b) / xs.length;
    if (picks.length < 2) return (rate(picks), null);
    final half = picks.length < 2 * n ? picks.length ~/ 2 : n;
    return (rate(picks.take(half)), rate(picks.skip(picks.length - half)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'AI가 배우는 중',
          style: TextStyle(
            color: AppColors.textStrong,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: taste,
        builder: (context, _) {
          final ranked = taste.ranked();
          final likes = [
            for (final e in ranked.take(5))
              if (e.value > 0) e,
          ];
          final dislikes = [
            for (final e in ranked.reversed.take(5))
              if (e.value < 0) e,
          ];
          final maxAbs = ranked.fold<double>(
            0.01,
            (m, e) => e.value.abs() > m ? e.value.abs() : m,
          );
          final (early, recent) = _rates(taste.firstPicks, 10);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              Text(
                '식단 결과에서 👍·👎를 누를 때마다 폰 안에서 바로 학습해요.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
              const SizedBox(height: 12),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _Stat(
                        value: '${taste.feedbackCount}',
                        label: '받은 피드백',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Stat(
                        value: '${(taste.alpha * 100).round()}%',
                        label: '취향 반영 정도',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Title('첫 추천 👍 비율'),
                    const SizedBox(height: 6),
                    Text(
                      early == null
                          ? '아직 기록이 없어요.'
                          : recent == null
                          ? '처음 ${(early * 100).round()}% · 기록이 더 쌓이면 비교해요.'
                          : '처음 ${(early * 100).round()}% → 최근 ${(recent * 100).round()}%',
                      style: TextStyle(
                        color: AppColors.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '학습될수록 1순위 메뉴에 👍를 더 많이 받아야 해요.',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Title('좋아하는 것'),
                    const SizedBox(height: 6),
                    if (likes.isEmpty)
                      const _Empty()
                    else
                      for (final e in likes)
                        _WeightBar(entry: e, maxAbs: maxAbs),
                    const SizedBox(height: 12),
                    const _Title('덜 좋아하는 것'),
                    const SizedBox(height: 6),
                    if (dislikes.isEmpty)
                      const _Empty()
                    else
                      for (final e in dislikes)
                        _WeightBar(entry: e, maxAbs: maxAbs),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Title('최근에 배운 것'),
                    const SizedBox(height: 6),
                    if (taste.recentChanges.isEmpty)
                      const _Empty()
                    else
                      for (final c in taste.recentChanges.take(6))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text(
                            '${featureLabel(c.feature)} 선호 ${c.delta >= 0 ? '+' : '−'}${c.delta.abs().toStringAsFixed(2)}',
                            style: TextStyle(
                              color: c.delta >= 0
                                  ? AppColors.successDeep
                                  : AppColors.primaryDeep,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                // 폰엔 기록이 없어도 로그인했으면 서버 기록을 지울 수 있게
                onPressed:
                    taste.feedbackCount == 0 && !(feedback?.signedIn ?? false)
                    ? null
                    : () => _confirmReset(context),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(kMinTapSize),
                  foregroundColor: AppColors.primaryDeep,
                  side: BorderSide(color: AppColors.border),
                ),
                child: const Text('취향 초기화'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      header: true,
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.textStrong,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return Text(
      '아직 배운 게 없어요.',
      style: TextStyle(color: AppColors.textSubtle, fontSize: 13),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              color: AppColors.textStrong,
              fontSize: 26,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// 가중치 막대 하나 ("닭가슴살 +0.32")
class _WeightBar extends StatelessWidget {
  const _WeightBar({required this.entry, required this.maxAbs});

  final MapEntry<String, double> entry;
  final double maxAbs;

  @override
  Widget build(BuildContext context) {
    final positive = entry.value >= 0;
    final color = positive ? AppColors.success : AppColors.primary;
    final label = featureLabel(entry.key);
    final value =
        '${positive ? '+' : '−'}${entry.value.abs().toStringAsFixed(2)}';
    return Semantics(
      container: true,
      label: '$label $value',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            SizedBox(
              width: 110,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppColors.text, fontSize: 13),
              ),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (entry.value.abs() / maxAbs).clamp(0, 1).toDouble(),
                  minHeight: 8,
                  color: color,
                  backgroundColor: AppColors.surfaceSoft,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 44,
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: TextStyle(
                  color: positive
                      ? AppColors.successDeep
                      : AppColors.primaryDeep,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
