import 'package:flutter/material.dart';

import '../data/saved_foods.dart';
import '../models/food_spot.dart';
import '../theme.dart';

void showFoodDetails(
  BuildContext context,
  FoodSpot spot,
  SavedFoods savedFoods,
) {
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
          Row(
            children: [
              Expanded(
                child: Text(
                  '${spot.emoji}  ${spot.name}',
                  semanticsLabel: spot.name,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textStrong,
                  ),
                ),
              ),
              ListenableBuilder(
                listenable: savedFoods,
                builder: (context, _) {
                  final saved = savedFoods.isSaved(spot);
                  return IconButton(
                    tooltip: saved ? '저장 취소' : '저장',
                    icon: Icon(
                      saved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      color: AppColors.primary,
                    ),
                    onPressed: () => savedFoods.toggle(spot),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${spot.region} · ${spot.category}',
            style: const TextStyle(color: AppColors.icon),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.surfaceSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '제철 · ${spot.monthsLabel}',
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            spot.description,
            style: const TextStyle(
              fontSize: 14,
              height: 1.5,
              color: AppColors.textBody,
            ),
          ),
        ],
      ),
    ),
  );
}
