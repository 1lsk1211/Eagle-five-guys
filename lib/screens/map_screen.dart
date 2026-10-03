import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kakao_map_plugin/kakao_map_plugin.dart';

import '../kakao_config.dart';
import '../models/food_spot.dart';
import '../theme.dart';
import '../widgets/food_marker_pin.dart';
import '../widgets/korea_map_painter.dart';
import '../widgets/week_strip.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    required this.selectedDate,
    required this.onDateChanged,
    required this.category,
    required this.onCategoryChanged,
    required this.spots,
    required this.selectedSpot,
    required this.onSpotSelected,
    required this.onShowDetails,
  });

  final DateTime selectedDate;
  final ValueChanged<DateTime> onDateChanged;
  final String category;
  final ValueChanged<String> onCategoryChanged;

  /// 선택한 날짜·카테고리로 이미 걸러진 목록.
  final List<FoodSpot> spots;
  final FoodSpot? selectedSpot;
  final ValueChanged<int> onSpotSelected;
  final ValueChanged<FoodSpot> onShowDetails;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static final _koreaCenter = LatLng(36.35, 127.75);
  static const _koreaLevel = 13;
  static const _spotLevel = 9;

  KakaoMapController? _mapController;
  bool _refreshing = false;
  bool _refreshPending = false;

  bool get _useLiveMap => KakaoConfig.useLiveMap;

  /// 같은 지역(좌표)의 음식을 묶습니다. 지도에는 지역마다 핀 하나만 그립니다.
  /// 한 지역에 음식이 수십 개라 하나씩 그리면 핀이 겹치고 지도가 느려집니다.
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

  @override
  void didUpdateWidget(covariant MapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldIds = oldWidget.spots.map((s) => s.id).toList();
    final newIds = widget.spots.map((s) => s.id).toList();
    if (oldIds.join(',') != newIds.join(',')) {
      _refreshKakaoPins();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: WeekStrip(
            selectedDate: widget.selectedDate,
            onChanged: widget.onDateChanged,
          ),
        ),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(child: _buildMap()),
              Positioned(top: 16, right: 18, child: _buildCategoryFilter()),
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_useLiveMap) ...[
                      _buildResetViewButton(),
                      const SizedBox(height: 10),
                    ],
                    _buildSelectedCard(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMap() {
    return ClipRect(
      child: Stack(
        children: [
          Positioned.fill(
            child: _useLiveMap ? _buildKakaoMap() : _buildPrototypeMap(),
          ),
          Positioned(
            top: 18,
            left: 20,
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: AppColors.icon,
                ),
                const SizedBox(width: 5),
                Text(
                  '${widget.selectedDate.month}월 ${widget.selectedDate.day}일의 제철 지도',
                  style: const TextStyle(
                    color: AppColors.icon,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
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
      onCustomOverlayTap: (overlayId, latLng) {
        final id = int.tryParse(overlayId.replaceFirst('food-', ''));
        if (id != null) widget.onSpotSelected(id);
      },
    );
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
                      child: GestureDetector(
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
                  );
                },
              ),
          ],
        );
      },
    );
  }

  /// 핀을 한 번에 하나씩만 다시 그립니다.
  ///
  /// addCustomOverlay는 기존 오버레이를 지운 뒤 핀을 하나씩 추가하므로,
  /// 날짜를 빠르게 바꿔 두 번이 겹치면 핀이 중복으로 쌓여 지도가 느려집니다.
  /// 그리는 중에 다시 요청되면 끝난 뒤 최신 목록으로 한 번 더 그립니다.
  Future<void> _refreshKakaoPins() async {
    final controller = _mapController;
    if (controller == null) return;
    _refreshPending = true;
    if (_refreshing) return;
    _refreshing = true;
    try {
      while (_refreshPending && mounted) {
        _refreshPending = false;
        await controller.addCustomOverlay(
          customOverlays: _regionGroups
              .map(
                (group) => CustomOverlay(
                  customOverlayId: 'food-${group.first.id}',
                  latLng: LatLng(group.first.latitude, group.first.longitude),
                  content: _kakaoPinHtml(group.first, _pinLabel(group)),
                ),
              )
              .toList(),
        );
      }
    } finally {
      _refreshing = false;
    }
  }

  /// kakao_map_plugin 0.1.9는 content 앞에 `<div id="food-1"`를 직접 붙이고
  /// 뒤에 `</div>`를 닫아줍니다. 그래서 여기서는 여는 태그의 나머지인
  /// ` style="...">`부터 시작합니다. 플러그인 버전을 올리면 이 부분을 확인하세요.
  ///
  /// content는 JS의 작은따옴표 문자열에 그대로 들어가므로 DB에서 온 문자열은
  /// 반드시 [_escape]를 거쳐야 합니다.
  String _kakaoPinHtml(FoodSpot spot, String label) {
    final color =
        '#${spot.color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}';
    final emoji = _escape(spot.emoji);
    final name = _escape(label);
    return ' style="display:flex;flex-direction:column;align-items:center;transform:translateY(8px);font-family:sans-serif;cursor:pointer;"><div style="width:52px;height:52px;border:3px solid #2E7D32;border-radius:50% 50% 50% 8px;transform:rotate(-45deg);background:#FFFFFF;box-shadow:0 4px 10px rgba(24,61,37,.28);display:flex;align-items:center;justify-content:center;"><div style="width:40px;height:40px;border-radius:50%;background:$color;transform:rotate(45deg);display:flex;align-items:center;justify-content:center;font-size:24px;">$emoji</div></div><div style="margin-top:6px;padding:4px 8px;border-radius:9px;background:rgba(255,255,255,.96);color:#1F3D2B;font-size:11px;font-weight:700;box-shadow:0 2px 6px rgba(24,61,37,.2);white-space:nowrap;">$name</div>';
  }

  static String _escape(String value) => value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;')
      .replaceAll(r'\', '&#92;')
      .replaceAll('\n', ' ');

  Widget _buildCategoryFilter() {
    const categories = [allCategory, ...foodCategories];
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .95),
        borderRadius: BorderRadius.circular(17),
        boxShadow: const [BoxShadow(color: Color(0x180F3220), blurRadius: 12)],
      ),
      child: Column(
        children: [
          for (final category in categories)
            GestureDetector(
              onTap: () => widget.onCategoryChanged(category),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 58,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: category == widget.category
                      ? AppColors.surfaceSoft
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  category,
                  style: TextStyle(
                    color: category == widget.category
                        ? AppColors.primary
                        : AppColors.textMuted,
                    fontSize: 11,
                    fontWeight: category == widget.category
                        ? FontWeight.w800
                        : FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildResetViewButton() {
    return Material(
      color: Colors.white,
      elevation: 3,
      shadowColor: const Color(0x300F3220),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          _mapController
            ?..setLevel(_koreaLevel)
            ..panTo(_koreaCenter);
        },
        child: const Tooltip(
          message: '전국 보기',
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(
              Icons.zoom_out_map_rounded,
              color: AppColors.primary,
              size: 21,
            ),
          ),
        ),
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x240F3220),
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

  /// 카드를 누르면 해당 음식이 나는 지역으로 지도를 확대해 이동합니다.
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
          const Text('🍽️', style: TextStyle(fontSize: 28)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '${widget.selectedDate.month}월에는 표시할 $category이 없어요.',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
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
        Container(
          width: 62,
          height: 62,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.categoryTile(spot.category),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(spot.emoji, style: const TextStyle(fontSize: 34)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${spot.region} ${spot.name}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textStrong,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                spot.description,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 7),
              Row(
                children: [
                  const Icon(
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
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11,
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
              child: const Text(
                '상세보기',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
              ),
            ),
            if (region.length > 1) _buildRegionPager(spot, region),
          ],
        ),
      ],
    );
  }

  /// 한 지역에 음식이 여러 개면 카드에서 좌우로 넘겨 봅니다.
  Widget _buildRegionPager(FoodSpot spot, List<FoodSpot> region) {
    final index = region.indexWhere((s) => s.id == spot.id);
    void go(int delta) {
      final next = region[(index + delta) % region.length];
      widget.onSpotSelected(next.id);
    }

    Widget arrow(IconData icon, String tooltip, int delta) => IconButton(
      tooltip: tooltip,
      onPressed: () => go(delta),
      icon: Icon(icon, size: 18),
      color: AppColors.primary,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 26, minHeight: 30),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        arrow(Icons.chevron_left_rounded, '이전 음식', -1),
        Text(
          '${index + 1}/${region.length}',
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
        arrow(Icons.chevron_right_rounded, '다음 음식', 1),
      ],
    );
  }
}
