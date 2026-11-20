// 5단계: 👍/👎로 "직접 학습"하는 재료 취향
//
// 사용자가 메뉴에 남긴 평가(meal_feedback)를 재료 단위로 쪼개서 점수를 매김.
//   재료 점수 = Σ (👍 +1 / 👎 -1) × 최근 가중치   (30일 지나면 반으로)
//   점수 ≥ +1.5 → 좋아하는 재료,  ≤ -1.5 → 싫어하는 재료  (평가 한 번만으로는 안 정해짐: 메뉴의 다른 재료 탓일 수 있어서)
// 같은 재료의 다른 이름(두부 / 부침용 두부, 돼지고기 / 삼겹살)은 성분표 대표 이름으로 묶음.
// 양념(간장·소금·기름 등)은 취향 판단에서 뺌.
//
// 반영하는 곳:
//  - meal-plan(LLM)에게 "좋아함 / 싫어함 / 최근 싫어한 메뉴"를 알려 줌
//  - 메뉴 순위: 좋아하는 재료가 있으면 +, 싫어하는 재료가 있으면 크게 -
//  - 곁들임 제철 재료: 싫어하는 재료는 빼고, 좋아하는 재료는 먼저
import { isSeasoning, type Matcher } from "./nutrition.ts";

export type FeedbackRow = { menu_name: string; ingredients: unknown; rating: number; created_at: string };
export type PrefItem = { name: string; score: number };
export type Preferences = {
  likes: PrefItem[];
  dislikes: PrefItem[];
  likedMenus: string[];
  dislikedMenus: string[];
  /** 반영한 평가 개수 */
  count: number;
};

const HALF_LIFE_DAYS = 30;
const THRESHOLD = 1.5;
const MAX_ITEMS = 6;
const MAX_MENUS = 5;
const MAX_ROWS = 200;

export const emptyPrefs = (): Preferences => ({ likes: [], dislikes: [], likedMenus: [], dislikedMenus: [], count: 0 });

/** 취향을 묶는 기준 이름. 양념·물이면 null */
export function prefKey(matcher: Matcher, name: string): string | null {
  const m = matcher.match(name);
  if (m.method === "skip") return null;
  if (m.item) {
    if (isSeasoning(m.item, 0)) return null;
    return (m.item.rep_name ?? m.item.name.split(",")[0]).trim();
  }
  const raw = name.replace(/\(.*?\)/g, "").trim();
  return raw ? raw.slice(0, 20) : null;
}

const r2 = (n: number) => Math.round(n * 100) / 100;

export function learnPreferences(rows: FeedbackRow[], matcher: Matcher, now = new Date()): Preferences {
  const score = new Map<string, number>();
  const used = rows.filter((r) => r.rating === 1 || r.rating === -1).slice(0, MAX_ROWS);
  for (const r of used) {
    const days = Math.max(0, (now.getTime() - new Date(r.created_at).getTime()) / 86_400_000);
    const w = Math.pow(0.5, (Number.isFinite(days) ? days : 0) / HALF_LIFE_DAYS);
    const names = Array.isArray(r.ingredients) ? r.ingredients.filter((x): x is string => typeof x === "string") : [];
    const keys = new Set(names.map((n) => prefKey(matcher, n)).filter((k): k is string => !!k));
    for (const k of keys) score.set(k, (score.get(k) ?? 0) + r.rating * w);
  }
  const list = [...score].map(([name, s]) => ({ name, score: r2(s) }));
  const byRecent = (rating: number) =>
    [...new Set(used.filter((r) => r.rating === rating).map((r) => r.menu_name))].slice(0, MAX_MENUS);
  return {
    likes: list.filter((x) => x.score >= THRESHOLD).sort((a, b) => b.score - a.score).slice(0, MAX_ITEMS),
    dislikes: list.filter((x) => x.score <= -THRESHOLD).sort((a, b) => a.score - b.score).slice(0, MAX_ITEMS),
    likedMenus: byRecent(1),
    dislikedMenus: byRecent(-1),
    count: used.length,
  };
}

/** 앱이 보내는 { preferences: { likes: [...], dislikes: [...] } } (폰의 취향 모델에서 뽑은 재료 이름, 빼고 싶은 재료도 dislikes에 들어옴) */
export function parseInputPrefs(v: unknown, matcher: Matcher): Preferences | null {
  const p = v as { likes?: unknown; dislikes?: unknown } | null;
  if (!p || typeof p !== "object") return null;
  const names = (x: unknown) =>
    (Array.isArray(x) ? x : []).filter((s): s is string => typeof s === "string" && s.trim() !== "").slice(0, MAX_ITEMS);
  const toItems = (x: unknown, s: number) =>
    [...new Set(names(x).map((n) => prefKey(matcher, n) ?? n.trim().slice(0, 20)))].map((name) => ({ name, score: s }));
  return { ...emptyPrefs(), likes: toItems(p.likes, 1), dislikes: toItems(p.dislikes, -1) };
}

/** 메뉴에 들어 있는 좋아하는/싫어하는 재료 */
export function menuPreference(ingredientNames: string[], prefs: Preferences, matcher: Matcher) {
  const keys = new Set(ingredientNames.map((n) => prefKey(matcher, n)).filter((k): k is string => !!k));
  const likes = prefs.likes.filter((x) => keys.has(x.name)).map((x) => x.name);
  const dislikes = prefs.dislikes.filter((x) => keys.has(x.name)).map((x) => x.name);
  return { likes, dislikes };
}

/** 메뉴 순위에 더할 점수: 좋아하는 재료 하나당 +3 (최대 +6), 싫어하는 재료 하나당 -15 */
export const preferenceBonus = (m: { likes: string[]; dislikes: string[] }) =>
  Math.min(6, m.likes.length * 3) - m.dislikes.length * 15;

/** meal-plan에 넘길 모양 */
export const forMealPlan = (p: Preferences) => ({
  likes: p.likes.map((x) => x.name),
  dislikes: p.dislikes.map((x) => x.name),
  liked_menus: p.likedMenus,
  disliked_menus: p.dislikedMenus,
});
