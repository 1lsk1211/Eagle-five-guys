import 'package:flutter/foundation.dart';

import '../models/food_spot.dart';
import 'region_coords.dart';

/// Supabase `foods` 행 하나(`food_seasons`, `food_regions(regions)` 포함)를
/// 지도용 [FoodSpot] 목록으로 바꿉니다. 지역마다 하나씩 만들어집니다.
///
/// 제철 월은 가장 맛있는 달(`is_peak`)만 씁니다. peak 달이 없으면 등록된 달 전체를 씁니다.
/// 제철 월이 없거나 좌표를 모르는 지역은 지도에 올릴 수 없어 건너뜁니다.
List<FoodSpot> spotsFromFoodRow(Map<String, dynamic> row) {
  final seasons = (row['food_seasons'] as List? ?? const [])
      .cast<Map<String, dynamic>>();
  if (seasons.isEmpty) return const [];

  final allMonths = seasons.map((s) => (s['month'] as num).toInt()).toList()
    ..sort();
  final peakMonths = [
    for (final s in seasons)
      if (s['is_peak'] == true) (s['month'] as num).toInt(),
  ]..sort();

  final foodId = (row['id'] as num).toInt();
  final name = (row['name'] as String).trim();
  final group = row['food_groups'] as Map<String, dynamic>?;
  final category = categoryLabels[row['category']] ?? '기타';
  final description = row['description'] as String?;

  final spots = <FoodSpot>[];
  for (final link in (row['food_regions'] as List? ?? const [])) {
    final region = (link as Map<String, dynamic>)['regions'] as Map?;
    if (region == null) continue;
    final regionName = region['name'] as String;
    final coords = regionCoords[regionName];
    if (coords == null) {
      debugPrint('좌표가 없는 지역이라 건너뜀: $regionName');
      continue;
    }
    spots.add(
      FoodSpot(
        // 한 음식이 여러 지역에 있을 수 있어 지역 id를 섞어 고유하게 만듭니다.
        id: foodId * 1000 + (region['id'] as num).toInt(),
        name: name,
        mainName: _nonEmpty(group?['name']),
        groupImageUrl: _nonEmpty(group?['image_url']),
        groupDescription: _nonEmpty(group?['description']),
        category: category,
        emoji: foodEmoji(name, category),
        description: description == null || description.isEmpty
            ? _defaultDescription(regionName, category, peakMonths)
            : description,
        region: shortRegionName(regionName),
        province: shortProvinceName(regionName),
        latitude: coords.$1,
        longitude: coords.$2,
        months: peakMonths.isEmpty ? allMonths : peakMonths,
      ),
    );
  }
  return spots;
}

String? _nonEmpty(Object? value) {
  final text = (value as String?)?.trim();
  return text == null || text.isEmpty ? null : text;
}

/// DB의 영문 카테고리 → 앱에서 쓰는 한글 카테고리.
const categoryLabels = {
  'fruit': '과일',
  'vegetable': '채소',
  'seafood': '수산물',
  'livestock': '축산물',
  'grain': '곡물',
  'mushroom': '버섯',
  'etc': '기타',
};

/// `경상북도 > 영양군` → `영양`, `대구광역시` → `대구`.
String shortRegionName(String name) {
  var last = name.split('>').last.trim();
  last = last.replaceFirst(RegExp(r'(광역시|통합특별시|특별자치도|특별시)$'), '');
  if (last.length > 2) last = last.replaceFirst(RegExp(r'[시군구]$'), '');
  return last;
}

/// `경상북도 > 영양군` → `경북`, `대구광역시` → `대구`.
/// 목록에 없는 시·도는 접미사만 떼어 씁니다.
String shortProvinceName(String name) {
  final first = name.split('>').first.trim();
  return _provinceNames[first] ??
      first.replaceFirst(RegExp(r'(광역시|통합특별시|특별자치도|특별자치시|특별시|도)$'), '');
}

const _provinceNames = {
  '서울특별시': '서울',
  '부산광역시': '부산',
  '대구광역시': '대구',
  '인천광역시': '인천',
  '대전광역시': '대전',
  '울산광역시': '울산',
  '세종특별자치시': '세종',
  '경기도': '경기',
  '강원특별자치도': '강원',
  '충청북도': '충북',
  '충청남도': '충남',
  '전북특별자치도': '전북',
  '전남광주통합특별시': '전남',
  '경상북도': '경북',
  '경상남도': '경남',
  '제주특별자치도': '제주',
};

String _defaultDescription(
  String regionName,
  String category,
  List<int> peakMonths,
) {
  final region = regionName.replaceAll(' > ', ' ');
  final kind = category == '기타' ? '특산물' : category;
  if (peakMonths.isEmpty) return '$region의 제철 $kind';
  final peak = peakMonths.map((m) => '$m월').join('·');
  return '$peak에 가장 맛있는 $region의 $kind';
}

/// DB에 이모지가 없어 이름으로 추측합니다. 앞쪽 항목이 우선입니다.
/// 한 글자 키워드는 다른 이름에 섞이기 쉬워(배추의 '배') 끝 글자로만 봅니다.
const _emojiKeywords = [
  ('막걸리', '🍶'),
  ('주', '🍶'),
  ('배추', '🥬'),
  ('고구마', '🍠'),
  ('감자', '🥔'),
  ('사과', '🍎'),
  ('딸기', '🍓'),
  ('토마토', '🍅'),
  ('복숭아', '🍑'),
  ('포도', '🍇'),
  ('샤인머스캣', '🍇'),
  ('수박', '🍉'),
  ('멜론', '🍈'),
  ('참외', '🍈'),
  ('블루베리', '🫐'),
  ('아로니아', '🫐'),
  ('감귤', '🍊'),
  ('한라봉', '🍊'),
  ('귤', '🍊'),
  ('레몬', '🍋'),
  ('키위', '🥝'),
  ('다래', '🥝'),
  ('체리', '🍒'),
  ('자두', '🍑'),
  ('매실', '🍏'),
  ('오미자', '🍒'),
  ('대추', '🍎'),
  ('밤', '🌰'),
  ('호두', '🌰'),
  ('잣', '🌰'),
  ('옥수수', '🌽'),
  ('마늘', '🧄'),
  ('양파', '🧅'),
  ('파프리카', '🫑'),
  ('피망', '🫑'),
  ('고추', '🌶️'),
  ('오이', '🥒'),
  ('호박', '🎃'),
  ('당근', '🥕'),
  ('브로콜리', '🥦'),
  ('생강', '🫚'),
  ('인삼', '🌱'),
  ('콩', '🫘'),
  ('버섯', '🍄'),
  ('송이', '🍄'),
  ('표고', '🍄'),
  ('쌀', '🍚'),
  ('미', '🍚'),
  ('보리', '🌾'),
  ('잡곡', '🌾'),
  ('한우', '🐄'),
  ('소고기', '🐄'),
  ('한돈', '🐖'),
  ('돼지', '🐖'),
  ('흑돼지', '🐖'),
  ('닭', '🐔'),
  ('오리', '🦆'),
  ('달걀', '🥚'),
  ('계란', '🥚'),
  ('우유', '🥛'),
  ('꿀', '🍯'),
  ('조청', '🍯'),
  ('굴', '🦪'),
  ('전복', '🦪'),
  ('새우', '🦐'),
  ('대하', '🦐'),
  ('게', '🦀'),
  ('오징어', '🦑'),
  ('문어', '🐙'),
  ('낙지', '🐙'),
  ('미역', '🌿'),
  ('다시마', '🌿'),
  ('김', '🌿'),
  ('멸치', '🐟'),
  ('차', '🍵'),
  ('배', '🍐'),
];

const categoryEmoji = {
  '과일': '🍎',
  '채소': '🥬',
  '수산물': '🐟',
  '축산물': '🥩',
  '곡물': '🌾',
  '버섯': '🍄',
  '기타': '🍽️',
};

String foodEmoji(String name, String category) {
  final compact = name.replaceAll(' ', '');
  for (final (keyword, emoji) in _emojiKeywords) {
    final hit = keyword.length == 1
        ? compact.endsWith(keyword)
        : compact.contains(keyword);
    if (hit) return emoji;
  }
  return categoryEmoji[category] ?? '🍽️';
}
