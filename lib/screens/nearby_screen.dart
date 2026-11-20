import 'package:flutter/material.dart';

import '../data/location_provider.dart';
import '../data/my_place.dart';
import '../data/region_coords.dart';
import '../models/food_spot.dart';
import '../theme.dart';
import '../utils/nearby.dart';
import '../widgets/common.dart';

/// "근처 제철" 화면: 내 위치(또는 고른 시·도)에서 가까운 산지 순으로 보여줌
class NearbyScreen extends StatefulWidget {
  const NearbyScreen({
    super.key,
    required this.spots,
    required this.month,
    required this.myPlace,
    required this.location,
    required this.onShowDetails,
  });

  /// 이 달 제철 음식 (카테고리 필터 없음)
  final List<FoodSpot> spots;
  final int month;
  final MyPlace myPlace;
  final LocationProvider location;
  final ValueChanged<FoodSpot> onShowDetails;

  @override
  State<NearbyScreen> createState() => _NearbyScreenState();
}

class _NearbyScreenState extends State<NearbyScreen> {
  /// 가까운 순으로 이만큼만 보여줌
  static const _maxShown = 20;

  bool _locating = false;
  String? _error;

  Future<void> _useCurrentLocation() async {
    setState(() {
      _locating = true;
      _error = null;
    });
    try {
      final (:latitude, :longitude) = await widget.location.current();
      if (!isInKorea(latitude, longitude)) {
        throw const LocationException('한국 밖 위치로 잡혔어요. 시·도를 직접 골라 주세요.');
      }
      await widget.myPlace.set(
        Place(
          label: '내 위치 (${nearestProvince(latitude, longitude)} 근처)',
          latitude: latitude,
          longitude: longitude,
          fromGps: true,
        ),
      );
    } on LocationException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _pickProvince(String province) {
    final (latitude, longitude) = provinceCoords[province]!;
    setState(() => _error = null);
    widget.myPlace.set(
      Place(label: province, latitude: latitude, longitude: longitude),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          '근처 제철',
          style: TextStyle(
            color: AppColors.textStrong,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: widget.myPlace,
        builder: (context, _) {
          final place = widget.myPlace.place;
          final nearest = place == null
              ? const <({FoodSpot spot, double km})>[]
              : nearestSpots(
                  widget.spots,
                  place.latitude,
                  place.longitude,
                ).take(_maxShown).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              _buildPlaceCard(place),
              const SizedBox(height: 16),
              if (place == null)
                _buildHint('현재 위치를 쓰거나 시·도를 고르면\n가까운 산지의 제철 음식을 보여 드려요.')
              else if (nearest.isEmpty)
                _buildHint('${widget.month}월에 등록된 제철 음식이 없어요.')
              else ...[
                SectionTitle(
                  title: '${widget.month}월 가까운 제철 ${nearest.length}',
                ),
                const SizedBox(height: 10),
                for (final (:spot, :km) in nearest)
                  InfoRow(
                    leading: Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.categoryTile(spot.category),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        spot.emoji,
                        style: const TextStyle(fontSize: 22),
                      ),
                    ),
                    title: spot.regionalName,
                    subtitle:
                        '${spot.place} · ${distanceLabel(km)} · 제철 ${spot.seasonRangeLabel}',
                    onTap: () => widget.onShowDetails(spot),
                  ),
                const SizedBox(height: 4),
                Text(
                  '거리는 산지(시·군청 근처)까지의 직선 거리예요.',
                  style: TextStyle(color: AppColors.textSubtle, fontSize: 12),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildPlaceCard(Place? place) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.place_outlined, size: 19, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  place == null ? '기준 위치를 정해 주세요' : '기준 위치: ${place.label}',
                  style: TextStyle(
                    color: AppColors.textStrong,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('nearby-locate'),
            onPressed: _locating ? null : _useCurrentLocation,
            icon: const Icon(Icons.my_location_rounded, size: 18),
            label: Text(_locating ? '위치 찾는 중…' : '현재 위치로 찾기'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.warm,
              foregroundColor: AppColors.warmInk,
              minimumSize: const Size.fromHeight(kMinTapSize),
            ),
          ),
          if (_error case final error?) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(
                error,
                style: TextStyle(
                  color: AppColors.primaryDeep,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            '또는 시·도 고르기',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 2),
          Wrap(
            spacing: 6,
            children: [
              for (final province in provinceCoords.keys)
                SelectChip(
                  label: province,
                  selected:
                      place != null &&
                      !place.fromGps &&
                      place.label == province,
                  onTap: () => _pickProvince(province),
                  semanticsLabel: '$province 고르기',
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '위치는 이 폰에만 저장하고 서버로 보내지 않아요.',
            style: TextStyle(color: AppColors.textSubtle, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildHint(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.5),
      ),
    );
  }
}
