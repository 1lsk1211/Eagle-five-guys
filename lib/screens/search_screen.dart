import 'package:flutter/material.dart';

import '../models/food_spot.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// 음식 이름·지역으로 제철 음식을 찾는 화면.
///
/// 결과를 누르면 그 음식을 돌려주며 닫힙니다(`Navigator.pop`).
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.spots, required this.month});

  /// 날짜·카테고리로 거르지 않은 전체 목록.
  final List<FoodSpot> spots;

  /// 이 달에 제철인 음식을 결과 위쪽에 보여줍니다.
  final int month;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _controller.text;
    final results = searchSpots(widget.spots, query, month: widget.month);
    final groups = groupSearchResults(results, query);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: _buildSearchField(),
      ),
      body: query.trim().isEmpty
          ? _buildMessage('🔍', '음식 이름이나 지역으로 검색해 보세요.\n예: 사과, 제주, 수산물')
          : results.isEmpty
          ? _buildMessage('🍽️', "'$query'에 맞는 제철 음식이 없어요.")
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 10),
                  child: Text(
                    groups.length == 1
                        ? '검색 결과 ${results.length}곳'
                        : '음식 ${groups.length}종류 · ${results.length}곳',
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (groups.length == 1)
                  for (final spot in results) _buildResult(spot)
                else
                  for (final (index, group) in groups.indexed)
                    _buildGroup(group, query: query, expanded: index == 0),
              ],
            ),
    );
  }

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: TextField(
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.search,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: '음식 이름, 지역 검색',
          hintStyle: const TextStyle(color: AppColors.textSubtle, fontSize: 14),
          prefixIcon: const Icon(Icons.search_rounded, color: AppColors.icon),
          suffixIcon: _controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: '지우기',
                  icon: const Icon(Icons.close_rounded, size: 20),
                  color: AppColors.icon,
                  onPressed: () => setState(_controller.clear),
                ),
          filled: true,
          fillColor: Colors.white,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.primary),
          ),
        ),
      ),
    );
  }

  /// 이름이 같은 음식 묶음. 누르면 지역별 결과를 펼치거나 접습니다.
  Widget _buildGroup(
    ({String name, List<FoodSpot> spots}) group, {
    required String query,
    required bool expanded,
  }) {
    final first = group.spots.first;
    final anyInSeason = group.spots.any((s) => s.isInSeason(widget.month));
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        // 검색어가 바뀌면 펼침 상태를 처음으로 되돌립니다.
        key: PageStorageKey('$query|${group.name}'),
        initiallyExpanded: expanded,
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 14),
        childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        iconColor: AppColors.icon,
        collapsedIconColor: AppColors.chevron,
        leading: Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.categoryTile(first.category),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Text(first.emoji, style: const TextStyle(fontSize: 20)),
        ),
        title: Text.rich(
          TextSpan(
            text: group.name,
            children: [
              TextSpan(
                text: '  ${group.spots.length}곳',
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          style: const TextStyle(
            color: AppColors.textStrong,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        subtitle: Text(
          anyInSeason ? '${first.category} · 지금 제철' : first.category,
          style: TextStyle(
            color: anyInSeason ? AppColors.primary : AppColors.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        children: [for (final spot in group.spots) _buildResult(spot)],
      ),
    );
  }

  Widget _buildResult(FoodSpot spot) {
    final inSeason = spot.isInSeason(widget.month);
    return InfoRow(
      leading: Container(
        width: 46,
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.categoryTile(spot.category),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Text(spot.emoji, style: const TextStyle(fontSize: 24)),
      ),
      title: '${spot.region} ${spot.name}',
      subtitle: '${spot.province} · ${spot.category} · 제철 ${spot.monthsLabel}',
      subtitleMaxLines: 1,
      onTap: () => Navigator.of(context).pop(spot),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: inSeason ? AppColors.surfaceSoft : AppColors.border,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          inSeason ? '지금 제철' : '${spot.nextSeasonMonth(widget.month)}월부터',
          style: TextStyle(
            color: inSeason ? AppColors.primary : AppColors.textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _buildMessage(String emoji, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 40)),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
