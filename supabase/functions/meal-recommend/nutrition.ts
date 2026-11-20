// 영양 계산 로직 (DB·네트워크 없이 동작하는 순수 함수들 → Deno로 단위 테스트 가능)
//
// 1) 재료 이름 → 성분표(nutrition_items) 항목 찾기
// 2) 재료 그램 × 100g당 영양 → 한 끼 합계
// 3) 성별·나이 하루 기준 × 끼니 비율(기본 1/3) → 한 끼 목표, 충족률
// 4) 말이 안 되는 메뉴(양이 너무 적거나 많음) 걸러내기, 칼로리 기준 그램 조정
// 5) LLM에게 고쳐 달라고 할 문장 만들기

// ───────────────────────── 타입 ─────────────────────────

export const NUTRIENTS = [
  { key: "energy_kcal", label: "에너지", unit: "kcal" },
  { key: "carb_g", label: "탄수화물", unit: "g" },
  { key: "protein_g", label: "단백질", unit: "g" },
  { key: "fat_g", label: "지방", unit: "g" },
  { key: "sat_fat_g", label: "포화지방", unit: "g" },
  { key: "sugar_g", label: "당류", unit: "g" },
  { key: "fiber_g", label: "식이섬유", unit: "g" },
  { key: "sodium_mg", label: "나트륨", unit: "mg" },
  { key: "potassium_mg", label: "칼륨", unit: "mg" },
  { key: "calcium_mg", label: "칼슘", unit: "mg" },
  { key: "iron_mg", label: "철", unit: "mg" },
  { key: "vit_a_ug_rae", label: "비타민 A", unit: "μg RAE" },
  { key: "thiamin_mg", label: "티아민", unit: "mg" },
  { key: "riboflavin_mg", label: "리보플라빈", unit: "mg" },
  { key: "vit_c_mg", label: "비타민 C", unit: "mg" },
] as const;
export type NutrientKey = typeof NUTRIENTS[number]["key"];

export type Item = {
  code: string;
  name: string;
  rep_name: string | null;
  category: string | null;
} & Partial<Record<NutrientKey, number | null>>;

export type Target = { sex: string; age_min: number; age_max: number; nutrient: string; kind: string; value: number };

export type Db = {
  items: Item[];
  aliases: { alias: string; code: string }[];
  groups: { id: number; name: string }[];
  groupLinks: { group_id: number; code: string }[];
  targets: Target[];
  /** 제철 음식 (4단계 추천 후보용) */
  foods?: { id: number; group_id: number | null }[];
};

export type Ingredient = { name: string; grams: number };
export type Menu = { name: string; description?: string; ingredients: Ingredient[]; steps?: string[] };
export const ACTIVITIES = ["sedentary", "low", "active", "very_active"] as const;
export type Activity = typeof ACTIVITIES[number];
/** 키·몸무게가 있으면 칼로리 목표를 체격에 맞춰 계산 (없으면 성별·나이 기준표 값) */
export type Profile = {
  sex: "M" | "F";
  birth_year: number;
  height_cm?: number | null;
  weight_kg?: number | null;
  activity_level?: Activity | null;
};

// ───────────────────── 1) 재료 이름 → 성분표 ─────────────────────

/** 성분표에 없는 흔한 이름 → 성분표에서 찾을 이름 (DB의 ingredient_aliases가 있으면 그게 먼저) */
const BUILTIN_ALIASES: Record<string, string[]> = {
  식용유: ["콩기름"],
  기름: ["콩기름"],
  포도씨유: ["포도씨유", "콩기름"],
  깨소금: ["참깨, 볶은것", "참깨"],
  통깨: ["참깨, 볶은것", "참깨"],
  깨: ["참깨, 볶은것", "참깨"],
  후춧가루: ["후추"],
  계란: ["달걀, 생것", "달걀"],
  파: ["파, 대파, 생것"],
  쪽파: ["파, 쪽파, 생것", "파, 대파, 생것"],
  흰쌀밥: ["멥쌀, 백미, 밥"],
  쌀밥: ["멥쌀, 백미, 밥"],
  잡곡밥: ["멥쌀, 현미, 밥", "멥쌀, 백미, 밥"],
  현미밥: ["멥쌀, 현미, 밥"],
};

/** "돼지 앞다리살"처럼 줄여 쓴 첫 단어 → 성분표 대표식품명 */
const REP_SYNONYM: Record<string, string> = { 돼지: "돼지고기", 소: "소고기", 쇠고기: "소고기", 닭: "닭고기", 계란: "달걀" };

/** 영양이 없어서 계산에서 빼는 재료 (못 찾은 재료로 치지 않음) */
const SKIP = new Set(["물", "얼음", "정수", "생수"]);

/** 손질 방법을 나타내는 앞말 → 떼고 다시 찾기 (다진마늘 → 마늘) */
const PREP_PREFIX = /^(다진|다진것|깐|채썬|채 썬|썬|송송 썬|송송썬|잘게 썬|간|으깬|데친|삶은|볶은|구운|말린|생|냉동|손질한|불린)\s*/;

/** 생재료와 영양(특히 나트륨·당류)이 크게 다른 가공품 */
const PROCESSED = /(김치|장아찌|젓|절임|조림|튀김|통조림|말랭이|청$|잼$|즙$)/;

const norm = (s: string) => s.replace(/\(.*?\)/g, "").replace(/\s+/g, "").trim();

export type Match = {
  item: Item | null;
  method: "skip" | "alias" | "group" | "rep_name" | "prefix" | "contains" | "none";
  /** contains로 찾은 건 추정이라 낮음 */
  confident: boolean;
};

export class Matcher {
  private byCode = new Map<string, Item>();
  private byName = new Map<string, Item>();
  private byRep = new Map<string, Item[]>();
  private aliasCode = new Map<string, string>();
  private groupCode = new Map<string, string>();
  /** 이름 일부로 찾을 때 쓸 키 (긴 것부터) */
  private containKeys: { key: string; resolve: () => Item | null }[] = [];

  constructor(db: Db) {
    for (const it of db.items) {
      this.byCode.set(it.code, it);
      this.byName.set(norm(it.name), it);
      if (it.rep_name) {
        const k = norm(it.rep_name);
        if (!this.byRep.has(k)) this.byRep.set(k, []);
        this.byRep.get(k)!.push(it);
      }
    }
    for (const a of db.aliases) this.aliasCode.set(norm(a.alias), a.code);
    const groupName = new Map(db.groups.map((g) => [g.id, g.name]));
    for (const l of db.groupLinks) {
      const name = groupName.get(l.group_id);
      if (name) this.groupCode.set(norm(name), l.code);
    }
    const keys = new Set<string>([...this.aliasCode.keys(), ...this.groupCode.keys(), ...this.byRep.keys(),
      ...Object.keys(BUILTIN_ALIASES).map(norm)]);
    this.containKeys = [...keys]
      .filter((k) => k.length >= 1)
      .sort((a, b) => b.length - a.length)
      .map((key) => ({ key, resolve: () => this.exact(key)?.item ?? null }));
  }

  /** 대표식품명 여러 개 중 고르기: "OO, 생것" > 이름이 대표명과 같은 것 > 가장 짧은 이름 */
  private bestOfRep(list: Item[], rep: string): Item {
    const raw = list.find((i) => norm(i.name) === rep + ",생것");
    if (raw) return raw;
    const same = list.find((i) => norm(i.name) === rep);
    if (same) return same;
    const fresh = list.filter((i) => i.name.includes("생것"));
    const pool = fresh.length ? fresh : list;
    return [...pool].sort((a, b) => a.name.length - b.name.length)[0];
  }

  private byTarget(target: string): Item | null {
    const k = norm(target);
    const exact = this.byName.get(k);
    if (exact) return exact;
    const reps = this.byRep.get(k);
    return reps ? this.bestOfRep(reps, k) : null;
  }

  private exact(k: string): { item: Item; method: Match["method"] } | null {
    const aliasCode = this.aliasCode.get(k);
    if (aliasCode && this.byCode.has(aliasCode)) return { item: this.byCode.get(aliasCode)!, method: "alias" };
    const builtin = BUILTIN_ALIASES[k];
    if (builtin) {
      for (const t of builtin) {
        const it = this.byTarget(t);
        if (it) return { item: it, method: "alias" };
      }
    }
    const groupCode = this.groupCode.get(k);
    if (groupCode && this.byCode.has(groupCode)) return { item: this.byCode.get(groupCode)!, method: "group" };
    const reps = this.byRep.get(k);
    if (reps) return { item: this.bestOfRep(reps, k), method: "rep_name" };
    const byName = this.byName.get(k);
    if (byName) return { item: byName, method: "rep_name" };
    return null;
  }

  /** 성분표 이름에 이 말이 들어 있는 항목 중 가장 알맞은 것 ("삼겹살" → "돼지고기, 삼겹살, 생것") */
  private byPart(word: string, within?: Item[]): Item | null {
    const w = norm(word);
    if (w.length < 2) return null;
    const pool = (within ?? [...this.byName.values()]).filter((i) => norm(i.name).split(",").includes(w) || (within ? norm(i.name).includes(w) : false));
    if (!pool.length) return null;
    const fresh = pool.filter((i) => i.name.includes("생것"));
    return [...(fresh.length ? fresh : pool)].sort((a, b) => a.name.length - b.name.length)[0];
  }

  match(rawName: string): Match {
    const k = norm(rawName);
    if (!k || SKIP.has(k)) return { item: null, method: "skip", confident: true };

    const e = this.exact(k);
    if (e) return { item: e.item, method: e.method, confident: true };

    const strippedRaw = rawName.replace(PREP_PREFIX, "").trim();
    const stripped = norm(strippedRaw);
    if (stripped && stripped !== k) {
      if (SKIP.has(stripped)) return { item: null, method: "skip", confident: true };
      const s = this.exact(stripped);
      if (s) return { item: s.item, method: "prefix", confident: true };
    }

    // "돼지고기 삼겹살", "소고기 양지" → 대표명이 돼지고기인 것 중 이름에 삼겹살이 들어간 항목
    const words = strippedRaw.split(/\s+/).filter(Boolean);
    if (words.length >= 2) {
      const first = norm(words[0]);
      const reps = this.byRep.get(REP_SYNONYM[first] ?? first);
      if (reps) {
        for (const part of words.slice(1)) {
          const it = this.byPart(part, reps) ?? this.byPart(part.replace(/살$/, ""), reps);
          if (it) return { item: it, method: "prefix", confident: true };
        }
      }
    }
    // "삼겹살"처럼 부위·품종 이름만 쓴 경우 → 성분표 이름의 한 칸과 정확히 같은 항목
    const part = this.byPart(stripped);
    if (part) return { item: part, method: "contains", confident: false };

    // 김치·장아찌·젓갈 등은 생재료와 짠맛이 전혀 달라서, 생재료로 대신 계산하지 않음
    if (PROCESSED.test(stripped)) return { item: null, method: "none", confident: false };

    // 이름 안에 아는 재료 이름이 들어 있으면 (국간장 → 간장, 무채 → 무). 긴 이름부터.
    // 한 글자 키(무, 배, 굴, 김)는 이름이 그 글자로 시작하고 짧을 때만 (배추 ≠ 배)
    for (const { key, resolve } of this.containKeys) {
      const hit = key.length >= 2 ? stripped.includes(key) : stripped.startsWith(key) && stripped.length <= 3;
      if (hit) {
        const it = resolve();
        if (it) return { item: it, method: "contains", confident: false };
      }
    }
    return { item: null, method: "none", confident: false };
  }
}

// ───────────────────── 2) 한 끼 목표 ─────────────────────

export const DEFAULT_MEAL_SHARE = 1 / 3;

/** 에너지 비율 기준 (2025 한국인 영양소 섭취기준). 포화지방은 원문 재확인 필요 */
export const ENERGY_RATIO = {
  carb: { min: 0.50, max: 0.65 },
  protein: { min: 0.10, max: 0.20 },
  fat: { min: 0.15, max: 0.30 },
  /** 2020년판 값(19세 이상 7% 미만, 3~18세 8% 미만). 2025년판 값 확인되면 바꾸기 */
  satFatMax: (age: number) => (age >= 19 ? 0.07 : 0.08),
  sugarMax: 0.20,
};

// ── 키·몸무게·활동량으로 하루 필요 칼로리(EER) 계산 ──
// 한국인 영양소 섭취기준(2020)의 에너지필요추정량 공식과 신체활동계수(PA).
// 기준표 값(표준 체격·"저활동적")과 같은 공식이라, 표준 체격을 넣으면 표 값과 거의 같게 나옴.
// 출처: 2020 한국인 에너지필요추정량 설정 및 앞으로의 과제, 표 1·2·5 (koreascience JAKO202108360693676)

const PA: Record<"adult" | "child", Record<"M" | "F", Record<Activity, number>>> = {
  adult: {
    M: { sedentary: 1.0, low: 1.11, active: 1.25, very_active: 1.48 },
    F: { sedentary: 1.0, low: 1.12, active: 1.27, very_active: 1.45 },
  },
  child: {
    M: { sedentary: 1.0, low: 1.13, active: 1.26, very_active: 1.42 },
    F: { sedentary: 1.0, low: 1.16, active: 1.31, very_active: 1.56 },
  },
};

/** 성인은 실제 몸무게 대신 BMI 18.5~25 범위 안으로 맞춘 몸무게를 씀 (비만이면 목표가 더 커지는 것 방지) */
const ADULT_BMI = { min: 18.5, max: 25 };
/** 기준표 값에서 너무 멀어지지 않게 (입력 실수 대비) */
const EER_RATIO = { min: 0.7, max: 1.5 };

function eerFormula(sex: "M" | "F", age: number, w: number, hM: number, act: Activity): number {
  if (age >= 19) {
    const pa = PA.adult[sex][act];
    return sex === "M"
      ? 662 - 9.53 * age + pa * (15.91 * w + 539.6 * hM)
      : 354 - 6.91 * age + pa * (9.36 * w + 726 * hM);
  }
  const pa = PA.child[sex][act];
  const deposit = age <= 8 ? 20 : 25; // 성장에 쓰는 에너지
  return (sex === "M"
    ? 88.5 - 61.9 * age + pa * (26.7 * w + 903 * hM)
    : 135.3 - 30.8 * age + pa * (10.0 * w + 934 * hM)) + deposit;
}

/** 키·몸무게가 없으면 null (→ 기준표 값 사용) */
export function personalEer(p: Profile, age: number, tableEer: number): number | null {
  const h = Number(p.height_cm), w = Number(p.weight_kg);
  if (!(h >= 60 && h <= 250 && w >= 8 && w <= 300)) return null;
  const act: Activity = ACTIVITIES.includes(p.activity_level as Activity) ? p.activity_level as Activity : "low";
  const hM = h / 100;
  const weight = age >= 19 ? Math.min(ADULT_BMI.max * hM * hM, Math.max(ADULT_BMI.min * hM * hM, w)) : w;
  // 3~5세는 기준에서도 남녀를 나누지 않고 평균을 씀
  const eer = age <= 5
    ? (eerFormula("M", age, weight, hM, act) + eerFormula("F", age, weight, hM, act)) / 2
    : eerFormula(p.sex, age, weight, hM, act);
  return Math.min(tableEer * EER_RATIO.max, Math.max(tableEer * EER_RATIO.min, eer));
}

export type MealTargets = {
  age: number;
  share: number;
  energy: number;
  /** body = 키·몸무게·활동량으로 계산, standard = 성별·나이 기준표 값 */
  energyBasis: "body" | "standard";
  activity: Activity | null;
  /** 최소한 채워야 하는 양 (RNI 또는 AI) */
  min: Partial<Record<NutrientKey, number>>;
  /** 넘으면 안 되는 양 (UL, 나트륨은 CDRR) */
  max: Partial<Record<NutrientKey, number>>;
};

export function mealTargets(db: Db, profile: Profile, share = DEFAULT_MEAL_SHARE, now = new Date()): MealTargets | null {
  const age = now.getFullYear() - profile.birth_year;
  const rows = db.targets.filter((t) => t.sex === profile.sex && age >= t.age_min && age <= t.age_max);
  const energyRow = rows.find((r) => r.nutrient === "energy_kcal" && r.kind === "EER");
  if (!energyRow) return null;
  const min: MealTargets["min"] = {};
  const max: MealTargets["max"] = {};
  for (const r of rows) {
    const key = r.nutrient as NutrientKey;
    if (r.kind === "RNI" || (r.kind === "AI" && min[key] === undefined)) {
      if (key !== "sodium_mg") min[key] = r.value * share; // 나트륨은 "충분히 먹기"보다 "줄이기"가 목적
    }
    if (r.kind === "UL" || r.kind === "CDRR") max[key] = r.value * share;
  }
  const personal = personalEer(profile, age, energyRow.value);
  return {
    age, share,
    energy: (personal ?? energyRow.value) * share,
    energyBasis: personal ? "body" : "standard",
    activity: personal ? (ACTIVITIES.includes(profile.activity_level as Activity) ? profile.activity_level as Activity : "low") : null,
    min, max,
  };
}

// ───────────────────── 3) 합계와 평가 ─────────────────────

export type Line = Ingredient & { matched: { code: string; name: string } | null; method: Match["method"]; confident: boolean; seasoning: boolean };

const SEASONING_CATEGORIES = new Set(["조미료류", "유지류", "당류"]);
export const isSeasoning = (it: Item | null, grams: number) =>
  !!it && (SEASONING_CATEGORIES.has(it.category ?? "") || (it.rep_name === "참깨" && grams <= 15));

export function resolveLines(matcher: Matcher, menu: Menu): { lines: Line[]; items: (Item | null)[] } {
  const lines: Line[] = [];
  const items: (Item | null)[] = [];
  for (const ing of menu.ingredients) {
    const m = matcher.match(ing.name);
    items.push(m.item);
    lines.push({
      name: ing.name, grams: ing.grams,
      matched: m.item ? { code: m.item.code, name: m.item.name } : null,
      method: m.method, confident: m.confident, seasoning: isSeasoning(m.item, ing.grams),
    });
  }
  return { lines, items };
}

export type Totals = { amount: Record<NutrientKey, number>; /** 이 영양소 값을 아는 재료가 무게 기준 몇 %인지 */ coverage: Record<NutrientKey, number> };

export function totals(lines: Line[], items: (Item | null)[]): Totals {
  const amount = {} as Record<NutrientKey, number>;
  const coverage = {} as Record<NutrientKey, number>;
  const counted = lines.reduce((s, l, i) => s + (l.method === "skip" ? 0 : l.grams), 0) || 1;
  for (const { key } of NUTRIENTS) {
    let sum = 0, known = 0;
    lines.forEach((l, i) => {
      const raw = items[i]?.[key];
      const v = raw === null || raw === undefined ? NaN : Number(raw); // 숫자가 문자열로 와도 계산되게
      if (Number.isFinite(v)) {
        sum += (l.grams / 100) * v;
        known += l.grams;
      }
    });
    amount[key] = sum;
    coverage[key] = known / counted;
  }
  return { amount, coverage };
}

export type NutrientRow = {
  key: NutrientKey; label: string; unit: string;
  amount: number;
  /** 화면에 보여 줄 목표 (최소 기준 또는 상한) */
  target: number | null;
  percent: number | null;
  status: "ok" | "low" | "high" | "unknown";
  note?: string;
};

export type Ratios = { carb: number; protein: number; fat: number; satFat: number; sugar: number };

const r1 = (n: number) => Math.round(n * 10) / 10;

export function evaluate(t: Totals, mt: MealTargets): { rows: NutrientRow[]; ratios: Ratios } {
  const a = t.amount;
  const kcal = a.energy_kcal || 0;
  const ratios: Ratios = {
    carb: kcal ? (a.carb_g * 4) / kcal : 0,
    protein: kcal ? (a.protein_g * 4) / kcal : 0,
    fat: kcal ? (a.fat_g * 9) / kcal : 0,
    satFat: kcal ? (a.sat_fat_g * 9) / kcal : 0,
    sugar: kcal ? (a.sugar_g * 4) / kcal : 0,
  };
  // 칼로리가 목표의 절반도 안 되면 "칼로리의 몇 %" 비율은 의미가 없음 (상추 3g에서 당류 23% 같은 숫자)
  const ratioMeaningful = kcal >= mt.energy * 0.5;
  const rows: NutrientRow[] = [];
  for (const { key, label, unit } of NUTRIENTS) {
    const amount = a[key];
    const row: NutrientRow = { key, label, unit, amount: r1(amount), target: null, percent: null, status: "ok" };
    const lowCoverage = t.coverage[key] < 0.7;

    if (key === "energy_kcal") {
      row.target = r1(mt.energy);
      row.percent = Math.round((amount / mt.energy) * 100);
      row.status = row.percent < 85 ? "low" : row.percent > 115 ? "high" : "ok";
    } else if (key === "fat_g" || key === "sat_fat_g" || key === "sugar_g") {
      // 에너지 비율 기준: 목표 칼로리 × 비율 ÷ 9 (또는 4)
      const ratio = key === "fat_g" ? ENERGY_RATIO.fat.max : key === "sat_fat_g" ? ENERGY_RATIO.satFatMax(mt.age) : ENERGY_RATIO.sugarMax;
      const perG = key === "sugar_g" ? 4 : 9;
      row.target = r1((mt.energy * ratio) / perG);
      row.percent = Math.round((amount / row.target) * 100);
      const actual = key === "fat_g" ? ratios.fat : key === "sat_fat_g" ? ratios.satFat : ratios.sugar;
      if (ratioMeaningful) {
        row.status = actual > ratio ? "high" : key === "fat_g" && actual < ENERGY_RATIO.fat.min ? "low" : "ok";
        row.note = `칼로리의 ${Math.round(actual * 100)}% (기준 ${key === "fat_g" ? "15~30%" : `${Math.round(ratio * 100)}% 이하`})`;
      } else {
        row.status = "ok";
      }
    } else {
      const max = mt.max[key];
      const min = mt.min[key];
      if (min !== undefined) {
        row.target = r1(min);
        row.percent = Math.round((amount / min) * 100);
        row.status = row.percent < 70 ? "low" : "ok";
      } else if (max !== undefined) {
        row.target = r1(max);
        row.percent = Math.round((amount / max) * 100);
      }
      if (max !== undefined && amount > max) row.status = "high";
      if (key === "sodium_mg" && max !== undefined) row.note = `한 끼 ${Math.round(max)}mg 이하 권장`;
      if (ratioMeaningful && key === "carb_g") row.note = `칼로리의 ${Math.round(ratios.carb * 100)}% (기준 50~65%)`;
      if (ratioMeaningful && key === "protein_g") row.note = `칼로리의 ${Math.round(ratios.protein * 100)}% (기준 10~20%)`;
    }
    if (lowCoverage && row.status === "low") {
      row.status = "unknown";
      row.note = "성분표에 값이 없는 재료가 많아서 판단 어려움";
    }
    rows.push(row);
  }
  return { rows, ratios };
}

// ───────────────────── 4) 말이 되는 메뉴인지 + 그램 조정 ─────────────────────

export const SANITY = {
  minTotalGrams: 150, // 한 끼 전체가 이보다 적으면 이상함 (어린이 포함)
  maxTotalGrams: 1500,
  minMainGrams: 40, // 주재료(양념 제외) 중 가장 많은 것이 이보다 적으면 이상함
  maxIngredientGrams: 600,
  /** 칼로리가 목표의 40% 미만이거나 250% 초과면 그램 조정으로 해결하지 않고 LLM에게 다시 요청 */
  minEnergyShare: 0.4,
  maxEnergyShare: 2.5,
  /** 한 번에 늘리거나 줄이는 비율 한도 (상추 3g을 100배로 늘리는 일은 없음) */
  minScale: 0.6,
  maxScale: 1.4,
  /** 밥·곡류는 늘려도 이 칼로리를 넘지 않음 (지은 밥 250g ≈ 380kcal).
   *  그램이 아니라 칼로리로 정해야 "쌀 100g"(생쌀)과 "밥 210g"(지은 밥)을 똑같이 막을 수 있음 */
  maxGrainKcal: 380,
  maxUnmatchedShare: 0.3,
};

export type Issue = { code: string; message: string; /** LLM에게 다시 요청해야 하는지 */ revise: boolean };

export function sanityIssues(lines: Line[], t: Totals, mt: MealTargets): Issue[] {
  const issues: Issue[] = [];
  const counted = lines.filter((l) => l.method !== "skip");
  const total = counted.reduce((s, l) => s + l.grams, 0);
  const main = counted.filter((l) => !l.seasoning);
  const biggestMain = Math.max(0, ...main.map((l) => l.grams));
  const unmatched = counted.filter((l) => !l.matched).reduce((s, l) => s + l.grams, 0);

  // 최소량은 끼니 비율에 맞춰 줄임 (간식 0.1 → 한 끼의 30%: 총 45g, 주재료 12g)
  const sizeFactor = Math.min(1, mt.share / DEFAULT_MEAL_SHARE);
  const minTotal = Math.round(SANITY.minTotalGrams * sizeFactor);
  const minMain = Math.round(SANITY.minMainGrams * sizeFactor);
  const word = mt.share < 0.2 ? "간식" : "한 끼";
  if (total < minTotal) issues.push({ code: "too_small", message: `${word} 양이 너무 적어요 (총 ${Math.round(total)}g).`, revise: true });
  if (total > SANITY.maxTotalGrams) issues.push({ code: "too_large", message: `${word} 양이 너무 많아요 (총 ${Math.round(total)}g).`, revise: true });
  if (biggestMain < minMain) issues.push({ code: "no_main", message: "주재료가 거의 없어요.", revise: true });
  const share = mt.energy ? t.amount.energy_kcal / mt.energy : 0;
  if (share < SANITY.minEnergyShare) issues.push({ code: "energy_far_low", message: `칼로리가 목표의 ${Math.round(share * 100)}%밖에 안 돼요.`, revise: true });
  if (share > SANITY.maxEnergyShare) issues.push({ code: "energy_far_high", message: `칼로리가 목표의 ${Math.round(share * 100)}%예요.`, revise: true });
  if (total > 0 && unmatched / total > SANITY.maxUnmatchedShare) {
    issues.push({ code: "unmatched", message: "성분표에서 찾지 못한 재료가 많아 계산이 부정확할 수 있어요.", revise: false });
  }
  return issues;
}

const roundGrams = (g: number) => (g >= 30 ? Math.round(g / 5) * 5 : Math.max(1, Math.round(g)));

/** 칼로리를 목표에 맞추도록 주재료만 같은 비율로 늘리거나 줄임 (양념은 그대로) */
export function scaleToEnergy(lines: Line[], items: (Item | null)[], mt: MealTargets): { lines: Line[]; scale: number } {
  let seasoningKcal = 0, mainKcal = 0;
  lines.forEach((l, i) => {
    const kcal = ((items[i]?.energy_kcal ?? 0) * l.grams) / 100;
    if (l.seasoning || l.method === "skip") seasoningKcal += kcal;
    else mainKcal += kcal;
  });
  if (mainKcal <= 0) return { lines, scale: 1 };
  let scale = (mt.energy - seasoningKcal) / mainKcal;
  scale = Math.min(SANITY.maxScale, Math.max(SANITY.minScale, scale));
  if (Math.abs(1 - scale) < 0.08) return { lines, scale: 1 }; // 거의 맞으면 그대로
  return {
    scale,
    lines: lines.map((l, i) => {
      if (l.seasoning || l.method === "skip") return l;
      const kcalPer100 = items[i]?.energy_kcal ?? 0;
      const isGrain = items[i]?.category === "곡류 및 그 제품" && kcalPer100 > 0;
      // 원래 더 많았으면 줄이는 건 허용
      const cap = isGrain ? Math.max(l.grams, roundGrams((SANITY.maxGrainKcal / kcalPer100) * 100)) : SANITY.maxIngredientGrams;
      return { ...l, grams: Math.min(cap, roundGrams(l.grams * scale)) };
    }),
  };
}

// ───────────────────── 5) 전체 분석 + LLM에게 줄 문장 ─────────────────────

export type Analysis = {
  menu: Menu;
  lines: (Line & { originalGrams: number })[];
  scale: number;
  nutrients: NutrientRow[];
  ratios: Ratios;
  issues: Issue[];
  needsRevise: boolean;
  /** LLM revise 요청에 그대로 넣을 문장 (needsRevise일 때) */
  feedback: string | null;
  /** 0~100. 높을수록 목표에 잘 맞음 (메뉴 순서 정하기용) */
  score: number;
  unmatched: string[];
};

/** 다시 요청할 만큼 중요한 영양 문제 (미량 영양소 부족은 4단계 "재료 추천"에서 다룸) */
const KEY_PROBLEMS: { key: NutrientKey; status: "low" | "high"; ask: string }[] = [
  { key: "energy_kcal", status: "low", ask: "1인분 양을 늘리거나 재료를 추가해 주세요" },
  { key: "energy_kcal", status: "high", ask: "1인분 양을 줄여 주세요" },
  { key: "protein_g", status: "low", ask: "두부, 달걀, 생선, 고기 같은 단백질 재료를 넣어 주세요" },
  { key: "sodium_mg", status: "high", ask: "간장, 소금, 된장 같은 짠 양념을 줄여 주세요" },
  { key: "sat_fat_g", status: "high", ask: "기름진 고기나 버터를 줄여 주세요" },
  { key: "sugar_g", status: "high", ask: "설탕이나 단 재료를 줄여 주세요" },
  { key: "fat_g", status: "high", ask: "기름 양을 줄여 주세요" },
];

export function analyze(menu: Menu, matcher: Matcher, mt: MealTargets): Analysis {
  const { lines: raw, items } = resolveLines(matcher, menu);
  const before = totals(raw, items);
  const issues = sanityIssues(raw, before, mt);
  const blocking = issues.some((i) => i.revise);

  // 말이 안 되는 메뉴는 그램 조정 없이 그대로 두고 LLM에게 다시 요청
  const { lines, scale } = blocking ? { lines: raw, scale: 1 } : scaleToEnergy(raw, items, mt);
  const after = totals(lines, items);
  const { rows, ratios } = evaluate(after, mt);

  const problems = KEY_PROBLEMS.filter((p) => rows.find((r) => r.key === p.key)?.status === p.status);
  const needsRevise = blocking || problems.length > 0;

  // 양 자체가 문제면 칼로리 숫자는 이미 sanity 문구에 있으니 빼고, 나머지 영양 문제는 최대 3개만
  const shownProblems = problems
    .filter((p) => !(blocking && p.key === "energy_kcal"))
    .slice(0, 3);
  const facts = [
    ...issues.filter((i) => i.revise).map((i) => i.message.replace(/\.$/, "")),
    ...shownProblems.map((p) => {
      const r = rows.find((x) => x.key === p.key)!;
      const word = p.status === "low" ? "부족" : "많음";
      return `${r.label} ${r.amount}${r.unit}로 한 끼 기준 ${r.target}${r.unit}의 ${r.percent}%라서 ${word}`;
    }),
  ];
  const asks = [...new Set([
    ...(issues.some((i) => ["too_small", "no_main", "energy_far_low"].includes(i.code)) ? ["주재료를 충분히 넣은 제대로 된 1인분 한 끼로 만들어 주세요"] : []),
    ...(issues.some((i) => ["too_large", "energy_far_high"].includes(i.code)) ? ["1인분 양으로 줄여 주세요"] : []),
    ...shownProblems.map((p) => p.ask),
  ])];
  const feedback = needsRevise ? `계산 결과: ${facts.join(" / ")}.\n요청: ${asks.join(". ")}.` : null;

  // 점수: 에너지가 목표에서 벗어난 정도 + 문제 개수
  const energyPct = rows[0].percent ?? 0;
  let score = 100 - Math.min(40, Math.abs(100 - energyPct) * 0.8);
  score -= problems.length * 10 + issues.filter((i) => i.revise).length * 25;
  score -= rows.filter((r) => r.status === "low").length * 2;

  return {
    menu,
    lines: lines.map((l, i) => ({ ...l, originalGrams: raw[i].grams })),
    scale: r1(scale * 100) / 100,
    nutrients: rows,
    ratios,
    issues,
    needsRevise,
    feedback,
    score: Math.max(0, Math.round(score)),
    unmatched: lines.filter((l) => l.method === "none").map((l) => l.name),
  };
}
