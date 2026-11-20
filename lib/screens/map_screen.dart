import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kakao_map_plugin/kakao_map_plugin.dart';

import '../data/region_coords.dart';
import '../kakao_config.dart';
import '../models/food_spot.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/food_marker_pin.dart';
import '../widgets/korea_map_painter.dart';
import '../widgets/week_strip.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    required this.selectedDate,
    required this.onDateChanged,
    this.today,
    required this.category,
    required this.onCategoryChanged,
    required this.spots,
    required this.selectedSpot,
    required this.onSpotSelected,
    required this.onShowDetails,
    this.focusRequest = 0,
    this.resetRequest = 0,
    this.offline = false,
    this.topInset = 0,
    this.active = true,
  });

  final DateTime selectedDate;
  final ValueChanged<DateTime> onDateChanged;

  /// 오늘 날짜. 주면 다른 날을 볼 때 '오늘' 버튼이 생김
  final DateTime? today;
  final String category;
  final ValueChanged<String> onCategoryChanged;

  /// 선택한 날짜·카테고리로 이미 걸러진 목록
  final List<FoodSpot> spots;
  final FoodSpot? selectedSpot;
  final ValueChanged<int> onSpotSelected;
  final ValueChanged<FoodSpot> onShowDetails;

  /// 값이 바뀌면 [selectedSpot]으로 지도를 확대해서 이동 (검색 결과 선택 등)
  final int focusRequest;

  /// 값이 바뀌면 지도를 전국이 보이는 기본 크기로 되돌림 (지도 탭을 다시 눌렀을 때)
  final int resetRequest;

  /// 인터넷이 끊겨서 카카오 지도를 못 불러오면 true. 앱에 그린 지도로 대신 보여줌
  final bool offline;

  /// 지도는 화면 맨 위까지 깔리고, 이만큼(상태 표시줄 + 머리글) 아래부터 달력을 띄움
  final double topInset;

  /// 지금 지도 탭을 보고 있는지. 안 볼 때는 카카오 지도 핀을 안 다시 그림 (앱이 버벅이지 않게)
  final bool active;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static final _koreaCenter = LatLng(36.35, 127.75);
  static const _koreaLevel = 13;
  static const _spotLevel = 9;

  /// 이 레벨 이상(더 넓게 볼 때)에선 시·도별 핀 하나로 묶음
  static const _provinceLevelMin = 12;

  /// 시·도 핀 누르면 이 레벨로 확대해서 시·군 핀이 보이게
  static const _provinceFocusLevel = 11;

  KakaoMapController? _mapController;
  bool _refreshing = false;
  bool _refreshPending = false;
  int _zoomLevel = _koreaLevel;

  /// 위에 떠 있는 달력·분류 묶음. 그린 지도를 이 아래에 두려고 높이를 잼
  /// 숨어 있는 동안 핀이 바뀌었는지
  bool _pinsStale = false;

  final _topOverlayKey = GlobalKey();

  /// 머리글 판과 달력 카드 사이 틈 (사이로 지도가 보임)
  static const _overlayGap = 10.0;
  double _topOverlayBottom = 0;

  void _measureTopOverlay() {
    final box = _topOverlayKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final bottom = widget.topInset + _overlayGap + box.size.height;
    if ((bottom - _topOverlayBottom).abs() > 1) {
      setState(() => _topOverlayBottom = bottom);
    }
  }

  bool get _useLiveMap => KakaoConfig.useLiveMap && !widget.offline;

  bool get _byProvince => _zoomLevel >= _provinceLevelMin;

  /// 같은 시·도 음식끼리 묶기. 전국 화면에선 시·군 핀이 너무 많이 겹쳐서
  /// 시·도마다 핀 하나만 그림
  List<List<FoodSpot>> get _provinceGroups {
    final groups = <String, List<FoodSpot>>{};
    for (final spot in widget.spots) {
      groups.putIfAbsent(spot.province, () => []).add(spot);
    }
    return groups.values.toList();
  }

  static LatLng _provinceLatLng(FoodSpot spot) {
    final (lat, lng) =
        provinceCoords[spot.province] ?? (spot.latitude, spot.longitude);
    return LatLng(lat, lng);
  }

  /// 같은 지역(좌표) 음식끼리 묶기. 지도엔 지역마다 핀 하나만.
  /// 한 지역에 음식이 수십 개라 하나씩 그리면 핀이 겹치고 지도가 느려짐
  List<List<FoodSpot>> get _regionGroups {
    final groups = <(double, double), List<FoodSpot>>{};
    for (final spot in widget.spots) {
      groups.putIfAbsent((spot.latitude, spot.longitude), () => []).add(spot);
    }
    return groups.values.toList();
  }

  List<FoodSpot> _sameRegion(FoodSpot spot) => widget.spots
      .where(
        (s) => s.latitude == spot.latitude && s.longitude == spot.longitude,
      )
      .toList();

  static String _pinLabel(List<FoodSpot> group) => group.length == 1
      ? group.first.name
      : '${group.first.region} ${group.length}가지';

  /// 스크린리더가 핀을 읽을 때 쓰는 이름. 화면 글자보다 자세하게
  static String _pinSemantics(List<FoodSpot> group, {String? place}) {
    final first = group.first;
    if (group.length == 1) return first.regionalName;
    final names = group.take(5).map((s) => s.name).join(', ');
    final more = group.length > 5 ? ' 외' : '';
    return '${place ?? first.region} 제철 음식 ${group.length}가지: $names$more';
  }

  @override
  void didUpdateWidget(covariant MapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 카카오 지도가 사라지면 연결된 컨트롤러도 버림
    if (widget.offline && !oldWidget.offline) _mapController = null;
    final oldIds = oldWidget.spots.map((s) => s.id).toList();
    final newIds = widget.spots.map((s) => s.id).toList();
    if (oldIds.join(',') != newIds.join(',')) {
      // 다른 탭에서 날짜만 바꿀 때마다 지도(WebView)를 다시 그리면 무거워서
      // 지도 탭을 다시 열 때 한 번에 그림
      if (widget.active) {
        _refreshKakaoPins();
      } else {
        _pinsStale = true;
      }
    }
    if (widget.active && !oldWidget.active && _pinsStale) {
      _pinsStale = false;
      _refreshKakaoPins();
    }
    final spot = widget.selectedSpot;
    if (widget.focusRequest != oldWidget.focusRequest && spot != null) {
      _focusSpot(spot);
    }
    if (widget.resetRequest != oldWidget.resetRequest) _resetView();
  }

  /// 전국이 보이는 기본 크기·위치로
  void _resetView() {
    _mapController
      ?..setLevel(_koreaLevel)
      ..panTo(_koreaCenter);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _measureTopOverlay();
      });
    }
    // 지도는 화면 끝까지 깔고, 달력·분류·날짜는 그 위에 떠 있게 (잘린 선 없음)
    return Stack(
      children: [
        Positioned.fill(child: _buildMap()),
        Positioned(
          top: widget.topInset + _overlayGap,
          left: 0,
          right: 0,
          child: Column(
            key: _topOverlayKey,
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: .14),
                        blurRadius: 14,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: WeekStrip(
                    selectedDate: widget.selectedDate,
                    today: widget.today,
                    onChanged: widget.onDateChanged,
                  ),
                ),
              ),
              _buildCategoryFilter(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: _buildDatePill(),
              ),
            ],
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          // 떠 있는 메뉴 바 바로 위
          bottom: kFloatingNavSpace,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _buildListButton(),
                  if (_useLiveMap) ...[
                    const SizedBox(width: 8),
                    _buildResetViewButton(),
                  ],
                ],
              ),
              // 핀을 골랐을 때만 카드. 보여줄 음식이 없으면 안내 카드
              if (widget.selectedSpot != null || widget.spots.isEmpty) ...[
                const SizedBox(height: 10),
                _buildSelectedCard(),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMap() {
    return ClipRect(
      child: _useLiveMap
          ? _buildKakaoMap()
          // 그린 지도는 위에 뜬 달력에 안 가리게 그 아래부터
          : Padding(
              padding: EdgeInsets.only(top: _topOverlayBottom),
              child: _buildPrototypeMap(),
            ),
    );
  }

  /// 몇 월 며칠 제철 지도인지 알려 주는 작은 알약
  Widget _buildDatePill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.card.withValues(alpha: .92),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.event_rounded, size: 14, color: AppColors.primary),
          const SizedBox(width: 5),
          // 좁은 폰·큰 글씨에서 넘치면 말줄임
          Flexible(
            child: Text(
              '${widget.selectedDate.month}월 ${widget.selectedDate.day}일의 '
              '제철 지도 · ${widget.spots.length}곳',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.textBody,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKakaoMap() {
    return KakaoMap(
      center: _koreaCenter,
      currentLevel: _koreaLevel,
      onMapCreated: (controller) {
        _mapController = controller;
        _refreshKakaoPins();
      },
      onZoomChangeCallback: (level, type) {
        if (type != ZoomType.end) return;
        final wasByProvince = _byProvince;
        _zoomLevel = level;
        if (_byProvince != wasByProvince) _refreshKakaoPins();
      },
      onCustomOverlayTap: (overlayId, latLng) {
        final isProvince = overlayId.startsWith('prov-');
        final id = int.tryParse(
          overlayId.replaceFirst(RegExp('^(prov|food)-'), ''),
        );
        if (id == null) return;
        widget.onSpotSelected(id);
        if (isProvince) _focusProvince(id);
      },
    );
  }

  /// 시·도 핀 누르면 그 지역으로 확대. 확대되면 시·군 핀으로 바뀜
  void _focusProvince(int spotId) {
    final spot = widget.spots.where((s) => s.id == spotId).firstOrNull;
    if (spot == null) return;
    _mapController
      ?..setLevel(_provinceFocusLevel)
      ..panTo(_provinceLatLng(spot));
  }

  Widget _buildPrototypeMap() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: KoreaMapPainter())),
            for (final group in _regionGroups)
              Builder(
                builder: (context) {
                  final spot = group.first;
                  final position = KoreaMapPainter.project(
                    spot.latitude,
                    spot.longitude,
                    size,
                  );
                  return Positioned(
                    left: position.dx,
                    top: position.dy,
                    child: FractionalTranslation(
                      translation: const Offset(-.5, -.5),
                      child: Semantics(
                        container: true,
                        button: true,
                        selected: group.any(
                          (s) => s.id == widget.selectedSpot?.id,
                        ),
                        label: _pinSemantics(group),
                        excludeSemantics: true,
                        onTap: () => widget.onSpotSelected(spot.id),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => widget.onSpotSelected(spot.id),
                          child: FoodMarkerPin(
                            spot: spot,
                            label: _pinLabel(group),
                            selected: group.any(
                              (s) => s.id == widget.selectedSpot?.id,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }

  /// 핀은 한 번에 하나씩만 다시 그림
  ///
  /// 날짜를 빠르게 바꿔서 두 번이 겹치면 핀이 중복으로 쌓여 지도가 느려짐.
  /// 그래서 그리는 중에 다시 요청되면 끝난 뒤 최신 목록으로 한 번 더 그림
  Future<void> _refreshKakaoPins() async {
    final controller = _mapController;
    if (controller == null) return;
    _refreshPending = true;
    if (_refreshing) return;
    _refreshing = true;
    try {
      while (_refreshPending && mounted) {
        _refreshPending = false;
        final pins = _byProvince
            ? [
                for (final group in _provinceGroups)
                  (
                    id: 'prov-${group.first.id}',
                    position: _provinceLatLng(group.first),
                    html: _kakaoPinHtml(
                      group.first,
                      '${group.first.province} ${group.length}가지',
                      spoken: _pinSemantics(group, place: group.first.province),
                    ),
                  ),
              ]
            : [
                for (final group in _regionGroups)
                  (
                    id: 'food-${group.first.id}',
                    position: LatLng(
                      group.first.latitude,
                      group.first.longitude,
                    ),
                    html: _kakaoPinHtml(
                      group.first,
                      _pinLabel(group),
                      spoken: _pinSemantics(group),
                    ),
                  ),
              ];
        await controller.webViewController.runJavaScript(
          _setPinsScript.replaceFirst(
            '__PINS__',
            jsonEncode([
              for (final pin in pins)
                {
                  'id': pin.id,
                  'lat': pin.position.latitude,
                  'lng': pin.position.longitude,
                  'html': pin.html,
                },
            ]),
          ),
        );
      }
    } finally {
      _refreshing = false;
    }
  }

  /// 플러그인 addCustomOverlay 대신 쓰는 스크립트
  ///
  /// kakao_map_plugin 0.1.9의 addCustomOverlay는 핀 추가 직후
  /// `document.getElementById`로 클릭 이벤트를 다는데, 화면 밖 핀은 아직 DOM에
  /// 없어서 예외가 남. 그러면 그 핀은 지도엔 남지만 목록에서 빠져서
  /// 다시 그려도 안 지워짐. 그래서 DOM 노드를 직접 만들어 넘기고
  /// 모든 핀을 한 번에 그림. `map`, `onCustomOverlayTap`은
  /// 플러그인 페이지에 있는 전역 변수·채널
  static const _setPinsScript = '''
(function () {
  (window.foodPins || []).forEach(function (o) { o.setMap(null); });
  window.foodPins = [];
  __PINS__.forEach(function (pin) {
    var wrapper = document.createElement('div');
    wrapper.innerHTML = pin.html;
    var node = wrapper.firstChild;
    var select = function () {
      onCustomOverlayTap.postMessage(JSON.stringify({
        customOverlayId: pin.id, latitude: pin.lat, longitude: pin.lng,
      }));
    };
    node.addEventListener('click', select);
    // 스크린리더·키보드로 핀을 고를 때(Enter/Space)도 같은 동작
    node.addEventListener('keydown', function (e) {
      if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); select(); }
    });
    window.foodPins.push(new kakao.maps.CustomOverlay({
      map: map,
      clickable: true,
      content: node,
      position: new kakao.maps.LatLng(pin.lat, pin.lng),
      xAnchor: 0.5,
      yAnchor: 1,
      zIndex: 3,
    }));
  });
})();
''';

  /// 핀 하나의 HTML. innerHTML로 들어가서 DB에서 온 문자열은 꼭
  /// [_escape]를 거쳐야 함
  ///
  /// 핀 전체가 버튼 하나(`role="button"`)로 읽히고, 이모지·화면 글자는
  /// `aria-hidden`으로 숨긴 뒤 [spoken]을 이름으로 읽음
  String _kakaoPinHtml(FoodSpot spot, String label, {required String spoken}) {
    // 카카오 지도는 항상 밝은 바탕이라 핀은 라이트 팔레트로 그림
    final light = AppColors.paletteFor(dark: false);
    final sea = AppColors.isSea(spot.category);
    final color = AppColors.hex(sea ? light.seaSoft : light.accentSoft);
    final ring = AppColors.hex(sea ? light.sea : light.primary);
    // 카카오 지도 바탕은 모드 상관없이 밝아서 핀 글자는 항상 진한 색
    const ink = '#1C1B19';
    final emoji = _escape(spot.emoji);
    final name = _escape(label);
    final aria = _escape(spoken);
    return '<div role="button" tabindex="0" aria-label="$aria" style="display:flex;flex-direction:column;align-items:center;transform:translateY(8px);font-family:sans-serif;cursor:pointer;min-width:48px;"><div aria-hidden="true" style="width:52px;height:52px;border:3px solid $ring;border-radius:50% 50% 50% 8px;transform:rotate(-45deg);background:#FFFFFF;box-shadow:0 4px 10px rgba(28,27,25,.25);display:flex;align-items:center;justify-content:center;"><div style="width:40px;height:40px;border-radius:50%;background:$color;transform:rotate(45deg);display:flex;align-items:center;justify-content:center;font-size:24px;">$emoji</div></div><div aria-hidden="true" style="margin-top:6px;padding:4px 9px;border-radius:100px;background:rgba(255,255,255,.97);color:$ink;font-size:12px;font-weight:700;box-shadow:0 2px 6px rgba(28,27,25,.18);white-space:nowrap;">$name</div></div>';
  }

  static String _escape(String value) => value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;')
      .replaceAll(r'\', '&#92;')
      .replaceAll('\n', ' ');

  /// 지도 위쪽 가로 카테고리 칩. 칩마다 48 높이로 눌리고,
  /// 스크린리더는 "과일 필터, 선택됨"처럼 읽음
  Widget _buildCategoryFilter() {
    const categories = [allCategory, ...foodCategories];
    return SizedBox(
      height: kMinTapSize,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, index) {
          final category = categories[index];
          return SelectChip(
            label: category,
            semanticsLabel: '$category 필터',
            selected: category == widget.category,
            elevated: true,
            onTap: () => widget.onCategoryChanged(category),
          );
        },
      ),
    );
  }

  /// 지도 대신 목록으로 이번 달 제철 음식을 고르는 버튼.
  /// 지도 핀 찾기 어려운 스크린리더 사용자도 같은 기능을 쓸 수 있게
  Widget _buildListButton() {
    return Material(
      color: AppColors.card,
      elevation: 3,
      shadowColor: const Color(0x301C1B19),
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: _openList,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: kMinTapSize),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.format_list_bulleted_rounded,
                  size: 18,
                  color: AppColors.primary,
                ),
                SizedBox(width: 6),
                Text(
                  '목록',
                  semanticsLabel: '지도 대신 목록으로 보기',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openList() async {
    final spots = widget.spots;
    final picked = await showModalBottomSheet<FoodSpot>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .6,
        maxChildSize: .9,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12, left: 4),
              child: Semantics(
                container: true,
                header: true,
                child: Text(
                  '${widget.selectedDate.month}월 제철 음식 ${spots.length}곳',
                  style: TextStyle(
                    color: AppColors.textStrong,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            if (spots.isEmpty)
              Text(
                '이 조건에 맞는 제철 음식이 없어요.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
            for (final spot in spots)
              InfoRow(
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
                title: spot.regionalName,
                subtitle: '${spot.province} · ${spot.category}',
                subtitleMaxLines: 1,
                onTap: () => Navigator.of(context).pop(spot),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    widget.onSpotSelected(picked.id);
    _focusSpot(picked);
  }

  Widget _buildResetViewButton() {
    return Material(
      color: AppColors.card,
      elevation: 3,
      shadowColor: const Color(0x301C1B19),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: '전국 보기',
        onPressed: _resetView,
        icon: const Icon(Icons.zoom_out_map_rounded, size: 21),
        color: AppColors.primary,
      ),
    );
  }

  Widget _buildSelectedCard() {
    final spot = widget.selectedSpot;
    final size = MediaQuery.sizeOf(context);
    const padding = EdgeInsets.fromLTRB(14, 12, 10, 12);
    return Container(
      constraints: BoxConstraints(
        maxWidth: math.max(0, math.min(size.width - 32, 480)),
      ),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x241C1B19),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: spot == null
          ? Padding(padding: padding, child: _buildEmptyCard())
          : Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: _useLiveMap ? () => _focusSpot(spot) : null,
                child: Padding(padding: padding, child: _buildSpotCard(spot)),
              ),
            ),
    );
  }

  /// 카드 누르면 그 음식 나는 지역으로 지도를 확대해서 이동
  void _focusSpot(FoodSpot spot) {
    _mapController
      ?..setLevel(_spotLevel)
      ..panTo(LatLng(spot.latitude, spot.longitude));
  }

  Widget _buildEmptyCard() {
    final category = widget.category == allCategory
        ? '제철 음식'
        : '${widget.category} 제철 음식';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          const ExcludeSemantics(
            child: Text('🍽️', style: TextStyle(fontSize: 28)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '${widget.selectedDate.month}월에는 표시할 $category이 없어요.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpotCard(FoodSpot spot) {
    final region = _sameRegion(spot);
    return Row(
      children: [
        ExcludeSemantics(
          child: Container(
            width: 62,
            height: 62,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.categoryTile(spot.category),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(spot.emoji, style: const TextStyle(fontSize: 34)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                spot.regionalName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textStrong,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                spot.description,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 7),
              Row(
                children: [
                  Icon(
                    Icons.event_available_rounded,
                    size: 13,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 3),
                  Expanded(
                    child: Text(
                      '제철 ${spot.monthsLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 5),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: () => widget.onShowDetails(spot),
              style: TextButton.styleFrom(
                backgroundColor: AppColors.surfaceSoft,
                foregroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                '상세보기',
                semanticsLabel: '${spot.name} 상세보기',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (region.length > 1) _buildRegionPager(spot, region),
          ],
        ),
      ],
    );
  }

  /// 한 지역에 음식이 여러 개면 카드에서 좌우로 넘겨 봄
  Widget _buildRegionPager(FoodSpot spot, List<FoodSpot> region) {
    final index = region.indexWhere((s) => s.id == spot.id);
    void go(int delta) {
      final next = region[(index + delta) % region.length];
      widget.onSpotSelected(next.id);
    }

    // 화살표는 작게 보여도 누르는 영역은 48×48 그대로
    Widget arrow(IconData icon, String tooltip, int delta) => IconButton(
      tooltip: tooltip,
      onPressed: () => go(delta),
      icon: Icon(icon, size: 20),
      color: AppColors.primary,
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        arrow(Icons.chevron_left_rounded, '이전 음식', -1),
        Text(
          '${index + 1}/${region.length}',
          semanticsLabel: '같은 지역 ${region.length}개 중 ${index + 1}번째',
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        arrow(Icons.chevron_right_rounded, '다음 음식', 1),
      ],
    );
  }
}
