import '../models/food_spot.dart';
import 'dates.dart';

/// 알림 종류: 제철 시작 / 제철이 곧 끝남
enum SeasonAlertKind { starting, ending }

/// 알림 뜨는 시각 (오전 9시)
const alertHour = 9;

/// 제철 끝나기 며칠 전에 알릴지
const endingNoticeDays = 7;

/// 관심 식재료 알림 하나
class SeasonAlert {
  const SeasonAlert({required this.kind, required this.spot, required this.at});

  final SeasonAlertKind kind;
  final FoodSpot spot;

  /// 알림 뜨는 날짜·시각
  final DateTime at;

  String get title => switch (kind) {
    SeasonAlertKind.starting => '${spot.emoji} ${spot.groupName} 제철이 시작됐어요',
    SeasonAlertKind.ending => '${spot.emoji} ${spot.groupName} 제철이 곧 끝나요',
  };

  String get body => switch (kind) {
    SeasonAlertKind.starting => '제철: ${spot.seasonRangeLabel}. 지금 산지를 확인해 보세요.',
    SeasonAlertKind.ending => '${at.month}월까지가 제철이에요. 끝나기 전에 맛보세요.',
  };
}

/// [saved](관심 식재료)의 알림을 [from] 이상 [to] 미만 구간에서 시간순으로 뽑음
///
/// - 제철 시작: 시작하는 달 1일
/// - 곧 끝남: 마지막 달이 끝나기 [endingNoticeDays]일 전
///
/// 같은 큰 분류(사과 …)는 하나만, 1년 내내 제철인 음식은 알림 없음
List<SeasonAlert> seasonAlertsBetween(
  List<FoodSpot> saved,
  DateTime from,
  DateTime to, {
  bool starting = true,
  bool ending = true,
}) {
  final alerts = <SeasonAlert>[];
  final seen = <String>{};
  for (final spot in saved) {
    if (!seen.add(spot.groupName)) continue;
    if (spot.months.isEmpty || spot.months.length == 12) continue;

    for (
      var first = DateTime(from.year, from.month);
      first.isBefore(to);
      first = DateTime(first.year, first.month + 1)
    ) {
      final month = first.month;
      if (!spot.isInSeason(month)) continue;
      final previous = (month + 10) % 12 + 1;
      final next = month % 12 + 1;

      if (starting && !spot.isInSeason(previous)) {
        alerts.add(
          SeasonAlert(
            kind: SeasonAlertKind.starting,
            spot: spot,
            at: DateTime(first.year, month, 1, alertHour),
          ),
        );
      }
      if (ending && !spot.isInSeason(next)) {
        final day = daysInMonth(first.year, month) - endingNoticeDays;
        alerts.add(
          SeasonAlert(
            kind: SeasonAlertKind.ending,
            spot: spot,
            at: DateTime(first.year, month, day, alertHour),
          ),
        );
      }
    }
  }
  alerts
    ..removeWhere((alert) => alert.at.isBefore(from) || !alert.at.isBefore(to))
    ..sort((a, b) => a.at.compareTo(b.at));
  return alerts;
}
