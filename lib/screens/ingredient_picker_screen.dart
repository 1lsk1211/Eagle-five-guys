import 'package:flutter/material.dart';

import '../models/food_spot.dart';
import '../models/ingredient_option.dart';
import '../theme.dart';
import '../utils/hangul.dart';
import '../widgets/common.dart';

/// 전체 재료에서 고르는 화면. 제철인 것부터 보여주고 배지로 철을 알려줌
///
/// "고르기 완료"를 누르면 고른 재료 이름을 돌려주면서 닫힘 (`Navigator.pop`)
class IngredientPickerScreen extends StatefulWidget {
  const IngredientPickerScreen({
    super.key,
    required this.options,
    required this.selected,
  });

  final List<IngredientOption> options;

  /// 들어올 때 이미 골라 둔 재료 이름
  final Set<String> selected;

  @override
  State<IngredientPickerScreen> createState() => _IngredientPickerScreenState();
}

class _IngredientPickerScreenState extends State<IngredientPickerScreen> {
  final _search = TextEditingController();
  late final _selected = {...widget.selected};
  String _category = allCategory;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<IngredientOption> get _visible {
    final query = HangulQuery(_search.text);
    return [
      for (final option in widget.options)
        if ((_category == allCategory || option.category == _category) &&
            (query.isEmpty || query.matches(option.name)))
          option,
    ];
  }

  void _toggle(String name) => setState(() {
    if (!_selected.remove(name)) _selected.add(name);
  });

  @override
  Widget build(BuildContext context) {
    // 실제로 있는 카테고리만 탭으로
    final present = {for (final option in widget.options) option.category};
    final categories = [
      allCategory,
      for (final category in foodCategories)
        if (present.contains(category)) category,
    ];
    final visible = _visible;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          '전체 재료',
          style: TextStyle(
            color: AppColors.textStrong,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: TextField(
              key: const ValueKey('catalog-search'),
              controller: _search,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              style: TextStyle(color: AppColors.textStrong, fontSize: 15),
              decoration: InputDecoration(
                hintText: '재료 검색 (예: 시금치, ㅅㄱㅊ)',
                hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 14),
                prefixIcon: Icon(Icons.search_rounded, color: AppColors.icon),
                filled: true,
                fillColor: AppColors.card,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final category in categories)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: SelectChip(
                      label: category,
                      selected: category == _category,
                      onTap: () => setState(() => _category = category),
                      semanticsLabel: '$category 필터',
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: visible.isEmpty
                ? Center(
                    child: Text(
                      '찾는 재료가 없어요.',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    itemCount: visible.length,
                    itemBuilder: (context, index) {
                      final option = visible[index];
                      return _OptionRow(
                        option: option,
                        selected: _selected.contains(option.name),
                        onTap: () => _toggle(option.name),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: FilledButton(
                key: const ValueKey('catalog-done'),
                onPressed: () => Navigator.of(context).pop(_selected),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.warm,
                  foregroundColor: AppColors.warmInk,
                  minimumSize: const Size.fromHeight(52),
                  textStyle: const TextStyle(fontWeight: FontWeight.w800),
                ),
                child: Text(
                  _selected.isEmpty ? '고르기 완료' : '${_selected.length}개 고르기 완료',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 재료 한 줄: 체크 + 이모지 + 이름 + 철 배지
class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final IngredientOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (badgeColor, badgeInk) = switch (option.stage) {
      SeasonStage.peak => (AppColors.successSoft, AppColors.successDeep),
      SeasonStage.available => (AppColors.accentSoft, AppColors.primaryDeep),
      SeasonStage.off =>
        option.startsNextMonth == null
            ? (AppColors.neutralSoft, AppColors.textMuted)
            : (AppColors.accentSoft, AppColors.primaryDeep),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          container: true,
          button: true,
          selected: selected,
          label: '${option.name}, ${option.badge}',
          excludeSemantics: true,
          onTap: onTap,
          child: InkWell(
            key: ValueKey('catalog-${option.name}'),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Icon(
                      selected
                          ? Icons.check_box_rounded
                          : Icons.check_box_outline_blank_rounded,
                      color: selected ? AppColors.primary : AppColors.chevron,
                    ),
                    const SizedBox(width: 10),
                    Text(option.emoji, style: const TextStyle(fontSize: 20)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        option.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.textStrong,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        option.badge,
                        style: TextStyle(
                          color: badgeInk,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
