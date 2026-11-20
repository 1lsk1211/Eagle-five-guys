import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/ingredient_option.dart';
import '../models/meal_plan.dart';
import '../models/nutrition.dart';
import '../theme.dart';
import '../utils/intake_target.dart';
import '../widgets/common.dart';
import 'body_profile_screen.dart';
import 'ingredient_picker_screen.dart';
import 'meal_result_screen.dart';

/// 식단 짜기 1단계: 집 재료·제철 재료·끼니 고르기
class MealInputScreen extends StatefulWidget {
  const MealInputScreen({
    super.key,
    required this.services,
    required this.month,
    required this.seasonalNames,
    required this.knownNames,
    this.catalog = const [],
    this.now,
  });

  final MealPlanServices services;
  final int month;

  /// 이번 달 제철 재료 이름 (큰 분류)
  final List<String> seasonalNames;

  /// 검색 추천에 쓰는 재료 이름 전체
  final List<String> knownNames;

  /// "전체 재료에서 고르기"에 보여줄 재료. 비어 있으면 버튼 숨김
  final List<IngredientOption> catalog;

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

  /// 전체 재료에서 고른, 이번 달 제철이 아닌 재료
  final _extras = <String>{};
  late MealSlot _slot = _slotFor(widget.now ?? DateTime.now());

  /// "빼고 싶은 재료" 스위치. 켜야 입력칸이 열리고, 꺼 두면 적은 내용은 안 씀
  bool _excludeOn = false;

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

  /// 전체 재료 화면을 열고, 고른 재료를 제철/그 밖으로 나눠 담음
  Future<void> _openCatalog() async {
    final picked = await Navigator.of(context).push<Set<String>>(
      MaterialPageRoute(
        builder: (_) => IngredientPickerScreen(
          options: widget.catalog,
          selected: {..._seasonal, ..._extras},
        ),
      ),
    );
    if (picked == null || !mounted) return;
    final seasonal = widget.seasonalNames.toSet();
    setState(() {
      _seasonal
        ..clear()
        ..addAll(picked.where(seasonal.contains));
      _extras
        ..clear()
        ..addAll(picked.where((name) => !seasonal.contains(name)));
    });
  }

  MealPlanRequest _buildRequest() {
    final taste = widget.services.taste.ingredientSummary();
    return MealPlanRequest(
      month: widget.month,
      slot: _slot,
      pantry: [
        for (final entry in _pantry)
          PantryItem(
            name: entry.name,
            grams: double.tryParse(entry.grams.text.trim()),
          ),
        // 제철이 아닌 재료는 집 재료처럼 보냄 (서버 약속은 그대로)
        for (final name in _extras)
          if (!_pantry.any((entry) => entry.name == name))
            PantryItem(name: name),
      ],
      seasonal: _seasonal.toList(),
      target: mealTargets(widget.services.bodyProfile.profile, _slot),
      profile: widget.services.bodyProfile.profile,
      // 쌀밥·달걀·김치는 항상 있는 걸로 침 (빼려면 "빼고 싶은 재료"에 적음)
      basics: true,
      likes: taste.likes,
      dislikes: taste.dislikes,
      exclude: [
        if (_excludeOn)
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
        builder: (_) => BodyProfileScreen(store: widget.services.bodyProfile),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.services.bodyProfile.profile;
    final kcal = mealTargets(profile, _slot)[Nutrient.energy]!.round();
    // 칩으로는 앞의 10개 + 전체 재료에서 고른 제철 재료
    final seasonalChips = {...widget.seasonalNames.take(10), ..._seasonal};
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
            fontSize: 17,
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
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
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
                  '양(g)은 비워 두면 1회 기본량으로 계산해요.',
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
                          hintText: '예: 상추, 닭',
                          hintStyle: TextStyle(color: AppColors.textMuted),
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
                if (_pantry.isNotEmpty) const SizedBox(height: 8),
                for (final entry in _pantry)
                  _PantryRow(entry: entry, onRemove: () => _remove(entry)),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 제철 재료 + 전체 재료에서 고르기
          if (widget.seasonalNames.isNotEmpty || widget.catalog.isNotEmpty) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SectionLabel('${widget.month}월 제철 재료 더하기'),
                  const SizedBox(height: 6),
                  if (seasonalChips.isEmpty)
                    Text(
                      '이번 달에 등록된 제철 재료가 없어요.',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final name in seasonalChips)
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
                  if (_extras.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      '고른 다른 재료 (누르면 빠져요)',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final name in _extras)
                          SelectChip(
                            label: name,
                            semanticsLabel: '$name 빼기',
                            selected: true,
                            onTap: () => setState(() => _extras.remove(name)),
                          ),
                      ],
                    ),
                  ],
                  if (widget.catalog.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const ValueKey('open-catalog'),
                        onPressed: _openCatalog,
                        icon: const Icon(Icons.chevron_right_rounded, size: 18),
                        iconAlignment: IconAlignment.end,
                        label: Text('전체 재료 ${widget.catalog.length}개에서 고르기'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.primaryDeep,
                          minimumSize: const Size(0, kMinTapSize),
                          padding: EdgeInsets.zero,
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // 빼고 싶은 재료: 스위치를 켜면 입력칸이 열림
          AppCard(
            padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
            child:
                // 스위치 줄의 누름 효과가 카드 색에 안 가려지게 카드 위에 투명한 면을 하나 둠
                Material(
                  type: MaterialType.transparency,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        key: const ValueKey('exclude-switch'),
                        value: _excludeOn,
                        onChanged: (value) =>
                            setState(() => _excludeOn = value),
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '빼고 싶은 재료',
                          style: TextStyle(
                            color: AppColors.textStrong,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (_excludeOn)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(0, 2, 8, 10),
                          child: TextField(
                            key: const ValueKey('exclude-field'),
                            controller: _exclude,
                            autofocus: true,
                            style: TextStyle(color: AppColors.textStrong),
                            decoration: InputDecoration(
                              hintText: '예: 땅콩, 새우',
                              hintStyle: TextStyle(color: AppColors.textMuted),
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
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const ValueKey('meal-plan-submit'),
            onPressed: _submit,
            icon: const Icon(Icons.auto_awesome),
            label: const Text('식단 짜기'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.warm,
              foregroundColor: AppColors.warmInk,
              minimumSize: const Size.fromHeight(52),
              textStyle: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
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
          fontSize: 14,
          fontWeight: FontWeight.w700,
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
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          SizedBox(
            width: 96,
            // 숫자는 오른쪽, 끝에 g 고정. 비우면 "기본량"
            // 화면 읽기용으로 어떤 재료의 양인지 붙임
            child: Semantics(
              label: '${entry.name} 양, 그램',
              child: TextField(
                controller: entry.grams,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: AppColors.textStrong,
                  fontSize: 14,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                decoration: InputDecoration(
                  hintText: '기본량',
                  hintStyle: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 13,
                  ),
                  // suffixText는 칸이 비어 있으면 숨겨져서, 늘 보이게 아이콘 자리에 둠
                  suffixIcon: Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Text(
                      'g',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  suffixIconConstraints: const BoxConstraints(),
                  isDense: true,
                  filled: true,
                  fillColor: AppColors.surfaceSoft,
                  contentPadding: const EdgeInsets.fromLTRB(10, 11, 4, 11),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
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
