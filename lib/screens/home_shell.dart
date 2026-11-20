import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/account.dart';
import '../data/ai_chef.dart';
import '../data/body_profile_store.dart';
import '../data/demo_composition.dart';
import '../data/feedback_uploader.dart';
import '../data/food_repository.dart';
import '../data/location_provider.dart';
import '../data/meal_plan_api.dart';
import '../data/meal_plan_cache.dart';
import '../data/my_place.dart';
import '../data/saved_foods.dart';
import '../data/season_alert_center.dart';
import '../data/season_notifier.dart';
import '../data/taste_model.dart';
import '../models/food_spot.dart';
import '../models/ingredient_option.dart';
import '../theme.dart';
import '../theme_mode.dart';
import '../utils/dates.dart';
import '../utils/nearby.dart';
import '../widgets/common.dart';
import '../widgets/food_detail_sheet.dart';
import 'ai_chef_screen.dart';
import 'alerts_screen.dart';
import 'body_profile_screen.dart';
import 'calendar_screen.dart';
import 'home_screen.dart';
import 'map_screen.dart';
import 'meal_input_screen.dart';
import 'meal_result_screen.dart';
import 'my_screen.dart';
import 'nearby_screen.dart';
import 'saved_screen.dart';
import 'search_screen.dart';
import 'taste_screen.dart';

/// 앱 전체가 같이 쓰는 상태(선택 날짜, 카테고리, 선택한 핀, 데이터)를 들고
/// 하단 탭 4개를 보여줌
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.repository,
    required this.initialDate,
    this.themeMode,
    this.mealPlanApi,
    this.locationProvider,
    this.notifier,
  });

  final FoodRepository repository;
  final DateTime initialDate;

  /// 화면 모드(라이트·다크·시스템) 설정. MY에서 바꿈
  final ThemeModeController? themeMode;

  /// 식단 후보 받아오는 곳. 없으면 설정에 따라 서버 또는 예시 계산기
  final MealPlanApi? mealPlanApi;

  /// 현재 위치 가져오는 곳. 없으면 폰의 위치 기능
  final LocationProvider? locationProvider;

  /// 폰 알림 보내는 곳. 없으면 폰 자체 알림
  final SeasonNotifier? notifier;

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

  /// DB 버전 확인이 진행 중이면 true (앱으로 빠르게 여러 번 돌아와도 한 번만)
  bool _checkingData = false;
  final _savedFoods = SavedFoods()..load();
  final _aiChef = AiChef();
  final _account = Account();
  late final _bodyProfile = BodyProfileStore(
    remote: SupabaseBodyRemote(_account),
  );

  /// 마지막으로 본 로그인 상태. 로그인하는 순간 서버의 내 정보를 불러옴
  bool _wasSignedIn = false;
  final _mealCache = MealPlanCache()..load();
  final _taste = TasteModel();
  final _feedback = FeedbackUploader();
  late final _mealServices = MealPlanServices(
    api: widget.mealPlanApi ?? MealPlanApi.create(),
    cache: _mealCache,
    taste: _taste,
    feedback: _feedback,
    bodyProfile: _bodyProfile,
    onAskChef: _openChef,
  );
  final _myPlace = MyPlace()..load();
  late final _alerts = SeasonAlertCenter(
    notifier: widget.notifier ?? LocalSeasonNotifier(),
  );

  /// 검색에서 음식 고를 때마다 1씩 올려서 지도가 그 핀으로 이동
  int _mapFocusRequest = 0;

  /// 홈에서 제철 음식을 무작위로 고를 때 쓰는 값 (앱을 켤 때마다 달라짐)
  final _shuffleSeed = math.Random().nextInt(1 << 20);

  /// 지도 탭을 다시 누를 때마다 1씩 올려서 지도가 기본 크기로 돌아감
  int _mapResetRequest = 0;

  /// 탭별 스크롤 (지도는 스크롤이 없어서 null). 보고 있는 탭을 다시 누르면 맨 위로
  late final List<ScrollController?> _tabScrolls = [
    ScrollController(),
    ScrollController(),
    null,
    ScrollController(),
  ];

  /// 메뉴 바를 눌렀을 때. 다른 탭이면 이동, 보고 있는 탭이면 처음 상태로
  void _onNavTap(int index) {
    if (index != _tabIndex) {
      setState(() => _tabIndex = index);
      return;
    }
    if (index == _mapTab) {
      setState(() => _mapResetRequest++);
      return;
    }
    final scroll = _tabScrolls[index];
    if (scroll == null || !scroll.hasClients) return;
    scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  void _setDate(DateTime date) => setState(() => _selectedDate = date);

  void _setCategory(String category) => setState(() => _category = category);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadTaste();
    _bodyProfile.load();
    _wasSignedIn = _account.isSignedIn;
    _account.addListener(_onAccountChanged);
    _myPlace.addListener(_rebuild);
    // 관심 식재료나 알림 설정이 바뀌면 폰 알림을 다시 예약
    _savedFoods.addListener(_syncAlerts);
    _alerts.addListener(_syncAlerts);
    _alerts.load();
    // 저장본으로 띄웠으면 뒤에서 DB가 바뀌었는지 확인 (방금 서버에서 받았으면 생략)
    _dataFuture.then((data) {
      if (data.source == FoodDataSource.cached) _checkForDataUpdate();
    });
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  void _onAccountChanged() {
    final signedIn = _account.isSignedIn;
    if (signedIn && !_wasSignedIn) {
      _bodyProfile.refresh();
      _feedback.flush();
    }
    _wasSignedIn = signedIn;
  }

  /// 관심 식재료 기준으로 폰 알림 다시 예약 (알림이 꺼져 있으면 아무것도 안 함)
  Future<void> _syncAlerts() async {
    if (!_alerts.enabled) return;
    final data = await _dataFuture;
    if (!mounted) return;
    await _alerts.sync(_savedFoods.savedIn(data.spots), DateTime.now());
  }

  /// 내 취향 불러오고, 못 보낸 👍/👎가 있으면 다시 보냄
  Future<void> _loadTaste() async {
    await _taste.load();
    await _feedback.flush();
  }

  /// 앱으로 돌아왔을 때 DB가 바뀌었는지(또는 인터넷이 돌아왔는지) 확인.
  /// 확인하는 동안 보던 화면은 그대로, 바뀐 게 있을 때만 바꿈
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _checkForDataUpdate();
    _syncAlerts();
  }

  Future<void> _checkForDataUpdate() async {
    if (_checkingData) return;
    _checkingData = true;
    try {
      final current = await _dataFuture;
      final fresh = await widget.repository.refresh(current);
      if (!mounted || fresh == null) return;
      setState(() {
        _dataFuture = Future.value(fresh);
      });
      // 음식 목록이 바뀌었을 수 있으니 알림도 다시 예약
      _syncAlerts();
    } finally {
      _checkingData = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final scroll in _tabScrolls) {
      scroll?.dispose();
    }
    _myPlace.dispose();
    _alerts.dispose();
    _savedFoods.dispose();
    _account
      ..removeListener(_onAccountChanged)
      ..dispose();
    _bodyProfile.dispose();
    _mealCache.dispose();
    _taste.dispose();
    super.dispose();
  }

  /// 상세 시트 열기. "다른 산지" 보여주려고 전체 목록도 넘김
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

  // `성주 토마토`, `논공 찰토마토`처럼 지역별로 흩어진 이름 대신 큰 분류로 보냄
  void _askChef(String question, List<FoodSpot> seasonal) =>
      _openChef(question, [for (final spot in seasonal) spot.groupName]);

  /// AI 셰프 화면 열기. [foods]는 AI에게 같이 보낼 재료 이름
  void _openChef(String question, List<String> foods) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AiChefScreen(
          chef: _aiChef,
          month: _selectedDate.month,
          foods: foods,
          initialQuestion: question,
        ),
      ),
    );
  }

  Future<void> _openAlerts() async {
    final data = await _dataFuture;
    if (!mounted) return;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => AlertsScreen(
          center: _alerts,
          savedFoods: _savedFoods,
          spots: data.spots,
          today: _today,
        ),
      ),
    );
  }

  /// MY의 "알림 켜기". 폰에서 권한을 거절하면 안내만 함
  Future<void> _turnOnAlerts() async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await _alerts.turnOn();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(ok ? '관심 식재료 제철 알림을 켰어요.' : alertDeniedMessage)),
      );
  }

  void _openNearby(List<FoodSpot> seasonal) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => NearbyScreen(
          spots: seasonal,
          month: _selectedDate.month,
          myPlace: _myPlace,
          location: widget.locationProvider ?? const DeviceLocationProvider(),
          onShowDetails: _showDetails,
        ),
      ),
    );
  }

  /// 홈 "근처 제철" 네모: 기준 위치에서 가장 가까운 제철 음식과 거리
  ({String name, double km})? _nearest(List<FoodSpot> seasonal) {
    final place = _myPlace.place;
    if (place == null || seasonal.isEmpty) return null;
    final (:spot, :km) = nearestSpots(
      seasonal,
      place.latitude,
      place.longitude,
    ).first;
    return (name: spot.regionalName, km: km);
  }

  /// 식단 짜기. 내 정보가 없으면 처음 한 번만 먼저 물어봄 (건너뛰기 가능).
  /// 로그인했으면 서버의 내 정보를 먼저 확인
  Future<void> _openMealPlan(FoodData data) async {
    final navigator = Navigator.of(context);
    await _bodyProfile.refresh();
    if (!mounted) return;
    if (_bodyProfile.profile == null && !_bodyProfile.skipped) {
      final done = await navigator.push<bool>(
        MaterialPageRoute(
          builder: (_) =>
              BodyProfileScreen(store: _bodyProfile, onboarding: true),
        ),
      );
      if (done != true || !mounted) return;
    }
    final month = _selectedDate.month;
    final seasonal = uniqueByGroup(filterSpots(data.spots, month: month));
    final known = {
      for (final spot in data.spots) spot.groupName,
      for (final c in demoCompositions) c.name,
    }.toList()..sort();
    await navigator.push<void>(
      MaterialPageRoute(
        builder: (_) => MealInputScreen(
          services: _mealServices,
          month: month,
          seasonalNames: [for (final spot in seasonal) spot.groupName],
          knownNames: known,
          catalog: buildIngredientCatalog(data.spots, month: month),
        ),
      ),
    );
  }

  void _openProfile() => Navigator.of(context).push<bool>(
    MaterialPageRoute(builder: (_) => BodyProfileScreen(store: _bodyProfile)),
  );

  void _openTaste() => Navigator.of(
    context,
  ).push<void>(
    MaterialPageRoute(
      builder: (_) => TasteScreen(taste: _taste, feedback: _feedback),
    ),
  );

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

  /// 고른 음식을 지도에서 보여줌. 지금 제철이 아니면 지도에 핀이 없어서
  /// 다음 제철 달 1일로 날짜를 옮김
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

  /// 선택한 핀이 지금 필터에 없으면 첫 번째 핀을 대신 보여줌
  /// 지도에서 고른 음식. 처음엔 아무것도 안 고른 상태 (핀을 눌러야 카드가 뜸)
  FoodSpot? _resolveSelected(List<FoodSpot> visible) {
    for (final spot in visible) {
      if (spot.id == _selectedSpotId) return spot;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    // 상태 표시줄 아이콘도 모드에 맞춰 밝게/어둡게
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        // 지도 탭은 지도가 상태 표시줄·머리글 뒤까지 깔려서 위쪽을 직접 챙김
        body: SafeArea(
          top: false,
          child: Builder(
            builder: (context) {
              final topInset = MediaQuery.paddingOf(context).top;
              final onMap = _tabIndex == _mapTab;
              return Stack(
                children: [
                  Positioned.fill(
                    child: FutureBuilder<FoodData>(
                      future: _dataFuture,
                      builder: (context, snapshot) {
                        final data = snapshot.data;
                        if (data == null) {
                          return Padding(
                            padding: EdgeInsets.only(
                              top: topInset + kHeaderHeight,
                            ),
                            child: const Center(
                              child: CircularProgressIndicator(),
                            ),
                          );
                        }
                        return MediaQuery.removePadding(
                          context: context,
                          removeTop: true,
                          child: _buildTabs(data, topInset + kHeaderHeight),
                        );
                      },
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: _Header(
                      topInset: topInset,
                      // 지도 위에선 아래 모서리를 둥글게 + 그림자 (떠 있는 판처럼)
                      floating: onMap,
                      onSearch: _openSearch,
                      onAlerts: _openAlerts,
                    ),
                  ),
                  // 메뉴 바는 화면 위에 떠 있고 뒤로 콘텐츠가 비쳐 보임.
                  // 각 화면은 맨 아래에 kFloatingNavSpace만큼 여백을 둠
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 12,
                    child: _BottomNavigation(
                      currentIndex: _tabIndex,
                      onTap: _onNavTap,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// [top] = 머리글 아래 위치. 지도 말고 다른 탭은 그 아래부터 시작
  Widget _buildTabs(FoodData data, double top) {
    final month = _selectedDate.month;
    final seasonal = filterSpots(data.spots, month: month);
    final visibleOnMap = filterSpots(
      data.spots,
      month: month,
      category: _category,
    );

    // IndexedStack은 탭을 바꿔도 화면을 유지해서 카카오 지도(WebView)가
    // 매번 다시 로딩되지 않음
    return IndexedStack(
      index: _tabIndex,
      children: [
        Padding(
          padding: EdgeInsets.only(top: top),
          child: HomeScreen(
            selectedDate: _selectedDate,
            today: _today,
            onDateChanged: _setDate,
            seasonalSpots: seasonal,
            onShowDetails: _showDetails,
            onOpenCalendar: () => setState(() => _tabIndex = _calendarTab),
            onAskChef: (question) => _askChef(question, seasonal),
            onOpenMealPlan: () => _openMealPlan(data),
            onOpenNearby: () => _openNearby(seasonal),
            nearest: _nearest(seasonal),
            scrollController: _tabScrolls[0],
            shuffleSeed: _shuffleSeed,
          ),
        ),
        Padding(
          padding: EdgeInsets.only(top: top),
          child: CalendarScreen(
            selectedDate: _selectedDate,
            today: _today,
            onDateChanged: _setDate,
            seasonalSpots: seasonal,
            onShowDetails: _showDetails,
            scrollController: _tabScrolls[_calendarTab],
          ),
        ),
        MapScreen(
          selectedDate: _selectedDate,
          today: _today,
          onDateChanged: _setDate,
          category: _category,
          onCategoryChanged: _setCategory,
          spots: visibleOnMap,
          selectedSpot: _resolveSelected(visibleOnMap),
          onSpotSelected: (id) => setState(() => _selectedSpotId = id),
          onShowDetails: _showDetails,
          focusRequest: _mapFocusRequest,
          resetRequest: _mapResetRequest,
          // 서버에 못 닿았으면 카카오 지도도 못 불러오니 앱에 그린 지도 사용
          offline: data.offline,
          topInset: top,
          active: _tabIndex == _mapTab,
        ),
        Padding(
          padding: EdgeInsets.only(top: top),
          child: MyScreen(
            data: data,
            savedFoods: _savedFoods,
            onOpenSaved: () => _openSaved(data),
            onShowDetails: _showDetails,
            month: month,
            account: _account,
            themeMode: widget.themeMode,
            bodyProfile: _bodyProfile,
            onEditProfile: _openProfile,
            onOpenTaste: _openTaste,
            alerts: _alerts,
            onOpenAlerts: _openAlerts,
            onTurnOnAlerts: _turnOnAlerts,
            scrollController: _tabScrolls[3],
          ),
        ),
      ],
    );
  }
}

/// 맨 위 머리글 (오늘 날짜 + 앱 이름 + 검색 + 알림)
class _Header extends StatelessWidget {
  const _Header({
    required this.topInset,
    required this.floating,
    required this.onSearch,
    required this.onAlerts,
  });

  /// 상태 표시줄 높이
  final double topInset;

  /// 지도 탭이면 아래가 둥근 떠 있는 판
  final bool floating;
  final VoidCallback onSearch;
  final VoidCallback onAlerts;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: floating
            ? const BorderRadius.vertical(bottom: Radius.circular(22))
            : null,
        boxShadow: floating ? cardShadow : null,
      ),
      padding: EdgeInsets.only(top: topInset),
      child: SizedBox(
        height: kHeaderHeight,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 12, 0),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  container: true,
                  header: true,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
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
                ),
              ),
              _headerButton(Icons.search_rounded, '검색', onSearch),
              _headerButton(Icons.notifications_none_rounded, '알림', onAlerts),
            ],
          ),
        ),
      ),
    );
  }

  /// 보이는 동그라미는 40, 누르는 영역은 테마 설정(padded)으로 48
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

/// 화면 아래 떠 있는 알약 모양 메뉴 바
///
/// 하나로 이어진 반투명 바 안에 탭 4개. 고른 탭만 감빛 알약으로
/// 넓어지면서 이름이 보이고, 나머지는 아이콘만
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

  /// 고른 탭이 다른 탭보다 몇 배 넓은지
  static const _selectedFlex = 2.1;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(kFloatingNavHeight / 2));
    // 그림자는 안 잘리게 바깥에, 흐림 효과는 둥근 모양 안쪽에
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
          // 보이는 알약(50)은 바(64)보다 조금 작게, 누르는 영역은 바 높이 전체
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
                        color: Color(0x5958704C),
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
                  // 고른 탭만 이름이 나옴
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
