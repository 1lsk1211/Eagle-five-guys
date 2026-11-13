import '../models/nutrition.dart';

/// 재료 역할. 예시 식단을 짤 때 한 끼 구성(주식·단백질·채소·과일)을 맞추는 데 씀
enum IngredientRole { grain, protein, vegetable, fruit, dairy }

/// 재료 하나의 성분표 값 (먹는 부분 100g당) + 보정할 때 쓰는 양 범위
class FoodComposition {
  const FoodComposition({
    required this.name,
    required this.category,
    required this.role,
    required this.per100g,
    this.aliases = const [],
    this.refuseRate = 0,
    this.defaultGrams = 100,
    this.minGrams = 20,
    this.maxGrams = 250,
  });

  final String name;

  /// 육류·수산물·채소·과일·곡물·기타
  final String category;
  final IngredientRole role;
  final NutrientAmounts per100g;

  /// 입력할 때 같은 재료로 볼 이름 (닭 → 닭가슴살)
  final List<String> aliases;

  /// 폐기율(%). 껍질·씨처럼 버리는 비율
  final double refuseRate;

  /// 양을 안 넣었을 때 1회 기본량(g)
  final double defaultGrams;
  final double minGrams;
  final double maxGrams;

  /// [grams]만큼 샀을 때 실제로 먹는 양
  double edible(double grams) => grams * (1 - refuseRate / 100);

  bool matches(String input) {
    final query = input.replaceAll(' ', '');
    return query == name || aliases.contains(query);
  }
}

/// 서버 성분표가 준비되기 전까지 쓰는 **예시 값**
///
/// 국가표준식품성분표 값을 대략 옮긴 것이라 정확하지 않음.
/// 실제 서비스에서는 Supabase `food_composition` 값을 씀
const demoCompositions = [
  FoodComposition(
    name: '쌀밥',
    category: '곡물',
    role: IngredientRole.grain,
    aliases: ['밥', '쌀', '흰쌀밥'],
    defaultGrams: 210,
    minGrams: 100,
    maxGrams: 300,
    per100g: {
      Nutrient.energy: 150, Nutrient.carbohydrate: 33, Nutrient.protein: 2.7,
      Nutrient.fat: 0.3, Nutrient.sugars: 0, Nutrient.fiber: 0.3,
      Nutrient.calcium: 3, Nutrient.iron: 0.2, Nutrient.potassium: 35,
      Nutrient.sodium: 2, Nutrient.vitaminA: 0, Nutrient.vitaminC: 0,
      Nutrient.folate: 3, Nutrient.vitaminD: 0,
    },
  ),
  FoodComposition(
    name: '닭가슴살',
    category: '육류',
    role: IngredientRole.protein,
    aliases: ['닭', '닭고기', '닭 가슴살'],
    defaultGrams: 120,
    minGrams: 60,
    maxGrams: 200,
    per100g: {
      Nutrient.energy: 106, Nutrient.carbohydrate: 0, Nutrient.protein: 23,
      Nutrient.fat: 1, Nutrient.sugars: 0, Nutrient.fiber: 0,
      Nutrient.calcium: 4, Nutrient.iron: 0.4, Nutrient.potassium: 300,
      Nutrient.sodium: 50, Nutrient.vitaminA: 6, Nutrient.vitaminC: 0,
      Nutrient.folate: 4, Nutrient.vitaminD: 0.1,
    },
  ),
  FoodComposition(
    name: '닭다리살',
    category: '육류',
    role: IngredientRole.protein,
    aliases: ['닭다리'],
    defaultGrams: 120,
    minGrams: 60,
    maxGrams: 200,
    per100g: {
      Nutrient.energy: 160, Nutrient.carbohydrate: 0, Nutrient.protein: 18,
      Nutrient.fat: 9.5, Nutrient.sugars: 0, Nutrient.fiber: 0,
      Nutrient.calcium: 8, Nutrient.iron: 0.8, Nutrient.potassium: 250,
      Nutrient.sodium: 80, Nutrient.vitaminA: 15, Nutrient.vitaminC: 0,
      Nutrient.folate: 7, Nutrient.vitaminD: 0.2,
    },
  ),
  FoodComposition(
    name: '고등어',
    category: '수산물',
    role: IngredientRole.protein,
    refuseRate: 35,
    defaultGrams: 150,
    minGrams: 80,
    maxGrams: 250,
    per100g: {
      Nutrient.energy: 183, Nutrient.carbohydrate: 0, Nutrient.protein: 20,
      Nutrient.fat: 11, Nutrient.sugars: 0, Nutrient.fiber: 0,
      Nutrient.calcium: 8, Nutrient.iron: 1.3, Nutrient.potassium: 330,
      Nutrient.sodium: 90, Nutrient.vitaminA: 30, Nutrient.vitaminC: 0,
      Nutrient.folate: 10, Nutrient.vitaminD: 6,
    },
  ),
  FoodComposition(
    name: '두부',
    category: '기타',
    role: IngredientRole.protein,
    defaultGrams: 100,
    minGrams: 50,
    maxGrams: 200,
    per100g: {
      Nutrient.energy: 85, Nutrient.carbohydrate: 2.5, Nutrient.protein: 9.5,
      Nutrient.fat: 5, Nutrient.sugars: 0.5, Nutrient.fiber: 0.5,
      Nutrient.calcium: 120, Nutrient.iron: 1.5, Nutrient.potassium: 140,
      Nutrient.sodium: 5, Nutrient.vitaminA: 0, Nutrient.vitaminC: 0,
      Nutrient.folate: 20, Nutrient.vitaminD: 0,
    },
  ),
  FoodComposition(
    name: '달걀',
    category: '기타',
    role: IngredientRole.protein,
    aliases: ['계란'],
    refuseRate: 12,
    defaultGrams: 60,
    minGrams: 50,
    maxGrams: 150,
    per100g: {
      Nutrient.energy: 136, Nutrient.carbohydrate: 0.7, Nutrient.protein: 12.4,
      Nutrient.fat: 9, Nutrient.sugars: 0.4, Nutrient.fiber: 0,
      Nutrient.calcium: 52, Nutrient.iron: 1.7, Nutrient.potassium: 130,
      Nutrient.sodium: 135, Nutrient.vitaminA: 136, Nutrient.vitaminC: 0,
      Nutrient.folate: 60, Nutrient.vitaminD: 2,
    },
  ),
  FoodComposition(
    name: '상추',
    category: '채소',
    role: IngredientRole.vegetable,
    refuseRate: 10,
    defaultGrams: 50,
    minGrams: 20,
    maxGrams: 100,
    per100g: {
      Nutrient.energy: 19, Nutrient.carbohydrate: 3, Nutrient.protein: 1.5,
      Nutrient.fat: 0.3, Nutrient.sugars: 0.5, Nutrient.fiber: 2,
      Nutrient.calcium: 56, Nutrient.iron: 1, Nutrient.potassium: 238,
      Nutrient.sodium: 9, Nutrient.vitaminA: 184, Nutrient.vitaminC: 10,
      Nutrient.folate: 70, Nutrient.vitaminD: 0,
    },
  ),
  FoodComposition(
    name: '시금치',
    category: '채소',
    role: IngredientRole.vegetable,
    refuseRate: 10,
    defaultGrams: 70,
    minGrams: 30,
    maxGrams: 150,
    per100g: {
      Nutrient.energy: 24, Nutrient.carbohydrate: 3.6, Nutrient.protein: 2.5,
      Nutrient.fat: 0.4, Nutrient.sugars: 0.4, Nutrient.fiber: 2.8,
      Nutrient.calcium: 50, Nutrient.iron: 2.6, Nutrient.potassium: 500,
      Nutrient.sodium: 50, Nutrient.vitaminA: 300, Nutrient.vitaminC: 40,
      Nutrient.folate: 150, Nutrient.vitaminD: 0,
    },
  ),
  FoodComposition(
    name: '무',
    category: '채소',
    role: IngredientRole.vegetable,
    refuseRate: 10,
    defaultGrams: 80,
    minGrams: 30,
    maxGrams: 200,
    per100g: {
      Nutrient.energy: 18, Nutrient.carbohydrate: 4, Nutrient.protein: 0.7,
      Nutrient.fat: 0.1, Nutrient.sugars: 2.5, Nutrient.fiber: 1.2,
      Nutrient.calcium: 25, Nutrient.iron: 0.2, Nutrient.potassium: 210,
      Nutrient.sodium: 15, Nutrient.vitaminA: 0, Nutrient.vitaminC: 13,
      Nutrient.folate: 30, Nutrient.vitaminD: 0,
    },
  ),
  FoodComposition(
    name: '양파',
    category: '채소',
    role: IngredientRole.vegetable,
    refuseRate: 6,
    defaultGrams: 50,
    minGrams: 20,
    maxGrams: 120,
    per100g: {
      Nutrient.energy: 35, Nutrient.carbohydrate: 8, Nutrient.protein: 1,
      Nutrient.fat: 0.1, Nutrient.sugars: 5, Nutrient.fiber: 1.6,
      Nutrient.calcium: 16, Nutrient.iron: 0.2, Nutrient.potassium: 144,
      Nutrient.sodium: 3, Nutrient.vitaminA: 0, Nutrient.vitaminC: 6,
      Nutrient.folate: 16, Nutrient.vitaminD: 0,
    },
  ),
  FoodComposition(
    name: '배추김치',
    category: '채소',
    role: IngredientRole.vegetable,
    aliases: ['김치'],
    defaultGrams: 40,
    minGrams: 20,
    maxGrams: 80,
    per100g: {
      Nutrient.energy: 20, Nutrient.carbohydrate: 3.5, Nutrient.protein: 1.5,
      Nutrient.fat: 0.5, Nutrient.sugars: 1, Nutrient.fiber: 2.5,
      Nutrient.calcium: 40, Nutrient.iron: 0.5, Nutrient.potassium: 250,
      Nutrient.sodium: 600, Nutrient.vitaminA: 20, Nutrient.vitaminC: 15,
      Nutrient.folate: 50, Nutrient.vitaminD: 0,
    },
  ),
  FoodComposition(
    name: '사과',
    category: '과일',
    role: IngredientRole.fruit,
    refuseRate: 12,
    defaultGrams: 125,
    minGrams: 50,
    maxGrams: 250,
    per100g: {
      Nutrient.energy: 53, Nutrient.carbohydrate: 14.4, Nutrient.protein: 0.2,
      Nutrient.fat: 0.1, Nutrient.sugars: 11.9, Nutrient.fiber: 1.9,
      Nutrient.calcium: 4, Nutrient.iron: 0.1, Nutrient.potassium: 107,
      Nutrient.sodium: 1, Nutrient.vitaminA: 1, Nutrient.vitaminC: 3,
      Nutrient.folate: 3, Nutrient.vitaminD: 0,
    },
  ),
  FoodComposition(
    name: '포도',
    category: '과일',
    role: IngredientRole.fruit,
    refuseRate: 20,
    defaultGrams: 100,
    minGrams: 50,
    maxGrams: 200,
    per100g: {
      Nutrient.energy: 57, Nutrient.carbohydrate: 15, Nutrient.protein: 0.5,
      Nutrient.fat: 0.1, Nutrient.sugars: 13.5, Nutrient.fiber: 0.5,
      Nutrient.calcium: 5, Nutrient.iron: 0.2, Nutrient.potassium: 130,
      Nutrient.sodium: 1, Nutrient.vitaminA: 2, Nutrient.vitaminC: 2,
      Nutrient.folate: 4, Nutrient.vitaminD: 0,
    },
  ),
  FoodComposition(
    name: '귤',
    category: '과일',
    role: IngredientRole.fruit,
    aliases: ['감귤'],
    refuseRate: 25,
    defaultGrams: 100,
    minGrams: 50,
    maxGrams: 200,
    per100g: {
      Nutrient.energy: 39, Nutrient.carbohydrate: 10, Nutrient.protein: 0.7,
      Nutrient.fat: 0.1, Nutrient.sugars: 8.5, Nutrient.fiber: 1,
      Nutrient.calcium: 15, Nutrient.iron: 0.1, Nutrient.potassium: 150,
      Nutrient.sodium: 1, Nutrient.vitaminA: 30, Nutrient.vitaminC: 30,
      Nutrient.folate: 20, Nutrient.vitaminD: 0,
    },
  ),
  FoodComposition(
    name: '우유',
    category: '기타',
    role: IngredientRole.dairy,
    defaultGrams: 200,
    minGrams: 100,
    maxGrams: 300,
    per100g: {
      Nutrient.energy: 65, Nutrient.carbohydrate: 5, Nutrient.protein: 3.2,
      Nutrient.fat: 3.6, Nutrient.sugars: 4.8, Nutrient.fiber: 0,
      Nutrient.calcium: 110, Nutrient.iron: 0, Nutrient.potassium: 150,
      Nutrient.sodium: 40, Nutrient.vitaminA: 50, Nutrient.vitaminC: 0,
      Nutrient.folate: 5, Nutrient.vitaminD: 0.5,
    },
  ),
];

/// 기본 재료 (집에 늘 있다고 볼 수 있는 것)
const basicIngredientNames = ['쌀밥', '달걀', '배추김치'];

FoodComposition? findComposition(String name) {
  for (final c in demoCompositions) {
    if (c.matches(name)) return c;
  }
  return null;
}
