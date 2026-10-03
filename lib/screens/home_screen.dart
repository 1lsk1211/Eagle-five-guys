import 'package:flutter/material.dart';

import '../models/food_spot.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/week_strip.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.selectedDate,
    required this.onDateChanged,
    required this.seasonalSpots,
    required this.onCategoryTap,
    required this.onShowDetails,
    required this.onOpenCalendar,
    required this.onOpenMap,
  });

  final DateTime selectedDate;
  final ValueChanged<DateTime> onDateChanged;

  /// 선택한 달의 제철 음식(카테고리 필터 없음).
  final List<FoodSpot> seasonalSpots;
  final ValueChanged<String> onCategoryTap;
  final ValueChanged<FoodSpot> onShowDetails;
  final VoidCallback onOpenCalendar;
  final VoidCallback onOpenMap;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
      children: [
        const _HeroBanner(),
        const SizedBox(height: 14),
        WeekStrip(selectedDate: selectedDate, onChanged: onDateChanged),
        const SizedBox(height: 20),
        SectionTitle(
          title: '${selectedDate.month}월의 제철 음식',
          action: '더보기',
          onAction: onOpenCalendar,
        ),
        const SizedBox(height: 10),
        if (seasonalSpots.isEmpty)
          const Text(
            '이번 달에 등록된 제철 음식이 없어요.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 13),
          )
        else
          _FeaturedFood(
            spot: seasonalSpots.first,
            onTap: () => onShowDetails(seasonalSpots.first),
          ),
        const SizedBox(height: 20),
        SectionTitle(
          title: '지도로 보는 제철 식재료',
          action: '지도 보기',
          onAction: onOpenMap,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _CategoryTile('🍊', '과일', onCategoryTap),
            _CategoryTile('🥬', '채소', onCategoryTap),
            _CategoryTile('🐟', '수산물', onCategoryTap),
            _CategoryTile('🥩', '축산물', onCategoryTap),
          ],
        ),
      ],
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 150,
      padding: const EdgeInsets.fromLTRB(18, 18, 12, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [Color(0xFFDFF1F7), Color(0xFFEAF5DA)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Stack(
        children: [
          Positioned(
            right: 8,
            top: 2,
            child: Text('🍊  🍃', style: TextStyle(fontSize: 34)),
          ),
          Positioned(
            right: 20,
            bottom: 8,
            child: Text('🌊  ⛰️', style: TextStyle(fontSize: 44)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '지금이 가장 맛있는 계절',
                style: TextStyle(color: AppColors.primary, fontSize: 12),
              ),
              SizedBox(height: 8),
              Text(
                '제철 음식으로\n더 특별한 하루를.',
                style: TextStyle(
                  color: AppColors.textStrong,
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
}

class _FeaturedFood extends StatelessWidget {
  const _FeaturedFood({required this.spot, required this.onTap});

  final FoodSpot spot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.accentSoft,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 88,
              height: 88,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.categoryTile(spot.category),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Text(spot.emoji, style: const TextStyle(fontSize: 44)),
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
                      color: AppColors.surfaceSoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '제철 ${spot.category}',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 10,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${spot.region} ${spot.name}',
                    style: const TextStyle(
                      color: AppColors.textStrong,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    spot.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              color: AppColors.primary,
              size: 15,
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile(this.emoji, this.title, this.onTap);

  final String emoji;
  final String title;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: () => onTap(title),
        child: Container(
          margin: const EdgeInsets.only(right: 7),
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(
            color: AppColors.categoryTile(title),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 24)),
              const SizedBox(height: 5),
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.textMuted,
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
}
