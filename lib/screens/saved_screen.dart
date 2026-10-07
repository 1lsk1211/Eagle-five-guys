import 'package:flutter/material.dart';

import '../data/saved_foods.dart';
import '../models/food_spot.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// 저장한 제철 음식 목록 화면.
///
/// 결과를 누르면 그 음식을 돌려주며 닫힙니다(`Navigator.pop`).
class SavedScreen extends StatelessWidget {
  const SavedScreen({
    super.key,
    required this.spots,
    required this.savedFoods,
    required this.month,
  });

  /// 날짜·카테고리로 거르지 않은 전체 목록.
  final List<FoodSpot> spots;
  final SavedFoods savedFoods;
  final int month;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          '저장한 제철 음식',
          style: TextStyle(
            color: AppColors.textStrong,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: savedFoods,
        builder: (context, _) {
          final saved = savedFoods.savedIn(spots);
          if (saved.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  '아직 저장한 음식이 없어요.\n음식 상세에서 북마크를 눌러 저장해 보세요.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [for (final spot in saved) _buildRow(context, spot)],
          );
        },
      ),
    );
  }

  Widget _buildRow(BuildContext context, FoodSpot spot) {
    final season = spot.isInSeason(month)
        ? '지금 제철'
        : '${spot.nextSeasonMonth(month)}월부터 제철';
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
      subtitle: '${spot.category} · $season',
      subtitleMaxLines: 1,
      onTap: () => Navigator.of(context).pop(spot),
      trailing: IconButton(
        tooltip: '저장 취소',
        icon: const Icon(Icons.bookmark_rounded, color: AppColors.primary),
        onPressed: () => savedFoods.toggle(spot),
      ),
    );
  }
}
