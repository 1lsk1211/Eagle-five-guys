import 'dart:async';

import 'package:flutter/material.dart';

import '../data/body_profile_store.dart';
import '../data/feedback_uploader.dart';
import '../data/meal_plan_api.dart';
import '../data/meal_plan_cache.dart';
import '../data/taste_model.dart';
import '../models/meal_plan.dart';
import '../models/nutrition.dart';
import '../theme.dart';
import '../utils/candidate_ranker.dart';
import '../widgets/common.dart';

/// 식단 기능이 같이 쓰는 것들 (HomeShell이 한 번 만들어서 넘김)
class MealPlanServices {
  const MealPlanServices({
    required this.api,
    required this.cache,
    required this.taste,
    required this.feedback,
    required this.bodyProfile,
    this.onAskChef,
  });

  final MealPlanApi api;
  final MealPlanCache cache;
  final TasteModel taste;
  final FeedbackUploader feedback;
  final BodyProfileStore bodyProfile;

  /// AI 셰프에게 (질문, 재료 이름)을 들고 물어보러 감. 없으면 버튼 숨김
  final void Function(String question, List<String> foods)? onAskChef;
}

/// 식단 짜기 2단계: 후보 받기 → 취향 점수로 고르기 → 결과·피드백
class MealResultScreen extends StatefulWidget {
  const MealResultScreen({
    super.key,
    required this.request,
    required this.services,
  });

  final MealPlanRequest request;
  final MealPlanServices services;

  @override
  State<MealResultScreen> createState() => _MealResultScreenState();
}

class _MealResultScreenState extends State<MealResultScreen> {
  late Future<_Ranked> _future = _load(useCache: true);

  /// 서버 답을 기다리는 중이면 "새로 짜기"를 막음 (요청이 겹치지 않게)
  bool _busy = false;

  /// 지금 보여주는 후보 (0이 1등)
  int _shown = 0;

  /// 후보별로 누른 피드백 (같은 메뉴에 여러 번 못 누르게)
  final _given = <int, FeedbackKind>{};

  Future<_Ranked> _load({required bool useCache}) async {
    final services = widget.services;
    // 예시 결과는 다시 열 때 서버를 한 번 더 시도해 봄
    final cached = switch (useCache
        ? services.cache.lookup(widget.request)
        : null) {
      final r? when !r.demo => r,
      _ => null,
    };
    if (cached == null) _setBusy(true);
    try {
      final result = cached ?? await services.api.plan(widget.request);
      if (cached == null) await services.cache.save(widget.request, result);
      final ranking = rankCandidates(result.candidates, services.taste);
      return _Ranked(result, ranking.ranked, ranking.explored);
    } finally {
      if (cached == null) _setBusy(false);
    }
  }

  /// 마지막으로 바란 값 (프레임 끝에 [_busy]로 옮김)
  bool _busyWanted = false;

  void _setBusy(bool value) {
    _busyWanted = value;
    // build 중에 불릴 수 있어서 프레임이 끝난 뒤 반영
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _busy != _busyWanted) {
        setState(() => _busy = _busyWanted);
      }
    });
  }

  void _refresh() => setState(() {
    _shown = 0;
    _given.clear();
    _future = _load(useCache: false);
  });

  Future<void> _give(_Ranked data, FeedbackKind kind) async {
    final index = _shown;
    final item = data.ranked[index];
    setState(() => _given[index] = kind);
    final services = widget.services;
    await services.taste.learn(item.features, kind, wasFirst: index == 0);
    services.feedback.record(
      menuName: item.candidate.name,
      ingredients: [for (final i in item.candidate.ingredients) i.name],
      kind: kind,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('취향을 배웠어요 (${kind.label})'),
          action: SnackBarAction(
            label: '되돌리기',
            onPressed: () {
              services.taste.undo();
              if (mounted) setState(() => _given.remove(index));
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          '${widget.request.slot.label} 추천 식단',
          style: TextStyle(
            color: AppColors.textStrong,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: '새로 짜기',
            onPressed: _busy ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: FutureBuilder<_Ranked>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            final error = snapshot.error;
            return _Message(
              text: error is MealPlanException
                  ? error.message
                  : '식단을 만들지 못했어요. 다시 시도해 주세요.',
              onRetry: _refresh,
            );
          }
          final data = snapshot.data;
          if (data == null) return const _Loading();
          return _buildResult(data);
        },
      ),
    );
  }

  /// 지금 보는 메뉴의 자세한 조리법을 AI 셰프에게 물어봄
  void _askChef(MealCandidate meal) {
    final foods = [for (final item in meal.ingredients) item.name];
    widget.services.onAskChef?.call(recipeQuestion(meal), foods);
  }

  Widget _buildResult(_Ranked data) {
    final item = data.ranked[_shown];
    final meal = item.candidate;
    final given = _given[_shown];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        if (data.result.demo) ...[
          _Notice(
            icon: Icons.science_outlined,
            text: data.result.notice ?? '예시 성분표로 계산했어요. 서버가 연결되면 실제 성분표로 바뀌어요.',
          ),
          const SizedBox(height: 10),
        ],
        if (meal.issues.isNotEmpty) ...[
          _Notice(
            icon: Icons.info_outline_rounded,
            text: meal.issues.join('\n'),
          ),
          const SizedBox(height: 10),
        ],
        _MenuCard(
          meal: meal,
          rankLabel: _shown == 0 ? '추천 1순위' : '다른 메뉴 ${_shown + 1}',
          explored: _shown == 0 && data.explored,
        ),
        const SizedBox(height: 12),
        _IngredientsCard(ingredients: meal.ingredients),
        const SizedBox(height: 12),
        _NutrientsCard(
          nutrients: meal.nutrients,
          targetNote: data.result.targetNote,
        ),
        if (meal.suggestions.isNotEmpty) ...[
          const SizedBox(height: 12),
          _SuggestionsCard(suggestions: meal.suggestions),
        ],
        if (meal.steps.isNotEmpty) ...[
          const SizedBox(height: 12),
          _StepsCard(steps: meal.steps),
        ],
        if (widget.services.onAskChef != null) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const ValueKey('ask-chef'),
            onPressed: () => _askChef(meal),
            icon: const Icon(Icons.auto_awesome_rounded, size: 18),
            label: const Text('이 메뉴 자세한 조리법 AI 셰프에게 묻기'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(kMinTapSize),
              foregroundColor: AppColors.primaryDeep,
              backgroundColor: AppColors.card,
              side: BorderSide(color: AppColors.border),
              textStyle: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
        const SizedBox(height: 12),
        _FeedbackCard(given: given, onGive: (kind) => _give(data, kind)),
        if (data.ranked.length > 1) ...[
          const SizedBox(height: 12),
          AppCard(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _CardTitle('다른 메뉴 보기'),
                for (final (index, other) in data.ranked.indexed)
                  if (index != _shown)
                    _OtherMenuRow(
                      name: other.candidate.name,
                      detail: index == 0 ? '추천 1순위' : other.candidate.cooking,
                      onTap: () => setState(() => _shown = index),
                    ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          '참고용 정보이며 의학적 조언이 아니에요. 임신·수유 중이거나 질환이 있으면 전문가와 상담하세요.',
          style: TextStyle(color: AppColors.textSubtle, fontSize: 12),
        ),
      ],
    );
  }
}

class _Ranked {
  const _Ranked(this.result, this.ranked, this.explored);

  final MealPlanResult result;
  final List<RankedCandidate> ranked;

  /// 1등 대신 다른 후보를 일부러 먼저 보여줬는지 (탐색)
  final bool explored;
}

/// 기다리는 화면: 3단계를 시간 따라 넘김
///
/// 서버가 중간 단계를 알려주지 않아서 보통 걸리는 시간 기준으로 넘어감
/// (메뉴는 몇 초, 영양 계산은 바로, 다듬기는 AI에게 한 번 더 물어서 오래 걸림)
class _Loading extends StatefulWidget {
  const _Loading();

  static const steps = ['AI가 메뉴 고르는 중', '성분표로 영양 계산 중', '모자란 영양 맞춰 다듬는 중'];

  /// 각 단계로 넘어가는 시점
  static const _at = [Duration(seconds: 6), Duration(seconds: 15)];

  @override
  State<_Loading> createState() => _LoadingState();
}

class _LoadingState extends State<_Loading> {
  int _step = 0;
  final _timers = <Timer>[];

  @override
  void initState() {
    super.initState();
    for (final (index, delay) in _Loading._at.indexed) {
      _timers.add(
        Timer(delay, () {
          if (mounted) setState(() => _step = index + 1);
        }),
      );
    }
  }

  @override
  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (index, label) in _Loading.steps.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    SizedBox.square(
                      dimension: 20,
                      child: switch (index.compareTo(_step)) {
                        < 0 => Icon(
                          Icons.check_circle_rounded,
                          size: 20,
                          color: AppColors.success,
                        ),
                        0 => Padding(
                          padding: const EdgeInsets.all(2),
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: AppColors.primary,
                          ),
                        ),
                        _ => Icon(
                          Icons.radio_button_unchecked_rounded,
                          size: 20,
                          color: AppColors.textSubtle,
                        ),
                      },
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        label,
                        style: TextStyle(
                          color: index == _step
                              ? AppColors.textStrong
                              : AppColors.textMuted,
                          fontSize: 14,
                          fontWeight: index == _step
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            Semantics(
              liveRegion: true,
              child: Text(
                '${_Loading.steps[_step]}… 길게는 2분쯤 걸려요.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, required this.onRetry});

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.warm,
                foregroundColor: AppColors.warmInk,
                minimumSize: const Size(120, kMinTapSize),
              ),
              child: const Text('다시 시도'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.seaSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.sea),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: AppColors.sea,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CardTitle extends StatelessWidget {
  const _CardTitle(this.text);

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

class _MenuCard extends StatelessWidget {
  const _MenuCard({
    required this.meal,
    required this.rankLabel,
    required this.explored,
  });

  final MealCandidate meal;
  final String rankLabel;
  final bool explored;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        // 홈 강조 카드와 같은 감빛 그라데이션
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.topRight,
          colors: [AppColors.warm, AppColors.warmStrong],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              rankLabel,
              if (explored) '새로운 메뉴도 추천해 봤어요',
              if (meal.revised) '영양 맞춰 한 번 고친 메뉴',
            ].join(' · '),
            style: TextStyle(
              color: AppColors.warmInk,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Semantics(
            container: true,
            header: true,
            child: Text(
              meal.name,
              style: TextStyle(
                color: AppColors.warmInk,
                fontSize: 20,
                fontWeight: FontWeight.w800,
                height: 1.3,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            meal.description.isNotEmpty
                ? meal.description
                : [meal.cooking, ...meal.dishes].join(' · '),
            style: TextStyle(color: AppColors.warmInk, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _IngredientsCard extends StatelessWidget {
  const _IngredientsCard({required this.ingredients});

  final List<MealIngredient> ingredients;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardTitle('재료와 양'),
          const SizedBox(height: 8),
          for (final i in ingredients)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  _SourceBadge(source: i.source),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      switch (i) {
                        MealIngredient(hasNutrition: false) =>
                          '${i.name} (영양 정보 없음)',
                        MealIngredient(estimated: true) => '${i.name} (추정)',
                        _ => i.name,
                      },
                      style: TextStyle(
                        color: AppColors.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${i.grams.round()}g',
                    style: TextStyle(
                      color: AppColors.textStrong,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 재료 출처 배지 (글자로도 구분)
class _SourceBadge extends StatelessWidget {
  const _SourceBadge({required this.source});

  final IngredientSource source;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (source) {
      IngredientSource.pantry => (AppColors.accentSoft, AppColors.primaryDeep),
      IngredientSource.seasonal => (
        AppColors.successSoft,
        AppColors.successDeep,
      ),
      IngredientSource.basic => (AppColors.neutralSoft, AppColors.textMuted),
      IngredientSource.extra => (AppColors.seaSoft, AppColors.sea),
    };
    return Container(
      width: 62,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        source.label,
        style: TextStyle(
          color: foreground,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _NutrientsCard extends StatelessWidget {
  const _NutrientsCard({required this.nutrients, this.targetNote});

  final Map<Nutrient, NutrientResult> nutrients;
  final String? targetNote;

  static String _amount(double value) =>
      value >= 100 ? value.round().toString() : value.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardTitle('한 끼 영양 충족률'),
          const SizedBox(height: 2),
          Text(
            [?targetNote, '나트륨·당류는 목표 이하가 좋아요.'].join('\n'),
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          for (final n in Nutrient.values)
            if (nutrients[n] case final result?)
              () {
                final status = result.statusFor(n);
                final color = switch (status) {
                  IntakeStatus.low => AppColors.primary,
                  IntakeStatus.ok => AppColors.success,
                  IntakeStatus.high => AppColors.sunday,
                  IntakeStatus.unknown => AppColors.textMuted,
                };
                final percent = (result.rate * 100).round();
                return Semantics(
                  container: true,
                  label:
                      '${n.label} ${_amount(result.value)}${n.unit}, 목표 ${_amount(result.target)}${n.unit}, $percent퍼센트, ${status.label}${result.note == null ? '' : ', ${result.note}'}',
                  excludeSemantics: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                n.label,
                                style: TextStyle(
                                  color: AppColors.text,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              '${_amount(result.value)} / ${_amount(result.target)}${n.unit}',
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 40,
                              child: Text(
                                status.label,
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  color: color,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: result.rate.clamp(0, 1).toDouble(),
                            minHeight: 6,
                            color: color,
                            backgroundColor: AppColors.surfaceSoft,
                          ),
                        ),
                        if (result.note case final note?) ...[
                          const SizedBox(height: 2),
                          Text(
                            note,
                            style: TextStyle(
                              color: AppColors.textSubtle,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }(),
        ],
      ),
    );
  }
}

class _SuggestionsCard extends StatelessWidget {
  const _SuggestionsCard({required this.suggestions});

  final List<MealSuggestion> suggestions;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: AppColors.successSoft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardTitle('이걸 더하면 좋아요'),
          const SizedBox(height: 8),
          for (final s in suggestions)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    Icons.add_circle_outline_rounded,
                    size: 18,
                    color: AppColors.successDeep,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.reason.isEmpty
                          ? '${s.name} ${s.grams.round()}g'
                          : '${s.name} ${s.grams.round()}g · ${s.reason}',
                      style: TextStyle(
                        color: AppColors.successDeep,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _StepsCard extends StatelessWidget {
  const _StepsCard({required this.steps});

  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardTitle('만드는 법'),
          const SizedBox(height: 8),
          for (final (index, step) in steps.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                '${index + 1}. $step',
                style: TextStyle(
                  color: AppColors.textBody,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FeedbackCard extends StatelessWidget {
  const _FeedbackCard({required this.given, required this.onGive});

  final FeedbackKind? given;
  final ValueChanged<FeedbackKind> onGive;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardTitle('이 메뉴 어때요?'),
          const SizedBox(height: 2),
          Text(
            given == null
                ? '누르면 내 취향을 바로 배워서 다음 추천에 반영해요.'
                : '고마워요! 다음 추천부터 반영할게요.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (kind, icon) in [
                (FeedbackKind.like, Icons.thumb_up_alt_outlined),
                (FeedbackKind.dislike, Icons.thumb_down_alt_outlined),
              ])
                _FeedbackButton(
                  key: ValueKey('feedback-${kind.name}'),
                  label: kind.label,
                  icon: icon,
                  selected: given == kind,
                  onPressed: given == null ? () => onGive(kind) : null,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FeedbackButton extends StatelessWidget {
  const _FeedbackButton({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(kMinTapSize, kMinTapSize),
          foregroundColor: selected ? AppColors.warmInk : AppColors.primaryDeep,
          backgroundColor: selected ? AppColors.warm : null,
          disabledForegroundColor: selected
              ? AppColors.warmInk
              : AppColors.textMuted,
          disabledBackgroundColor: selected ? AppColors.warm : null,
          side: BorderSide(color: AppColors.border),
        ),
      ),
    );
  }
}

class _OtherMenuRow extends StatelessWidget {
  const _OtherMenuRow({
    required this.name,
    required this.detail,
    required this.onTap,
  });

  final String name;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        color: AppColors.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      detail,
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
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

/// AI 셰프에게 보낼 "이 메뉴 하나만 자세히" 질문
///
/// 서버(ai-chef)는 기본으로 메뉴 2~3개를 추천하게 돼 있어서, 다른 메뉴는
/// 빼고 이 메뉴만 단계별로 알려 달라고 분명히 적음 (한 마디 1000자 안쪽)
String recipeQuestion(MealCandidate meal) {
  final amounts = [
    for (final item in meal.ingredients.take(15))
      '${item.name} ${item.grams.round()}g',
  ];
  return [
    '"${meal.name}" 만드는 법을 자세히 알려줘.',
    '재료(1인분): ${amounts.join(', ')}',
    '다른 메뉴 추천은 하지 말고 이 메뉴 하나만, 재료 손질부터 완성까지 '
        '단계마다 불 세기와 시간을 넣어서 순서대로 알려줘. 맛있게 만드는 팁도 한두 개.',
  ].join('\n');
}
