import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/meal_plan.dart';
import '../models/nutrition.dart';
import '../theme.dart';
import '../utils/intake_target.dart';
import '../widgets/common.dart';
import 'body_profile_screen.dart';
import 'meal_result_screen.dart';

/// 식단 짜기 1단계: 집 재료·제철 재료·끼니 고르기
class MealInputScreen extends StatefulWidget {
  const MealInputScreen({
    super.key,
    required this.services,
    required this.month,
    required this.seasonalNames,
    required this.knownNames,
    this.now,
  });

  final MealPlanServices services;
  final int month;

  /// 이번 달 제철 재료 이름 (큰 분류)
  final List<String> seasonalNames;

  /// 검색 추천에 쓰는 재료 이름 전체
  final List<String> knownNames;

  /// 끼니 기본값을 정할 시각 (테스트에서 고정)
  final DateTime? now;

  @override
  State<MealInputScreen> createState() => _MealInputScreenState();
}

class _PantryEntry {
  _PantryEntry(this.name);

  final String name;
  final grams = TextEditingController();
}

class _MealInputScreenState extends State<MealInputScreen> {
  final _search = TextEditingController();
  final _exclude = TextEditingController();
  final _pantry = <_PantryEntry>[];
  late final Set<String> _seasonal = {...widget.seasonalNames.take(1)};
  late MealSlot _slot = _slotFor(widget.now ?? DateTime.now());
  bool _basics = true;

  static MealSlot _slotFor(DateTime time) => switch (time.hour) {
    < 10 => MealSlot.breakfast,
    < 15 => MealSlot.lunch,
    < 21 => MealSlot.dinner,
    _ => MealSlot.snack,
  };

  @override
  void dispose() {
    _search.dispose();
    _exclude.dispose();
    for (final entry in _pantry) {
      entry.grams.dispose();
    }
    super.dispose();
  }

  void _add(String raw) {
    final name = raw.trim();
    if (name.isEmpty || _pantry.any((e) => e.name == name)) {
      _search.clear();
      return;
    }
    setState(() {
      _pantry.add(_PantryEntry(name));
      _search.clear();
    });
  }

  void _remove(_PantryEntry entry) {
    setState(() => _pantry.remove(entry));
    entry.grams.dispose();
  }

  List<String> get _matches {
    final query = _search.text.trim();
    if (query.isEmpty) return const [];
    final taken = {for (final e in _pantry) e.name};
    return [
      for (final name in widget.knownNames)
        if (name.contains(query) && !taken.contains(name)) name,
    ].take(6).toList();
  }

  MealPlanRequest _buildRequest() {
    final taste = widget.services.taste.summary();
    return MealPlanRequest(
      month: widget.month,
      slot: _slot,
      pantry: [
        for (final entry in _pantry)
          PantryItem(
            name: entry.name,
            grams: double.tryParse(entry.grams.text.trim()),
          ),
      ],
      seasonal: _seasonal.toList(),
      target: mealTargets(widget.services.bodyProfile.profile, _slot),
      basics: _basics,
      likes: taste.likes,
      dislikes: taste.dislikes,
      exclude: [
        for (final word in _exclude.text.split(','))
          if (word.trim().isNotEmpty) word.trim(),
      ],
    );
  }

  void _submit() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MealResultScreen(
          request: _buildRequest(),
          services: widget.services,
        ),
      ),
    );
  }

  Future<void> _editProfile() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            BodyProfileScreen(store: widget.services.bodyProfile),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.services.bodyProfile.profile;
    final kcal = mealTargets(profile, _slot)[Nutrient.energy]!.round();
    final canSubmit = _pantry.isNotEmpty || _seasonal.isNotEmpty;
    final matches = _matches;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          '제철 식단 짜기',
          style: TextStyle(
            color: AppColors.textStrong,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          // 목표 요약
          AppCard(
            color: AppColors.accentSoft,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_slot.label} 목표 약 ${kcal}kcal',
                        style: TextStyle(
                          color: AppColors.textStrong,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        profile == null
                            ? '성인 평균 기준이에요. 내 정보를 넣으면 더 정확해요.'
                            : '내 정보(${profile.sex.label}, ${profile.age}세) 기준이에요.',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _editProfile,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(kMinTapSize, kMinTapSize),
                    foregroundColor: AppColors.primaryDeep,
                  ),
                  child: const Text('내 정보'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 끼니
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SectionLabel('끼니'),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<MealSlot>(
                    segments: [
                      for (final slot in MealSlot.values)
                        ButtonSegment(value: slot, label: Text(slot.label)),
                    ],
                    selected: {_slot},
                    showSelectedIcon: false,
                    onSelectionChanged: (value) =>
                        setState(() => _slot = value.first),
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
          const SizedBox(height: 12),

          // 집 재료
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SectionLabel('우리 집 재료'),
                const SizedBox(height: 2),
                Text(
                  '양(g)은 몰라도 돼요. 비워 두면 1회 기본량으로 계산해요.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('pantry-search'),
                        controller: _search,
                        textInputAction: TextInputAction.done,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: _add,
                        style: TextStyle(color: AppColors.textStrong),
                        decoration: InputDecoration(
                          labelText: '재료 이름 (예: 상추, 닭)',
                          filled: true,
                          fillColor: AppColors.surfaceSoft,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton.filled(
                      tooltip: '재료 추가',
                      onPressed: () => _add(_search.text),
                      icon: const Icon(Icons.add_rounded),
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.warm,
                        foregroundColor: AppColors.warmInk,
                        minimumSize: const Size(kMinTapSize, kMinTapSize),
                      ),
                    ),
                  ],
                ),
                if (matches.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final name in matches)
                        SelectChip(
                          label: '+ $name',
                          semanticsLabel: '$name 추가',
                          selected: false,
                          onTap: () => _add(name),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                if (_pantry.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      '아직 추가한 재료가 없어요.',
                      style: TextStyle(
                        color: AppColors.textSubtle,
                        fontSize: 13,
                      ),
                    ),
                  )
                else
                  for (final entry in _pantry)
                    _PantryRow(entry: entry, onRemove: () => _remove(entry)),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 제철 재료
          if (widget.seasonalNames.isNotEmpty) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SectionLabel('${widget.month}월 제철 재료 더하기'),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final name in widget.seasonalNames.take(10))
                        SelectChip(
                          label: name,
                          semanticsLabel: '제철 $name',
                          selected: _seasonal.contains(name),
                          onTap: () => setState(() {
                            if (!_seasonal.remove(name)) _seasonal.add(name);
                          }),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // 기타 설정
          AppCard(
            padding: const EdgeInsets.fromLTRB(16, 6, 8, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  value: _basics,
                  onChanged: (value) => setState(() => _basics = value),
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '기본 재료는 집에 있어요',
                    style: TextStyle(
                      color: AppColors.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    '쌀밥 · 달걀 · 김치',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: TextField(
                    controller: _exclude,
                    style: TextStyle(color: AppColors.textStrong),
                    decoration: InputDecoration(
                      labelText: '빼고 싶은 재료 (쉼표로 구분)',
                      helperText: '알레르기나 싫어하는 재료',
                      filled: true,
                      fillColor: AppColors.surfaceSoft,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const ValueKey('meal-plan-submit'),
            onPressed: canSubmit ? _submit : null,
            icon: const Icon(Icons.auto_awesome),
            label: const Text('식단 짜기'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.warm,
              foregroundColor: AppColors.warmInk,
              minimumSize: const Size.fromHeight(52),
              textStyle: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          if (!canSubmit) ...[
            const SizedBox(height: 6),
            Text(
              '집 재료나 제철 재료를 하나 이상 골라 주세요.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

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
          fontSize: 15,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// 집 재료 한 줄: 이름 + 양(g) + 빼기
class _PantryRow extends StatelessWidget {
  const _PantryRow({required this.entry, required this.onRemove});

  final _PantryEntry entry;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              entry.name,
              style: TextStyle(
                color: AppColors.textStrong,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          SizedBox(
            width: 96,
            child: TextField(
              controller: entry.grams,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: TextStyle(color: AppColors.textStrong, fontSize: 14),
              decoration: InputDecoration(
                labelText: '${entry.name} 양',
                suffixText: 'g',
                isDense: true,
                filled: true,
                fillColor: AppColors.surfaceSoft,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: '${entry.name} 빼기',
            onPressed: onRemove,
            icon: const Icon(Icons.close_rounded),
            color: AppColors.icon,
          ),
        ],
      ),
    );
  }
}
