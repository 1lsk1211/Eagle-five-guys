import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kakao_map_plugin/kakao_map_plugin.dart';

import 'kakao_config.dart';

const _isFlutterTest = bool.fromEnvironment('FLUTTER_TEST');

void main() {
  if (KakaoConfig.isConfigured) {
    AuthRepository.initialize(appKey: KakaoConfig.javascriptKey);
  }
  runApp(const SeasonalTableApp());
}

class SeasonalTableApp extends StatelessWidget {
  const SeasonalTableApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: '제철밥상',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2E7041),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF7F8F2),
        fontFamily: 'Arial',
        useMaterial3: true,
      ),
      home: const SeasonalMapPage(),
    );
  }
}

class SeasonalMapPage extends StatefulWidget {
  const SeasonalMapPage({super.key});

  @override
  State<SeasonalMapPage> createState() => _SeasonalMapPageState();
}

class _SeasonalMapPageState extends State<SeasonalMapPage> {
  int _tabIndex = 2;
  int _selectedCategory = 0;
  int _selectedMarker = 5;
  int _selectedDay = 17;
  DateTime _calendarMonth = DateTime(2025, 9);
  KakaoMapController? _mapController;

  final _categories = const ['전체', '과일', '채소', '수산물', '축산물'];

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: _tabIndex == 0
                  ? _buildHomePage()
                  : _tabIndex == 1
                  ? _buildCalendarPage()
                  : _tabIndex == 2
                  ? _buildMapPage(size)
                  : _buildMyPage(),
            ),
            _buildBottomNavigation(),
          ],
        ),
      ),
    );
  }

  Widget _buildMapPage(Size size) {
    return Column(
      children: [
        _buildDatePicker(),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(child: _buildMap()),
              Positioned(top: 16, right: 18, child: _buildCategoryFilter()),
              Positioned(left: 18, bottom: 18, child: _buildLocateButton()),
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: _buildSelectedCard(size),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHomePage() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
      children: [
        _buildHeroBanner(),
        const SizedBox(height: 14),
        _buildHomeCalendar(),
        const SizedBox(height: 20),
        _sectionTitle('오늘의 제철 음식', '더보기'),
        const SizedBox(height: 10),
        _buildFeaturedFood(),
        const SizedBox(height: 20),
        _sectionTitle('지도로 보는 제철 식재료', '지도 보기'),
        const SizedBox(height: 10),
        Row(
          children: [
            _categoryTile('🍊', '과일', const Color(0xFFFFF4D9)),
            _categoryTile('🥬', '채소', const Color(0xFFEAF2D8)),
            _categoryTile('🐟', '수산물', const Color(0xFFE5F2F4)),
            _categoryTile('🥩', '축산물', const Color(0xFFF9E9E4)),
          ],
        ),
      ],
    );
  }

  Widget _buildHeroBanner() {
    return Container(
      height: 150,
      padding: const EdgeInsets.fromLTRB(18, 18, 12, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [Color(0xFFE8F2D8), Color(0xFFD5E9DD)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          const Positioned(
            right: 8,
            top: 2,
            child: Text('🍊  🍃', style: TextStyle(fontSize: 34)),
          ),
          const Positioned(
            right: 20,
            bottom: 8,
            child: Text('🌊  ⛰️', style: TextStyle(fontSize: 44)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text(
                '지금이 가장 맛있는 계절',
                style: TextStyle(color: Color(0xFF477253), fontSize: 12),
              ),
              SizedBox(height: 8),
              Text(
                '제철 음식으로\n더 특별한 하루를.',
                style: TextStyle(
                  color: Color(0xFF215235),
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHomeCalendar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x120F3220),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Icon(Icons.chevron_left_rounded, color: Color(0xFF607266)),
              Text(
                '2025년 9월',
                style: TextStyle(
                  color: Color(0xFF31533D),
                  fontWeight: FontWeight.w800,
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: Color(0xFF607266)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: ['일', '월', '화', '수', '목', '금', '토']
                .map(
                  (day) => Text(
                    day,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF7A887D),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(7, (index) {
              final day = 14 + index;
              final selected = day == _selectedDay;
              return GestureDetector(
                onTap: () => setState(() => _selectedDay = day),
                child: Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0xFF2E7041)
                        : Colors.transparent,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$day',
                    style: TextStyle(
                      color: selected ? Colors.white : const Color(0xFF415C49),
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, String action) {
    return Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFF214D31),
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        const Spacer(),
        Text(
          action,
          style: const TextStyle(color: Color(0xFF7D8E82), fontSize: 11),
        ),
        const Icon(
          Icons.chevron_right_rounded,
          size: 16,
          color: Color(0xFF7D8E82),
        ),
      ],
    );
  }

  Widget _buildFeaturedFood() {
    final marker = _markers[5];
    return GestureDetector(
      onTap: () => _showDetails(marker),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBF2),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFF0E8D7)),
        ),
        child: Row(
          children: [
            Container(
              width: 88,
              height: 88,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: marker.color.withValues(alpha: .3),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Text('🐟', style: TextStyle(fontSize: 44)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCECCB),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      '제철 수산물',
                      style: TextStyle(color: Color(0xFF39714B), fontSize: 10),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${marker.city} ${marker.name}',
                    style: const TextStyle(
                      color: Color(0xFF214D31),
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    marker.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF65766B),
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              color: Color(0xFF2E7041),
              size: 15,
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryTile(String emoji, String title, Color color) {
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() {
          _selectedCategory = _categories.indexOf(title);
          _tabIndex = 2;
        }),
        child: Container(
          margin: const EdgeInsets.only(right: 7),
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 24)),
              const SizedBox(height: 5),
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFF52665A),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCalendarPage() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      children: [
        const Text(
          '제철 캘린더',
          style: TextStyle(
            color: Color(0xFF214D31),
            fontSize: 25,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 5),
        const Text(
          '달력에서 계절의 맛을 한눈에 확인해 보세요.',
          style: TextStyle(color: Color(0xFF718078), fontSize: 13),
        ),
        const SizedBox(height: 18),
        _buildFullCalendar(),
        const SizedBox(height: 22),
        _sectionTitle('${_calendarMonth.month}월의 제철 식재료', '전체 보기'),
        const SizedBox(height: 10),
        ..._markers.map((marker) => _calendarFoodRow(marker)),
      ],
    );
  }

  Widget _buildFullCalendar() {
    final firstDay = DateTime(_calendarMonth.year, _calendarMonth.month, 1);
    final daysInMonth = DateTime(
      _calendarMonth.year,
      _calendarMonth.month + 1,
      0,
    ).day;
    final leadingDays = firstDay.weekday % 7;
    final totalCells = ((leadingDays + daysInMonth) / 7).ceil() * 7;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x120F3220),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: () => setState(
                  () => _calendarMonth = DateTime(
                    _calendarMonth.year,
                    _calendarMonth.month - 1,
                  ),
                ),
                icon: const Icon(Icons.chevron_left_rounded),
                color: const Color(0xFF607266),
              ),
              Text(
                '${_calendarMonth.year}년 ${_calendarMonth.month}월',
                style: const TextStyle(
                  color: Color(0xFF31533D),
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              IconButton(
                onPressed: () => setState(
                  () => _calendarMonth = DateTime(
                    _calendarMonth.year,
                    _calendarMonth.month + 1,
                  ),
                ),
                icon: const Icon(Icons.chevron_right_rounded),
                color: const Color(0xFF607266),
              ),
            ],
          ),
          const Divider(height: 1, color: Color(0xFFE9EEE7)),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: ['일', '월', '화', '수', '목', '금', '토']
                .map(
                  (day) => SizedBox(
                    width: 36,
                    child: Text(
                      day,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF7A887D),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalCells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisExtent: 48,
            ),
            itemBuilder: (context, index) {
              final day = index - leadingDays + 1;
              if (day < 1 || day > daysInMonth) {
                return const SizedBox.shrink();
              }
              final selected = day == _selectedDay;
              return GestureDetector(
                onTap: () => setState(() => _selectedDay = day),
                child: Column(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFF2E7041)
                            : Colors.transparent,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$day',
                        style: TextStyle(
                          color: selected
                              ? Colors.white
                              : const Color(0xFF415C49),
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    if ([3, 8, 14, 17, 21, 27].contains(day))
                      Container(
                        width: 4,
                        height: 4,
                        margin: const EdgeInsets.only(top: 3),
                        decoration: const BoxDecoration(
                          color: Color(0xFFA7C957),
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _calendarFoodRow(FoodMarker marker) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: marker.color.withValues(alpha: .25),
              shape: BoxShape.circle,
            ),
            child: Text(marker.emoji, style: const TextStyle(fontSize: 23)),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  marker.name,
                  style: const TextStyle(
                    color: Color(0xFF31533D),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${marker.city} · ${marker.description}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF7A887F),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: Color(0xFFA0ABA3)),
        ],
      ),
    );
  }

  Widget _buildMyPage() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      children: [
        const Text(
          'MY',
          style: TextStyle(
            color: Color(0xFF214D31),
            fontSize: 25,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 5),
        const Text(
          '제철밥상을 더 편하게 이용해 보세요.',
          style: TextStyle(color: Color(0xFF718078), fontSize: 13),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFFE8F1DC),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.person_rounded,
                  color: Color(0xFF2E7041),
                  size: 28,
                ),
              ),
              const SizedBox(width: 12),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '반가워요!',
                    style: TextStyle(
                      color: Color(0xFF214D31),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    '나만의 제철 식재료를 찾아보세요.',
                    style: TextStyle(color: Color(0xFF617268), fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _settingRow(
          Icons.bookmark_border_rounded,
          '저장한 제철 음식',
          '아직 저장한 음식이 없어요',
        ),
        _settingRow(Icons.notifications_none_rounded, '알림 설정', '제철 알림을 받아보세요'),
        _settingRow(Icons.info_outline_rounded, '앱 이용 안내', '제철밥상 서비스 소개'),
      ],
    );
  }

  Widget _settingRow(IconData icon, String title, String subtitle) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF477253)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xFF31533D),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Color(0xFF87948C),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: Color(0xFFA0ABA3)),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      color: const Color(0xFFF7F8F2),
      padding: const EdgeInsets.fromLTRB(20, 14, 18, 12),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: const Color(0xFFDDEAC7),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.eco_rounded,
              color: Color(0xFF2E7041),
              size: 24,
            ),
          ),
          const SizedBox(width: 10),
          const Text(
            '제철밥상',
            style: TextStyle(
              color: Color(0xFF1E4930),
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -1,
            ),
          ),
          const Spacer(),
          _headerButton(Icons.search_rounded),
          const SizedBox(width: 8),
          _headerButton(Icons.notifications_none_rounded),
        ],
      ),
    );
  }

  Widget _headerButton(IconData icon) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFE4E9DE)),
      ),
      child: Icon(icon, color: const Color(0xFF294E38), size: 21),
    );
  }

  Widget _buildDatePicker() {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: Color(0x120F3220),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.chevron_left_rounded, color: Color(0xFF88928A)),
          Expanded(
            child: Column(
              children: [
                const Text(
                  '2025년 9월',
                  style: TextStyle(
                    color: Color(0xFF31533D),
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 7),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: List.generate(7, (index) {
                    final day = 15 + index;
                    final selected = day == _selectedDay;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedDay = day),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 35,
                        height: 35,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected
                              ? const Color(0xFF2E7041)
                              : Colors.transparent,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '$day',
                          style: TextStyle(
                            color: selected
                                ? Colors.white
                                : const Color(0xFF55645A),
                            fontSize: 13,
                            fontWeight: selected
                                ? FontWeight.w800
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: Color(0xFF88928A)),
        ],
      ),
    );
  }

  Widget _buildMap() {
    return ClipRect(
      child: Stack(
        children: [
          Positioned.fill(
            child: !KakaoConfig.useLiveMap || _isFlutterTest
                ? CustomPaint(painter: KoreaMapPainter())
                : KakaoMap(
                    center: LatLng(36.35, 127.75),
                    currentLevel: 13,
                    onMapCreated: (controller) async =>
                        _onKakaoMapCreated(controller),
                    onCustomOverlayTap: (overlayId, latLng) {
                      final index = int.tryParse(
                        overlayId.replaceFirst('food-', ''),
                      );
                      if (index != null) {
                        setState(() => _selectedMarker = index);
                      }
                    },
                  ),
          ),
          if (!KakaoConfig.useLiveMap || _isFlutterTest)
            ..._markers.map((marker) {
              final selected = _selectedMarker == marker.index;
              return Positioned(
                left: marker.x,
                top: marker.y,
                child: GestureDetector(
                  onTap: () => setState(() => _selectedMarker = marker.index),
                  child: _FoodMarker(marker: marker, selected: selected),
                ),
              );
            }),
          Positioned(
            top: 18,
            left: 20,
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: Color(0xFF6A7D70),
                ),
                const SizedBox(width: 5),
                Text(
                  '오늘의 제철 지도 · $_selectedDay일',
                  style: const TextStyle(
                    color: Color(0xFF607266),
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

  List<FoodMarker> get _visibleMarkers {
    if (_selectedCategory == 0) return _markers;
    final category = _categories[_selectedCategory];
    return _markers.where((marker) => marker.category == category).toList();
  }

  Future<void> _onKakaoMapCreated(KakaoMapController controller) async {
    _mapController = controller;
    await controller.addCustomOverlay(
      customOverlays: _visibleMarkers
          .map(
            (marker) => CustomOverlay(
              customOverlayId: 'food-${marker.index}',
              latLng: LatLng(marker.latitude, marker.longitude),
              content: _kakaoPinHtml(marker),
            ),
          )
          .toList(),
    );
  }

  Future<void> _refreshKakaoPins() async {
    final controller = _mapController;
    if (controller == null) return;
    await controller.addCustomOverlay(
      customOverlays: _visibleMarkers
          .map(
            (marker) => CustomOverlay(
              customOverlayId: 'food-${marker.index}',
              latLng: LatLng(marker.latitude, marker.longitude),
              content: _kakaoPinHtml(marker),
            ),
          )
          .toList(),
    );
  }

  String _kakaoPinHtml(FoodMarker marker) {
    const borderWidth = 3;
    const size = 52;
    const innerSize = 40;
    final color = '#${marker.color.toARGB32().toRadixString(16).substring(2)}';
    return ' style="display:flex;flex-direction:column;align-items:center;transform:translateY(8px);font-family:Arial,sans-serif;cursor:pointer;"><div style="width:${size}px;height:${size}px;border:${borderWidth}px solid #2E7041;border-radius:50% 50% 50% 8px;transform:rotate(-45deg);background:#FFFFFF;box-shadow:0 4px 10px rgba(24,61,37,.28);display:flex;align-items:center;justify-content:center;"><div style="width:${innerSize}px;height:${innerSize}px;border-radius:50%;background:$color;transform:rotate(45deg);display:flex;align-items:center;justify-content:center;font-size:24px;">${marker.emoji}</div></div><div style="margin-top:6px;padding:4px 8px;border-radius:9px;background:rgba(255,255,255,.96);color:#214D31;font-size:11px;font-weight:700;box-shadow:0 2px 6px rgba(24,61,37,.2);white-space:nowrap;">${marker.name}</div>';
  }

  Widget _buildCategoryFilter() {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .95),
        borderRadius: BorderRadius.circular(17),
        boxShadow: const [BoxShadow(color: Color(0x180F3220), blurRadius: 12)],
      ),
      child: Column(
        children: List.generate(_categories.length, (index) {
          final selected = index == _selectedCategory;
          return GestureDetector(
            onTap: () async {
              setState(() {
                _selectedCategory = index;
                final visible = _visibleMarkers;
                if (!visible.any((marker) => marker.index == _selectedMarker) &&
                    visible.isNotEmpty) {
                  _selectedMarker = visible.first.index;
                }
              });
              await _refreshKakaoPins();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 58,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? const Color(0xFFE5F0D4) : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _categories[index],
                style: TextStyle(
                  color: selected
                      ? const Color(0xFF2E7041)
                      : const Color(0xFF6D776F),
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildLocateButton() {
    return Material(
      color: Colors.white,
      elevation: 3,
      shadowColor: const Color(0x300F3220),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {},
        child: const SizedBox(
          width: 48,
          height: 48,
          child: Icon(
            Icons.my_location_rounded,
            color: Color(0xFF2E7041),
            size: 21,
          ),
        ),
      ),
    );
  }

  Widget _buildSelectedCard(Size size) {
    final marker = _markers[_selectedMarker];
    return Container(
      constraints: BoxConstraints(
        maxWidth: math.max(0, math.min(size.width - 32, 480)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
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
      child: Row(
        children: [
          Container(
            width: 62,
            height: 62,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: marker.color.withValues(alpha: .16),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(marker.emoji, style: const TextStyle(fontSize: 34)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${marker.city} ${marker.name}',
                  style: const TextStyle(
                    color: Color(0xFF214D31),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  marker.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF738078),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_rounded,
                      size: 13,
                      color: Color(0xFF86A54E),
                    ),
                    const SizedBox(width: 2),
                    Text(
                      '${marker.city}청 · 지금이 가장 맛있는 시기',
                      style: const TextStyle(
                        color: Color(0xFF65816B),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 5),
          TextButton(
            onPressed: () => _showDetails(marker),
            style: TextButton.styleFrom(
              backgroundColor: const Color(0xFFEAF3DE),
              foregroundColor: const Color(0xFF2E7041),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              '상세보기',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  void _showDetails(FoodMarker marker) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${marker.emoji}  ${marker.name}',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Color(0xFF214D31),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${marker.city}에서 만나는 9월의 제철 재료',
              style: const TextStyle(color: Color(0xFF607266)),
            ),
            const SizedBox(height: 18),
            Text(
              marker.description,
              style: const TextStyle(
                fontSize: 14,
                height: 1.5,
                color: Color(0xFF43564A),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNavigation() {
    return Container(
      height: 72,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE8ECE5))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _navItem(Icons.home_rounded, '홈', 0),
          _navItem(Icons.calendar_month_rounded, '캘린더', 1),
          _navItem(Icons.map_rounded, '지도', 2),
          _navItem(Icons.person_outline_rounded, 'MY', 3),
        ],
      ),
    );
  }

  Widget _navItem(IconData icon, String label, int index) {
    final active = _tabIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _tabIndex = index),
      child: SizedBox(
        width: 64,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 23,
              color: active ? const Color(0xFF2E7041) : const Color(0xFF9AA49D),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: active
                    ? const Color(0xFF2E7041)
                    : const Color(0xFF8B958E),
                fontSize: 11,
                fontWeight: active ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FoodMarker {
  const FoodMarker({
    required this.index,
    required this.x,
    required this.y,
    required this.city,
    required this.name,
    required this.emoji,
    required this.description,
    required this.color,
    required this.latitude,
    required this.longitude,
  });

  final int index;
  final double x;
  final double y;
  final String city;
  final String name;
  final String emoji;
  final String description;
  final Color color;
  final double latitude;
  final double longitude;

  String get category {
    if (name == '고랭지 배추') return '채소';
    if (name == '대추') return '과일';
    if (name == '한우') return '축산물';
    return '수산물';
  }
}

const _markers = [
  FoodMarker(
    index: 0,
    x: 68,
    y: 108,
    city: '태백',
    name: '고랭지 배추',
    emoji: '🥬',
    description: '일교차가 만든 단단하고 달큰한 맛',
    color: Color(0xFFB8D66A),
    latitude: 37.164,
    longitude: 128.985,
  ),
  FoodMarker(
    index: 1,
    x: 190,
    y: 178,
    city: '평창',
    name: '송어',
    emoji: '🐟',
    description: '맑은 물에서 자란 담백한 고단백 수산물',
    color: Color(0xFF9FD0D6),
    latitude: 37.3708,
    longitude: 128.3903,
  ),
  FoodMarker(
    index: 2,
    x: 90,
    y: 286,
    city: '괴산',
    name: '대추',
    emoji: '🍎',
    description: '햇살을 가득 머금은 달콤한 가을 과일',
    color: Color(0xFFE0A457),
    latitude: 36.8153,
    longitude: 127.7867,
  ),
  FoodMarker(
    index: 3,
    x: 248,
    y: 310,
    city: '안동',
    name: '한우',
    emoji: '🥩',
    description: '풍부한 육즙과 깊은 풍미를 자랑하는 한우',
    color: Color(0xFFE7B9A5),
    latitude: 36.5684,
    longitude: 128.7294,
  ),
  FoodMarker(
    index: 4,
    x: 72,
    y: 430,
    city: '완도',
    name: '전복',
    emoji: '🐚',
    description: '바다의 향과 쫀득한 식감이 살아있는 전복',
    color: Color(0xFFB8D8C0),
    latitude: 34.3109,
    longitude: 126.7551,
  ),
  FoodMarker(
    index: 5,
    x: 230,
    y: 408,
    city: '여수',
    name: '고등어',
    emoji: '🐟',
    description: '지금이 가장 맛있는 시기! 신선한 제철 고등어',
    color: Color(0xFF9CBED5),
    latitude: 34.7604,
    longitude: 127.6622,
  ),
];

class _FoodMarker extends StatelessWidget {
  const _FoodMarker({required this.marker, required this.selected});

  final FoodMarker marker;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: selected ? 54 : 46,
          height: selected ? 60 : 52,
          alignment: Alignment.topCenter,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Positioned(
                top: 5,
                child: Transform.rotate(
                  angle: -.785,
                  child: Container(
                    width: selected ? 47 : 40,
                    height: selected ? 47 : 40,
                    decoration: BoxDecoration(
                      color: marker.color,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(25),
                        topRight: Radius.circular(25),
                        bottomRight: Radius.circular(25),
                      ),
                      border: Border.all(
                        color: const Color(0xFF2E7041),
                        width: selected ? 3 : 2,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x260F3220),
                          blurRadius: 7,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Transform.rotate(
                        angle: .785,
                        child: Text(
                          marker.emoji,
                          style: TextStyle(fontSize: selected ? 25 : 21),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(
          margin: const EdgeInsets.only(top: 3),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .94),
            borderRadius: BorderRadius.circular(8),
            boxShadow: const [
              BoxShadow(color: Color(0x150F3220), blurRadius: 3),
            ],
          ),
          child: Text(
            marker.name,
            style: TextStyle(
              color: selected
                  ? const Color(0xFF214D31)
                  : const Color(0xFF617268),
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class KoreaMapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final background = Paint()..color = const Color(0xFFEAF3E8);
    canvas.drawRect(Offset.zero & size, background);

    final water = Paint()..color = const Color(0xFFB9DDE8);
    final coast = Path()
      ..moveTo(size.width * .62, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width * .67, size.height)
      ..cubicTo(
        size.width * .76,
        size.height * .85,
        size.width * .62,
        size.height * .76,
        size.width * .7,
        size.height * .62,
      )
      ..cubicTo(
        size.width * .78,
        size.height * .45,
        size.width * .62,
        size.height * .36,
        size.width * .7,
        size.height * .2,
      )
      ..close();
    canvas.drawPath(coast, water);

    final land = Paint()..color = const Color(0xFFF7F4E9);
    final outline = Paint()
      ..color = const Color(0xFFD3D8C8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final korea = Path()
      ..moveTo(size.width * .48, size.height * .04)
      ..cubicTo(
        size.width * .38,
        size.height * .08,
        size.width * .35,
        size.height * .16,
        size.width * .42,
        size.height * .23,
      )
      ..cubicTo(
        size.width * .28,
        size.height * .24,
        size.width * .25,
        size.height * .36,
        size.width * .33,
        size.height * .44,
      )
      ..cubicTo(
        size.width * .24,
        size.height * .52,
        size.width * .23,
        size.height * .65,
        size.width * .31,
        size.height * .72,
      )
      ..cubicTo(
        size.width * .26,
        size.height * .8,
        size.width * .3,
        size.height * .92,
        size.width * .41,
        size.height * .97,
      )
      ..cubicTo(
        size.width * .52,
        size.height * .9,
        size.width * .57,
        size.height * .8,
        size.width * .55,
        size.height * .7,
      )
      ..cubicTo(
        size.width * .7,
        size.height * .57,
        size.width * .59,
        size.height * .45,
        size.width * .62,
        size.height * .33,
      )
      ..cubicTo(
        size.width * .57,
        size.height * .2,
        size.width * .55,
        size.height * .11,
        size.width * .48,
        size.height * .04,
      )
      ..close();
    canvas.drawPath(korea, land);
    canvas.drawPath(korea, outline);

    final road = Paint()
      ..color = const Color(0xFFDDBD83)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (var i = 0; i < 7; i++) {
      final path = Path()
        ..moveTo(size.width * (.28 + i * .045), size.height * .1)
        ..cubicTo(
          size.width * (.18 + i * .07),
          size.height * .35,
          size.width * (.6 - i * .025),
          size.height * .55,
          size.width * (.3 + i * .05),
          size.height * .95,
        );
      canvas.drawPath(path, road);
    }
    for (var i = 0; i < 5; i++) {
      final path = Path()
        ..moveTo(size.width * .25, size.height * (.2 + i * .14))
        ..cubicTo(
          size.width * .38,
          size.height * (.1 + i * .18),
          size.width * .56,
          size.height * (.36 + i * .1),
          size.width * .65,
          size.height * (.24 + i * .13),
        );
      canvas.drawPath(path, road);
    }

    final smallRoad = Paint()
      ..color = const Color(0xFFE5D8B9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8;
    for (var i = 0; i < 12; i++) {
      canvas.drawLine(
        Offset(size.width * .29, size.height * (.12 + i * .07)),
        Offset(size.width * .59, size.height * (.08 + i * .07)),
        smallRoad,
      );
    }

    final labelStyle = const TextStyle(
      color: Color(0xFF98A293),
      fontSize: 10,
      fontWeight: FontWeight.w600,
    );
    _paintLabel(
      canvas,
      '강원특별자치도',
      Offset(size.width * .47, size.height * .15),
      labelStyle,
    );
    _paintLabel(
      canvas,
      '충청북도',
      Offset(size.width * .33, size.height * .48),
      labelStyle,
    );
    _paintLabel(
      canvas,
      '전라남도',
      Offset(size.width * .37, size.height * .82),
      labelStyle,
    );
  }

  void _paintLabel(Canvas canvas, String text, Offset offset, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
