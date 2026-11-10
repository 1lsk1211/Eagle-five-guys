import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/account.dart';
import '../data/ai_chef.dart';
import '../data/food_repository.dart';
import '../data/saved_foods.dart';
import '../models/food_spot.dart';
import '../theme.dart';
import '../theme_mode.dart';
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
    this.themeMode,
  });

  final FoodRepository repository;
  final DateTime initialDate;

  /// 화면 모드(라이트·다크·시스템) 설정. MY 화면에서 바꿉니다.
  final ThemeModeController? themeMode;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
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
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  /// 앱으로 돌아올 때, 지금 인터넷 없이 보던 중이면 조용히 다시 받아 봅니다.
  /// 받는 동안에도 보던 화면은 그대로 두고, 성공했을 때만 바꿉니다.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _retryIfOffline();
  }

  Future<void> _retryIfOffline() async {
    final current = await _dataFuture;
    if (!current.offline) return;
    final fresh = await widget.repository.load();
    if (!mounted || fresh.offline) return;
    setState(() {
      _dataFuture = Future.value(fresh);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
    // 상태 표시줄 아이콘도 모드에 맞춰 밝게/어둡게 바꿉니다.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              _Header(today: _today, onSearch: _openSearch),
              // 메뉴 바는 화면 위에 떠 있고, 뒤로 콘텐츠가 비쳐 보입니다.
              // 각 화면은 맨 아래에 kFloatingNavSpace만큼 여백을 둡니다.
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: FutureBuilder<FoodData>(
                        future: _dataFuture,
                        builder: (context, snapshot) {
                          final data = snapshot.data;
                          if (data == null) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          return _buildTabs(data);
                        },
                      ),
                    ),
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 12,
                      child: _BottomNavigation(
                        currentIndex: _tabIndex,
                        onTap: (index) => setState(() => _tabIndex = index),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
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
          lastMonthCount: uniqueByGroup(
            filterSpots(data.spots, month: (month + 10) % 12 + 1),
          ).length,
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
          // 서버에 못 닿았으면 카카오 지도도 못 불러오니 앱에 그려 둔 지도를 씁니다.
          offline: data.offline,
        ),
        MyScreen(
          data: data,
          onReload: _reload,
          savedFoods: _savedFoods,
          onOpenSaved: () => _openSaved(data),
          onShowDetails: _showDetails,
          month: month,
          account: _account,
          themeMode: widget.themeMode,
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
      color: AppColors.background,
      padding: const EdgeInsets.fromLTRB(20, 10, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${today.month}월 ${today.day}일 $weekday요일',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Semantics(
                  container: true,
                  header: true,
                  child: Text(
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
        backgroundColor: AppColors.card,
        fixedSize: const Size(44, 44),
      ),
    );
  }
}

/// 화면 아래에 떠 있는 알약 모양 메뉴 바.
///
/// 하나로 이어진 반투명 바 안에 탭 4개가 있고, 고른 탭만 감빛 알약으로
/// 넓어지며 이름이 보입니다. 나머지 탭은 아이콘만 보여줍니다.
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

  /// 고른 탭이 다른 탭보다 몇 배 넓은지.
  static const _selectedFlex = 2.1;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(kFloatingNavHeight / 2));
    // 그림자는 잘리지 않게 바깥에, 흐림 효과는 둥근 모양 안쪽에 둡니다.
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Color(0x291C1B19),
            blurRadius: 30,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            height: kFloatingNavHeight,
            padding: const EdgeInsets.symmetric(horizontal: 7),
            decoration: BoxDecoration(
              color: AppColors.card.withValues(alpha: .84),
              borderRadius: radius,
              border: Border.all(color: const Color(0x141C1B19)),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final unit =
                    constraints.maxWidth / (_selectedFlex + _items.length - 1);
                return Row(
                  children: [
                    for (final (index, (icon, selectedIcon, label, spoken))
                        in _items.indexed)
                      _NavItem(
                        key: ValueKey('nav-$label'),
                        width: index == currentIndex
                            ? unit * _selectedFlex
                            : unit,
                        icon: index == currentIndex ? selectedIcon : icon,
                        label: label,
                        semanticsLabel:
                            '$spoken 탭, ${index + 1}/${_items.length}',
                        selected: index == currentIndex,
                        onTap: () => onTap(index),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    super.key,
    required this.width,
    required this.icon,
    required this.label,
    required this.semanticsLabel,
    required this.selected,
    required this.onTap,
  });

  final double width;
  final IconData icon;
  final String label;
  final String semanticsLabel;
  final bool selected;
  final VoidCallback onTap;

  static const _duration = Duration(milliseconds: 260);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: semanticsLabel,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: _duration,
          curve: Curves.easeOutCubic,
          width: width,
          height: kFloatingNavHeight,
          alignment: Alignment.center,
          // 보이는 알약(50)은 바(64)보다 조금 작게, 누르는 영역은 바 높이 전체.
          child: AnimatedContainer(
            duration: _duration,
            curve: Curves.easeOutCubic,
            height: 50,
            margin: const EdgeInsets.symmetric(horizontal: 1),
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(25),
              boxShadow: selected
                  ? const [
                      BoxShadow(
                        color: Color(0x59C3410D),
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: ClipRect(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 23,
                    color: selected ? AppColors.onPrimary : AppColors.inactive,
                  ),
                  // 고른 탭만 이름이 나타납니다.
                  AnimatedSize(
                    duration: _duration,
                    curve: Curves.easeOutCubic,
                    child: selected
                        ? Padding(
                            padding: const EdgeInsets.only(left: 7),
                            child: Text(
                              label,
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                color: AppColors.onPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
