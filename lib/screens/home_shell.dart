import 'package:flutter/material.dart';

import '../data/account.dart';
import '../data/ai_chef.dart';
import '../data/food_repository.dart';
import '../data/saved_foods.dart';
import '../models/food_spot.dart';
import '../theme.dart';
import '../utils/dates.dart';
import '../widgets/common.dart';
import '../widgets/food_detail_sheet.dart';
import 'ai_chef_screen.dart';
import 'calendar_screen.dart';
import 'home_screen.dart';
import 'map_screen.dart';
import 'my_screen.dart';
import 'saved_screen.dart';
import 'search_screen.dart';

/// 앱 전체가 공유하는 상태(선택 날짜, 카테고리, 선택한 핀, 데이터)를 들고
/// 하단 탭 4개를 보여줍니다.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.repository,
    required this.initialDate,
  });

  final FoodRepository repository;
  final DateTime initialDate;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _calendarTab = 1;
  static const _mapTab = 2;

  int _tabIndex = _mapTab;
  late final DateTime _today = dateOnly(widget.initialDate);
  late DateTime _selectedDate = _today;
  String _category = allCategory;
  int? _selectedSpotId;
  late Future<FoodData> _dataFuture = widget.repository.load();
  final _savedFoods = SavedFoods()..load();
  final _aiChef = AiChef();
  final _account = Account();

  /// 검색에서 음식을 고를 때마다 1씩 올려 지도가 그 핀으로 이동하게 합니다.
  int _mapFocusRequest = 0;

  // setState 콜백이 Future를 반환하면 예외가 나므로 화살표 대신 블록으로 씁니다.
  void _reload() => setState(() {
    _dataFuture = widget.repository.load();
  });

  void _setDate(DateTime date) => setState(() => _selectedDate = date);

  void _setCategory(String category) => setState(() => _category = category);

  @override
  void dispose() {
    _savedFoods.dispose();
    _account.dispose();
    super.dispose();
  }

  /// 상세 시트를 엽니다. "다른 산지"를 보여주려고 전체 목록도 넘깁니다.
  Future<void> _showDetails(FoodSpot spot) async {
    final data = await _dataFuture;
    if (!mounted) return;
    showFoodDetails(
      context,
      spot,
      _savedFoods,
      allSpots: data.spots,
      month: _selectedDate.month,
    );
  }

  Future<void> _openSearch() async {
    final data = await _dataFuture;
    if (!mounted) return;
    final spot = await Navigator.of(context).push<FoodSpot>(
      MaterialPageRoute(
        builder: (_) =>
            SearchScreen(spots: data.spots, month: _selectedDate.month),
      ),
    );
    if (spot != null) _showOnMap(spot);
  }

  void _askChef(String question, List<FoodSpot> seasonal) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AiChefScreen(
          chef: _aiChef,
          month: _selectedDate.month,
          // `성주 토마토`, `논공 찰토마토`처럼 지역별로 흩어진 이름 대신 큰 분류로 보냅니다.
          foods: [for (final spot in seasonal) spot.groupName],
          initialQuestion: question,
        ),
      ),
    );
  }

  Future<void> _openSaved(FoodData data) async {
    final spot = await Navigator.of(context).push<FoodSpot>(
      MaterialPageRoute(
        builder: (_) => SavedScreen(
          spots: data.spots,
          savedFoods: _savedFoods,
          month: _selectedDate.month,
        ),
      ),
    );
    if (spot != null) _showOnMap(spot);
  }

  /// 고른 음식을 지도에서 보여줍니다. 지금 제철이 아니면 지도에 핀이 없으므로
  /// 다음 제철 달의 1일로 날짜를 옮깁니다.
  void _showOnMap(FoodSpot spot) => setState(() {
    final current = _selectedDate.month;
    if (!spot.isInSeason(current)) {
      final month = spot.nextSeasonMonth(current);
      _selectedDate = DateTime(
        _selectedDate.year + (month < current ? 1 : 0),
        month,
      );
    }
    _category = allCategory;
    _selectedSpotId = spot.id;
    _tabIndex = _mapTab;
    _mapFocusRequest++;
  });

  /// 선택한 핀이 지금 필터에 없으면 첫 번째 핀을 대신 보여줍니다.
  FoodSpot? _resolveSelected(List<FoodSpot> visible) {
    if (visible.isEmpty) return null;
    return visible.firstWhere(
      (spot) => spot.id == _selectedSpotId,
      orElse: () => visible.first,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _Header(today: _today, onSearch: _openSearch),
            Expanded(
              child: FutureBuilder<FoodData>(
                future: _dataFuture,
                builder: (context, snapshot) {
                  final data = snapshot.data;
                  if (data == null) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return _buildTabs(data);
                },
              ),
            ),
            _BottomNavigation(
              currentIndex: _tabIndex,
              onTap: (index) => setState(() => _tabIndex = index),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabs(FoodData data) {
    final month = _selectedDate.month;
    final seasonal = filterSpots(data.spots, month: month);
    final visibleOnMap = filterSpots(
      data.spots,
      month: month,
      category: _category,
    );

    // IndexedStack은 탭을 바꿔도 화면을 유지하므로 카카오 지도(WebView)가
    // 매번 다시 로드되지 않습니다.
    return IndexedStack(
      index: _tabIndex,
      children: [
        HomeScreen(
          selectedDate: _selectedDate,
          onDateChanged: _setDate,
          seasonalSpots: seasonal,
          onShowDetails: _showDetails,
          onOpenCalendar: () => setState(() => _tabIndex = _calendarTab),
          onAskChef: (question) => _askChef(question, seasonal),
        ),
        CalendarScreen(
          selectedDate: _selectedDate,
          today: _today,
          onDateChanged: _setDate,
          seasonalSpots: seasonal,
          onShowDetails: _showDetails,
        ),
        MapScreen(
          selectedDate: _selectedDate,
          onDateChanged: _setDate,
          category: _category,
          onCategoryChanged: _setCategory,
          spots: visibleOnMap,
          selectedSpot: _resolveSelected(visibleOnMap),
          onSpotSelected: (id) => setState(() => _selectedSpotId = id),
          onShowDetails: _showDetails,
          focusRequest: _mapFocusRequest,
        ),
        MyScreen(
          data: data,
          onReload: _reload,
          savedFoods: _savedFoods,
          onOpenSaved: () => _openSaved(data),
          onShowDetails: _showDetails,
          month: month,
          account: _account,
        ),
      ],
    );
  }
}

/// 맨 위 머리글(디자인 시안처럼 오늘 날짜 + 앱 이름 + 검색).
class _Header extends StatelessWidget {
  const _Header({required this.today, required this.onSearch});

  final DateTime today;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final weekday = weekdayLabels[today.weekday % 7];
    return Container(
      // 머리글과 본문 사이에 가는 선을 둡니다.
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 10, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${today.month}월 ${today.day}일 $weekday요일',
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Semantics(
                  container: true,
                  header: true,
                  child: const Text(
                    '제철밥상',
                    style: TextStyle(
                      color: AppColors.textStrong,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _headerButton(Icons.search_rounded, '검색', onSearch),
          _headerButton(
            Icons.notifications_none_rounded,
            '알림',
            () => showComingSoon(context),
          ),
        ],
      ),
    );
  }

  /// 보이는 동그라미는 40, 누르는 영역은 테마 설정(padded)으로 48입니다.
  Widget _headerButton(IconData icon, String tooltip, VoidCallback onTap) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      icon: Icon(icon, size: 21),
      style: IconButton.styleFrom(
        foregroundColor: AppColors.textStrong,
        backgroundColor: Colors.white,
        fixedSize: const Size(46, 46),
        side: const BorderSide(color: AppColors.border),
      ),
    );
  }
}

class _BottomNavigation extends StatelessWidget {
  const _BottomNavigation({required this.currentIndex, required this.onTap});

  final int currentIndex;
  final ValueChanged<int> onTap;

  /// (아이콘, 선택된 아이콘, 화면 글자, 스크린리더가 읽을 이름)
  static const _items = [
    (Icons.home_outlined, Icons.home_rounded, '홈', '홈'),
    (Icons.calendar_month_outlined, Icons.calendar_month_rounded, '캘린더', '캘린더'),
    (Icons.map_outlined, Icons.map_rounded, '지도', '지도'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'MY', '내 정보'),
  ];

  @override
  Widget build(BuildContext context) {
    // Material 위에 그려야 누를 때 물결 효과가 보입니다.
    return Material(
      color: Colors.white,
      child: Container(
        constraints: const BoxConstraints(minHeight: 68),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            for (final (index, (icon, selectedIcon, label, spoken))
                in _items.indexed)
              Expanded(
                child: _NavItem(
                  icon: index == currentIndex ? selectedIcon : icon,
                  label: label,
                  semanticsLabel: '$spoken 탭, ${index + 1}/${_items.length}',
                  selected: index == currentIndex,
                  onTap: () => onTap(index),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.semanticsLabel,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String semanticsLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.inactive;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: semanticsLabel,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 선택된 탭은 색뿐 아니라 채워진 아이콘·굵은 글자로도 구분됩니다.
              SizedBox(
                height: 30,
                child: Icon(icon, size: 24, color: color),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: selected ? AppColors.primary : AppColors.textSubtle,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
