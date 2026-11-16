/// 홈 화면의 "오늘의 제철 레시피" 카드 하나.
///
/// 아직 레시피 DB와 AI 추천이 없어 앱에 넣어 둔 샘플을 씁니다.
class Recipe {
  const Recipe({
    required this.name,
    required this.emoji,
    required this.category,
    required this.minutes,
    required this.difficulty,
    required this.note,
    required this.months,
  });

  final String name;
  final String emoji;

  /// 카드 윗부분 색을 정하는 음식 카테고리(`과일`, `수산물` 등).
  final String category;
  final int minutes;
  final String difficulty;

  /// 카드 아래쪽 초록 글씨. 왜 지금 먹기 좋은지 한 줄로 적습니다.
  final String note;
  final List<int> months;
}

/// [month]에 어울리는 레시피.
List<Recipe> recipesFor(int month) =>
    sampleRecipes.where((r) => r.months.contains(month)).toList();

const sampleRecipes = [
  Recipe(
    name: '냉이 된장국',
    emoji: '🌿',
    category: '채소',
    minutes: 20,
    difficulty: '쉬움',
    note: '봄 냉이 향이 가장 진할 때',
    months: [3, 4],
  ),
  Recipe(
    name: '주꾸미 볶음',
    emoji: '🐙',
    category: '수산물',
    minutes: 25,
    difficulty: '보통',
    note: '알이 꽉 찬 봄 주꾸미',
    months: [3, 4],
  ),
  Recipe(
    name: '딸기 요거트볼',
    emoji: '🍓',
    category: '과일',
    minutes: 10,
    difficulty: '쉬움',
    note: '봄 딸기 당도 최고',
    months: [2, 3, 4, 5],
  ),
  Recipe(
    name: '햇감자 조림',
    emoji: '🥔',
    category: '채소',
    minutes: 30,
    difficulty: '쉬움',
    note: '포슬포슬한 초여름 햇감자',
    months: [5, 6, 7],
  ),
  Recipe(
    name: '오이 냉국',
    emoji: '🥒',
    category: '채소',
    minutes: 10,
    difficulty: '쉬움',
    note: '더위를 식혀 주는 여름 오이',
    months: [6, 7, 8],
  ),
  Recipe(
    name: '옥수수 버터구이',
    emoji: '🌽',
    category: '곡물',
    minutes: 15,
    difficulty: '쉬움',
    note: '알이 탱글한 여름 옥수수',
    months: [7, 8],
  ),
  Recipe(
    name: '복숭아 샐러드',
    emoji: '🍑',
    category: '과일',
    minutes: 10,
    difficulty: '쉬움',
    note: '과즙 가득한 한여름 복숭아',
    months: [7, 8, 9],
  ),
  Recipe(
    name: '고구마 맛탕',
    emoji: '🍠',
    category: '과일',
    minutes: 20,
    difficulty: '쉬움',
    note: '10월 고구마 당도 최고',
    months: [9, 10, 11],
  ),
  Recipe(
    name: '전어 구이',
    emoji: '🐟',
    category: '수산물',
    minutes: 25,
    difficulty: '보통',
    note: '가을 전어 기름 가득',
    months: [9, 10],
  ),
  Recipe(
    name: '햇밤 솥밥',
    emoji: '🌰',
    category: '곡물',
    minutes: 35,
    difficulty: '보통',
    note: '햇밤이 가장 달 때',
    months: [9, 10, 11],
  ),
  Recipe(
    name: '사과 크럼블',
    emoji: '🍎',
    category: '과일',
    minutes: 40,
    difficulty: '보통',
    note: '새콤달콤한 가을 사과',
    months: [10, 11],
  ),
  Recipe(
    name: '굴 무침',
    emoji: '🦪',
    category: '수산물',
    minutes: 15,
    difficulty: '쉬움',
    note: '살이 오른 겨울 굴',
    months: [11, 12, 1, 2],
  ),
  Recipe(
    name: '배추 된장국',
    emoji: '🥬',
    category: '채소',
    minutes: 20,
    difficulty: '쉬움',
    note: '단맛이 든 겨울 배추',
    months: [11, 12, 1],
  ),
  Recipe(
    name: '귤 정과',
    emoji: '🍊',
    category: '과일',
    minutes: 30,
    difficulty: '보통',
    note: '겨울 감귤이 가장 달 때',
    months: [12, 1, 2],
  ),
];
