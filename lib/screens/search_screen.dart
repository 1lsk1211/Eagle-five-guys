import 'package:flutter/material.dart';

import '../models/food_spot.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// 음식 이름·지역으로 제철 음식을 찾는 화면.
///
/// 검색 결과는 음식 이름별 폴더("사과", "청사과" …)로만 보여주고,
/// 폴더를 누르면 그 음식의 지역별 목록([SearchFolderScreen])이 열립니다.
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

  /// 폴더 안에서 고른 음식을 받아 검색 화면도 같이 닫습니다.
  Future<void> _openFolder(({String name, List<FoodSpot> spots}) group) async {
    final spot = await Navigator.of(context).push<FoodSpot>(
      MaterialPageRoute(
        builder: (_) => SearchFolderScreen(
          name: group.name,
          spots: group.spots,
          month: widget.month,
        ),
      ),
    );
    if (spot != null && mounted) Navigator.of(context).pop(spot);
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
                  // 입력할 때마다 결과 개수를 읽어 줍니다.
                  child: Semantics(
                    container: true,
                    liveRegion: true,
                    child: Text(
                      '음식 ${groups.length}종류 · ${results.length}곳',
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                // 검색 결과는 항상 음식 이름별 폴더(사과, 청사과 …)로만 보여주고,
                // 폴더를 열어야 지역별 음식이 나옵니다.
                for (final group in groups)
                  _FolderRow(
                    key: ValueKey('search-folder-${group.name}'),
                    name: group.name,
                    spots: group.spots,
                    month: widget.month,
                    onTap: () => _openFolder(group),
                  ),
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
          constraints: const BoxConstraints(minHeight: 48),
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.borderStrong),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.borderStrong),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.primary),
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
            ExcludeSemantics(
              child: Text(emoji, style: const TextStyle(fontSize: 40)),
            ),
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

/// 같은 이름 음식의 지역별 목록. "사과" 폴더를 열면 나오는 화면입니다.
///
/// 지금 제철인 지역과 다른 달에 제철인 지역을 나눠 보여주고, 지역을 누르면
/// 그 음식을 돌려주며 닫힙니다.
class SearchFolderScreen extends StatelessWidget {
  const SearchFolderScreen({
    super.key,
    required this.name,
    required this.spots,
    required this.month,
  });

  final String name;
  final List<FoodSpot> spots;
  final int month;

  @override
  Widget build(BuildContext context) {
    final inSeason = [
      for (final spot in spots)
        if (spot.isInSeason(month)) spot,
    ];
    final later = [
      for (final spot in spots)
        if (!spot.isInSeason(month)) spot,
    ];
    final first = spots.first;

    Widget row(FoodSpot spot) => SpotResultRow(
      spot: spot,
      month: month,
      regionOnly: true,
      onTap: () => Navigator.of(context).pop(spot),
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          '${first.emoji} $name',
          semanticsLabel: name,
          style: const TextStyle(
            color: AppColors.textStrong,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          _FolderSummary(
            spot: first,
            total: spots.length,
            inSeason: inSeason.length,
            month: month,
          ),
          const SizedBox(height: 18),
          if (inSeason.isNotEmpty) ...[
            _SectionLabel('$month월 지금 제철 · ${inSeason.length}곳'),
            for (final spot in inSeason) row(spot),
            const SizedBox(height: 10),
          ],
          if (later.isNotEmpty) ...[
            _SectionLabel('다른 달에 제철 · ${later.length}곳'),
            for (final spot in later) row(spot),
          ],
        ],
      ),
    );
  }
}

/// 검색 결과 한 줄(음식 한 지역).
class SpotResultRow extends StatelessWidget {
  const SpotResultRow({
    super.key,
    required this.spot,
    required this.month,
    required this.onTap,
    this.regionOnly = false,
  });

  final FoodSpot spot;
  final int month;
  final VoidCallback onTap;

  /// 폴더 안처럼 음식 이름이 이미 보일 때는 지역만 제목으로 씁니다.
  /// `논공 찰딸기`처럼 큰 분류와 이름이 다른 세부 품목은 이름까지 보여줍니다.
  final bool regionOnly;

  @override
  Widget build(BuildContext context) {
    final inSeason = spot.isInSeason(month);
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
      title: regionOnly && spot.name.trim() == spot.groupName
          ? spot.region
          : spot.regionalName,
      subtitle: regionOnly
          ? '${spot.province} · 제철 ${spot.monthsLabel}'
          : '${spot.province} · ${spot.category} · 제철 ${spot.monthsLabel}',
      subtitleMaxLines: 1,
      onTap: onTap,
      trailing: _SeasonBadge(spot: spot, month: month, inSeason: inSeason),
    );
  }
}

class _SeasonBadge extends StatelessWidget {
  const _SeasonBadge({
    required this.spot,
    required this.month,
    required this.inSeason,
  });

  final FoodSpot spot;
  final int month;
  final bool inSeason;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: inSeason ? AppColors.surfaceSoft : AppColors.neutralSoft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        inSeason ? '지금 제철' : '${spot.nextSeasonMonth(month)}월부터',
        style: TextStyle(
          color: inSeason ? AppColors.primary : AppColors.textMuted,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// 같은 이름 음식 여러 지역을 묶은 "폴더" 한 줄. 이모지 타일 뒤에 카드가
/// 겹쳐 쌓인 모양으로 여러 개가 들어 있다는 걸 보여줍니다.
class _FolderRow extends StatelessWidget {
  const _FolderRow({
    super.key,
    required this.name,
    required this.spots,
    required this.month,
    required this.onTap,
  });

  final String name;
  final List<FoodSpot> spots;
  final int month;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final first = spots.first;
    final inSeason = spots.where((s) => s.isInSeason(month)).length;
    final season = inSeason > 0
        ? '지금 제철 $inSeason곳'
        : '${_nextMonth(spots, month)}월부터 제철';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        container: true,
        button: true,
        label: '$name 폴더, ${spots.length}곳, $season',
        hint: '지역 목록 열기',
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              child: Row(
                children: [
                  _StackedTile(spot: first),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textStrong,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(100),
                              ),
                              child: Text(
                                '${spots.length}곳',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${first.category} · $season',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: inSeason > 0
                                ? AppColors.primary
                                : AppColors.textMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.chevron,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static int _nextMonth(List<FoodSpot> spots, int month) {
    final months = [for (final s in spots) s.nextSeasonMonth(month)];
    // 이번 달부터 가장 가까운 달.
    months.sort((a, b) => ((a - month) % 12).compareTo((b - month) % 12));
    return months.first;
  }
}

/// 폴더 느낌을 주는 겹친 타일(뒤에 두 장, 앞에 이모지).
class _StackedTile extends StatelessWidget {
  const _StackedTile({required this.spot});

  final FoodSpot spot;

  @override
  Widget build(BuildContext context) {
    final tile = AppColors.categoryTile(spot.category);
    final edge = AppColors.category(spot.category);
    BoxDecoration card(Color color) => BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: edge.withValues(alpha: .55)),
    );
    return SizedBox(
      width: 54,
      height: 52,
      child: Stack(
        children: [
          Positioned(
            left: 8,
            top: 0,
            child: Container(width: 46, height: 44, decoration: card(tile)),
          ),
          Positioned(
            left: 4,
            top: 3,
            child: Container(width: 46, height: 45, decoration: card(tile)),
          ),
          Positioned(
            left: 0,
            top: 6,
            child: Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              clipBehavior: Clip.antiAlias,
              decoration: card(Colors.white),
              child: _GroupThumb(spot: spot, emojiSize: 24),
            ),
          ),
        ],
      ),
    );
  }
}

/// 큰 분류의 대표 이미지. 이미지가 없거나 불러오지 못하면 이모지를 보여줍니다.
class _GroupThumb extends StatelessWidget {
  const _GroupThumb({required this.spot, required this.emojiSize});

  final FoodSpot spot;
  final double emojiSize;

  @override
  Widget build(BuildContext context) {
    final emoji = Text(spot.emoji, style: TextStyle(fontSize: emojiSize));
    final url = spot.groupImageUrl;
    if (url == null) return emoji;
    return Image.network(
      url,
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => Center(child: emoji),
    );
  }
}

/// 폴더 화면 맨 위 요약 카드.
class _FolderSummary extends StatelessWidget {
  const _FolderSummary({
    required this.spot,
    required this.total,
    required this.inSeason,
    required this.month,
  });

  final FoodSpot spot;
  final int total;
  final int inSeason;
  final int month;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.categoryTile(spot.category),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              clipBehavior: Clip.antiAlias,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: _GroupThumb(spot: spot, emojiSize: 30),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '전국 $total곳에서 나요',
                  style: const TextStyle(
                    color: AppColors.textStrong,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (spot.groupDescription case final description?) ...[
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: const TextStyle(
                      color: AppColors.textStrong,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  inSeason > 0
                      ? '$month월엔 $inSeason곳이 제철이에요. 지역을 골라 지도에서 보세요.'
                      : '$month월엔 제철인 곳이 없어요. 다음 제철 달로 지도에서 보여 드려요.',
                  style: const TextStyle(
                    color: AppColors.textBody,
                    fontSize: 12,
                    height: 1.4,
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Semantics(
        container: true,
        header: true,
        child: Text(
          text,
          style: const TextStyle(
            color: AppColors.text,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
