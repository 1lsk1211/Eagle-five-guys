// Supabase에서 영양 데이터와 내 신체 정보를 불러오기 (REST API, 라이브러리 없이)
import type { Db, Item, Profile, Target } from "./nutrition.ts";
import type { Candidate } from "./suggest.ts";
import type { FeedbackRow } from "./prefs.ts";

const NUTRIENT_COLS =
  "energy_kcal,carb_g,protein_g,fat_g,sat_fat_g,sugar_g,fiber_g,sodium_mg,potassium_mg,calcium_mg,iron_mg,vit_a_ug_rae,thiamin_mg,riboflavin_mg,vit_c_mg";

export type Keys = { url: string; apikey: string; auth: string };

/** 함수를 부른 요청의 키를 그대로 씀 → 내 신체 정보는 RLS 때문에 "본인 것"만 읽힘 */
export function keysFrom(req: Request): Keys | null {
  const url = Deno.env.get("SUPABASE_URL");
  const apikey = req.headers.get("apikey") ?? Deno.env.get("SUPABASE_ANON_KEY") ?? "";
  const auth = req.headers.get("Authorization") ?? (apikey ? `Bearer ${apikey}` : "");
  if (!url || !apikey) return null;
  return { url, apikey, auth };
}

async function getAll<T>(keys: Keys, path: string, auth = `Bearer ${keys.apikey}`): Promise<T[]> {
  const rows: T[] = [];
  const size = 1000;
  for (let start = 0; ; start += size) {
    const res = await fetch(`${keys.url}/rest/v1/${path}`, {
      headers: { apikey: keys.apikey, Authorization: auth, "Range-Unit": "items", Range: `${start}-${start + size - 1}` },
      signal: AbortSignal.timeout(15_000),
    });
    if (!res.ok) throw new Error(`load ${path.split("?")[0]} ${res.status}`);
    const page = (await res.json()) as T[];
    rows.push(...page);
    if (page.length < size) return rows;
  }
}

// 함수가 켜져 있는 동안 재사용 (매 요청마다 3천여 개를 다시 받지 않음). 10분마다 새로고침
let cache: { db: Db; at: number } | null = null;
const CACHE_MS = 10 * 60_000;

export async function loadDb(keys: Keys): Promise<Db> {
  if (cache && Date.now() - cache.at < CACHE_MS) return cache.db;
  const [items, aliases, groups, groupLinks, targets, foods] = await Promise.all([
    getAll<Item>(keys, `nutrition_items?select=code,name,rep_name,category,${NUTRIENT_COLS}&order=code`),
    getAll<{ alias: string; code: string }>(keys, "ingredient_aliases?select=alias,code"),
    getAll<{ id: number; name: string }>(keys, "food_groups?select=id,name"),
    getAll<{ group_id: number; code: string }>(keys, "food_group_nutrition?select=group_id,code"),
    getAll<Target>(keys, "nutrient_targets?select=sex,age_min,age_max,nutrient,kind,value"),
    getAll<{ id: number; group_id: number | null }>(keys, "foods?select=id,group_id&is_visible=is.true"),
  ]);
  const db = { items, aliases, groups, groupLinks, targets, foods };
  cache = { db, at: Date.now() };
  return db;
}

// 달별 제철 후보도 10분 동안 재사용
const seasonCache = new Map<number, { list: Candidate[]; at: number }>();

/** 이번 달 제철 음식 → 성분표 항목 (같은 항목은 하나로, 한 곳이라도 최성수기면 peak) */
export async function loadSeasonal(keys: Keys, db: Db, month: number): Promise<Candidate[]> {
  const hit = seasonCache.get(month);
  if (hit && Date.now() - hit.at < CACHE_MS) return hit.list;
  const seasons = await getAll<{ food_id: number; is_peak: boolean }>(keys, `food_seasons?select=food_id,is_peak&month=eq.${month}`);
  const list = seasonalCandidates(db, seasons);
  seasonCache.set(month, { list, at: Date.now() });
  return list;
}

export function seasonalCandidates(db: Db, seasons: { food_id: number; is_peak: boolean }[]): Candidate[] {
  const groupOfFood = new Map((db.foods ?? []).map((f) => [f.id, f.group_id]));
  const codeOfGroup = new Map(db.groupLinks.map((l) => [l.group_id, l.code]));
  const nameOfGroup = new Map(db.groups.map((g) => [g.id, g.name]));
  const itemOf = new Map(db.items.map((i) => [i.code, i]));
  const byCode = new Map<string, Candidate>();
  for (const s of seasons) {
    const g = groupOfFood.get(s.food_id);
    if (g == null) continue;
    const code = codeOfGroup.get(g);
    const item = code ? itemOf.get(code) : undefined;
    if (!item) continue;
    const prev = byCode.get(item.code);
    if (prev) prev.peak ||= s.is_peak;
    else byCode.set(item.code, { name: nameOfGroup.get(g) ?? item.name, peak: s.is_peak, item });
  }
  return [...byCode.values()];
}

/** 로그인한 사용자의 👍/👎 기록 (최근 200개). 로그인 안 했거나 실패하면 빈 배열 */
export async function loadMyFeedback(keys: Keys): Promise<FeedbackRow[]> {
  if (!keys.auth || keys.auth === `Bearer ${keys.apikey}`) return [];
  return await getAll<FeedbackRow>(
    keys, "meal_feedback?select=menu_name,ingredients,rating,created_at&order=created_at.desc&limit=200", keys.auth,
  ).catch((error) => {
    console.error("loadMyFeedback", error);
    return [];
  });
}

/** 로그인한 사용자의 user_body. 로그인 안 했거나 아직 입력 안 했으면 null */
export async function loadMyProfile(keys: Keys): Promise<Profile | null> {
  if (!keys.auth || keys.auth === `Bearer ${keys.apikey}`) return null; // 로그인 토큰이 아님
  const rows = await getAll<Profile>(keys, "user_body?select=sex,birth_year,height_cm,weight_kg,activity_level", keys.auth)
    .catch(() => []);
  return rows[0] ?? null;
}
