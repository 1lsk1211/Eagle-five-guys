import 'package:flutter/material.dart';

import '../models/food_spot.dart';
import '../theme.dart';

class FoodMarkerPin extends StatelessWidget {
  const FoodMarkerPin({
    super.key,
    required this.spot,
    required this.label,
    required this.selected,
  });

  /// 핀에 그릴 대표 음식(이모지·색).
  final FoodSpot spot;
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          // 핀만 눌러도 48 너비가 되도록 합니다.
          width: selected ? 54 : 48,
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
                      color: AppColors.categoryTile(spot.category),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(25),
                        topRight: Radius.circular(25),
                        bottomRight: Radius.circular(25),
                      ),
                      border: Border.all(
                        color: spot.color,
                        width: selected ? 3 : 2,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x261C1B19),
                          blurRadius: 7,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Transform.rotate(
                        angle: .785,
                        child: Text(
                          spot.emoji,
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
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.card.withValues(alpha: .97),
            borderRadius: BorderRadius.circular(100),
            boxShadow: const [
              BoxShadow(color: Color(0x1A1C1B19), blurRadius: 4),
            ],
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? AppColors.textStrong : AppColors.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}
