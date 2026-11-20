// 4단계: 부족한 영양소를 가장 잘 채워 주는 "이번 달 제철 재료" 추천
//
// 예) 비타민 C 45% → "단감 100g을 곁들이면 비타민 C 45% → 132%"
//
// 방법 (그리디):
//  1) 메뉴에서 목표의 100%가 안 되는 영양소 = 채울 빈칸
//  2) 제철 후보마다 "1회 분량"을 더했을 때 빈칸을 얼마나 채우는지 점수 계산
//     (넘친 만큼은 점수에 안 들어감, 칼로리·나트륨이 넘치면 감점, 가장 맛있는 달이면 가산점)
//  3) 가장 점수 높은 것을 고르고, 채워진 상태에서 다시 2)를 반복 → 최대 3개
import { type Item, type MealTargets, type NutrientKey, type NutrientRow } from "./nutrition.ts";

export type Candidate = { name: string; peak: boolean; item: Item };

export type Suggestion = {
  /** 화면에 보여 줄 이름 (제철 음식 그룹 이름, 예: 단감) */
  name: string;
  /** 계산에 쓴 성분표 항목 (예: 감, 단감, 생것) */
  item: string;
  code: string;
  grams: number;
  peak: boolean;
  kcal: number;
  /** 눈에 띄게 좋아지는 영양소 (목표 대비 %) */
  fills: { key: NutrientKey; label: string; before: number; after: number }[];
};

/** 채울 대상 영양소와 중요도 (칼로리·탄수화물은 3단계 그램 조정에서 이미 맞춤) */
const WEIGHTS: Partial<Record<NutrientKey, number>> = {
  protein_g: 1.5, calcium_mg: 1.2, fiber_g: 1, iron_mg: 1, vit_a_ug_rae: 1, vit_c_mg: 1,
  potassium_mg: 0.7, thiamin_mg: 0.6, riboflavin_mg: 0.6,
};

/** 성분표 대분류별 "곁들이기 1회 분량"(g). 없는 분류(곡류·양념·음료·술 등)는 추천하지 않음 */
const PORTION: Record<string, number> = {
  과일류: 100, // 단감 반~1개
  채소류: 70, // 나물 한 접시
  버섯류: 50,
  "어패류 및 그 제품": 70,
  "육류 및 그 제품": 70,
  난류: 50, // 달걀 1개
  두류: 80, // 두부 1/4모
  해조류: 20,
  "감자류 및 전분류": 100,
  "견과류 및 종실류": 15, // 한 줌
  "우유 및 그 제품": 200, // 한 컵
};

/** 날로 한 접시씩 먹지 않는 향신·양념 채소 (유자 100g은 이상함) */
const NOT_A_SIDE = /^(유자|레몬|라임|생강|마늘|고추|산초|후추|파|쪽파|대파|부추|고수|깻잎|들깻잎)/;
const PROCESSED = /(김치|장아찌|젓|절임|조림|튀김|통조림|말랭이|청$|잼$|즙$|가루|말린것|건조)/;

const MAX_SUGGESTIONS = 3;
const MIN_GAIN = 0.15; // 이보다 효과가 작으면 추천 안 함
const PEAK_BONUS = 1.2; // 지금이 가장 맛있는 달이면
const REPEAT_PENALTY = 0.7; // 앞 메뉴에서 이미 추천한 재료면 (메뉴마다 같은 추천 반복 방지)
const LIKE_BONUS = 1.3; // 5단계: 좋아하는 재료면
const ENERGY_WEIGHT = 2; // 칼로리 부족 메뉴에서 칼로리 채우기의 중요도
const ADULT_MEAL_KCAL = 667; // 19~29세 여자 한 끼. 분량은 이 기준으로 정함

const roundTo5 = (g: number) => Math.max(5, Math.round(g / 5) * 5);

const val = (it: Item, k: NutrientKey) => {
  const v = Number(it[k]);
  return Number.isFinite(v) ? v : 0;
};

/**
 * @param avoid 다른 메뉴에서 이미 추천한 재료 이름 (점수를 깎아서 메뉴마다 다양하게)
 */
export function suggest(
  rows: NutrientRow[], candidates: Candidate[], menuCodes: Set<string>, mt: MealTargets, avoid: Set<string> = new Set(),
  /** 5단계 취향: 싫어하는 재료는 빼고, 좋아하는 재료는 점수 ×1.3 */
  taste?: { likes: Set<string>; dislikes: Set<string>; keyOf: (c: Candidate) => string | null },
): Suggestion[] {
  const tasteKey = new Map<Candidate, string | null>();
  const keyOf = (c: Candidate) => {
    if (!taste) return null;
    if (!tasteKey.has(c)) tasteKey.set(c, taste.keyOf(c));
    return tasteKey.get(c)!;
  };
  // 아이처럼 한 끼 목표가 작으면 분량도 줄임 (4세 467kcal → 70%)
  const portionFactor = Math.min(1.2, Math.max(0.5, mt.energy / ADULT_MEAL_KCAL));
  const portionOf = (c: Candidate) => roundTo5(PORTION[c.item.category ?? ""] * portionFactor);
  // 지금 상태 (추천을 하나 고를 때마다 갱신)
  const amount = new Map<NutrientKey, number>(rows.map((r) => [r.key, r.amount]));
  // 그램 조정 한도(1.4배)를 넘어서도 칼로리가 모자란 메뉴면 칼로리도 채울 대상 (당근 23kcal보다 고구마·두부가 먼저)
  const energyLow = rows.find((r) => r.key === "energy_kcal")?.status === "low";
  const weights: Partial<Record<NutrientKey, number>> = energyLow ? { ...WEIGHTS, energy_kcal: ENERGY_WEIGHT } : WEIGHTS;
  const targetOf = new Map<NutrientKey, number>();
  for (const r of rows) if (weights[r.key] && r.target) targetOf.set(r.key, r.target);
  const sodiumMax = mt.max.sodium_mg ?? Infinity;

  // 부족한 게 하나도 없으면 추천 안 함 (status low가 하나라도 있어야)
  if (!rows.some((r) => weights[r.key] && r.status === "low")) return [];

  const pool = candidates.filter((c) => {
    const portion = PORTION[c.item.category ?? ""];
    if (!portion || menuCodes.has(c.item.code) || NOT_A_SIDE.test(c.name) || PROCESSED.test(c.item.name) || PROCESSED.test(c.name)) return false;
    const k = keyOf(c);
    return !(k && taste?.dislikes.has(k));
  });

  const picked: Suggestion[] = [];
  const usedNames = new Set<string>();
  for (let round = 0; round < MAX_SUGGESTIONS; round++) {
    let best: { c: Candidate; grams: number; score: number } | null = null;
    for (const c of pool) {
      if (usedNames.has(c.name)) continue;
      const grams = portionOf(c);
      let gain = 0;
      for (const [k, target] of targetOf) {
        const gap = Math.max(0, target - (amount.get(k) ?? 0));
        if (gap <= 0) continue;
        const add = (val(c.item, k) * grams) / 100;
        gain += (weights[k] ?? 0) * Math.min(add, gap) / target;
      }
      if (gain <= 0) continue;
      // 감점: 칼로리가 목표의 115%를 넘게 되거나, 나트륨 한 끼 상한을 넘게 되면
      const kcalAfter = (amount.get("energy_kcal") ?? 0) + (val(c.item, "energy_kcal") * grams) / 100;
      const kcalOver = Math.max(0, kcalAfter - mt.energy * 1.15) / mt.energy;
      const sodiumAfter = (amount.get("sodium_mg") ?? 0) + (val(c.item, "sodium_mg") * grams) / 100;
      const sodiumOver = sodiumAfter > sodiumMax ? 1 + (sodiumAfter - sodiumMax) / sodiumMax : 0;
      const k = keyOf(c);
      const liked = !!(k && taste?.likes.has(k));
      const score = (gain - kcalOver * 2 - sodiumOver) * (c.peak ? PEAK_BONUS : 1) * (avoid.has(c.name) ? REPEAT_PENALTY : 1) *
        (liked ? LIKE_BONUS : 1);
      if (score >= MIN_GAIN && (!best || score > best.score)) best = { c, grams, score };
    }
    if (!best) break;

    const { c, grams } = best;
    const fills: Suggestion["fills"] = [];
    for (const [k, target] of targetOf) {
      const before = amount.get(k) ?? 0;
      const after = before + (val(c.item, k) * grams) / 100;
      const b = Math.round((before / target) * 100), a = Math.round((after / target) * 100);
      if (a - b >= 10 && b < 100) fills.push({ key: k, label: rows.find((r) => r.key === k)!.label, before: b, after: a });
    }
    for (const r of rows) amount.set(r.key, (amount.get(r.key) ?? 0) + (val(c.item, r.key) * grams) / 100);
    usedNames.add(c.name);
    picked.push({
      name: c.name, item: c.item.name, code: c.item.code, grams, peak: c.peak,
      kcal: Math.round((val(c.item, "energy_kcal") * grams) / 100),
      fills: fills.sort((x, y) => (y.after - y.before) - (x.after - x.before)).slice(0, 4),
    });
  }
  return picked;
}
