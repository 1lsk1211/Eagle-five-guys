// 제철밥상 영양 식단 추천 — 앱은 이 함수 하나만 부르면 됨
//
//  ① meal-plan 함수로 LLM 메뉴 받기 (재료 + 그램)
//  ② 성분표로 영양 계산 → 내 성별·나이 한 끼 목표(하루 ÷ 3)와 비교
//  ③ 말이 안 되는 메뉴는 걸러 내고, 칼로리에 맞춰 주재료 그램 조정
//  ④ 그래도 안 맞으면 LLM에게 "단백질 부족, 나트륨 많음..." 알려 주고 한 번 고쳐 받기
//  ⑤ 목표에 잘 맞는 순서로 돌려주기 + 부족한 영양소를 채울 이번 달 제철 재료 추천 (suggest.ts)
//  ⑥ 👍/👎 기록으로 재료 취향을 계산해서 ①·⑤와 메뉴 순서에 반영 (prefs.ts)
//
// 배포:  npx supabase functions deploy meal-recommend --no-verify-jwt   (index.ts, handler.ts, nutrition.ts, data.ts, suggest.ts, prefs.ts)
//
// 요청 A) 추천:     { month, foods: string[], pantry?: [{name, grams}], count?: 1~3, profile?, meal_share? }
//   meal_share = 하루 중 이 끼니 비율 0.1~0.5 (기본 1/3). 0.2 미만이면 간식으로 추천
// 요청 B) 계산만:   { menus: Menu[], month?, profile?, meal_share? }   (사용자가 그램을 직접 고쳤을 때 등. month 생략 시 이번 달)
//   profile = { sex: "M"|"F", birth_year, height_cm?, weight_kg?, activity_level? }  — 안 보내면 로그인한 사용자의 user_body를 씀
//   키·몸무게가 있으면 칼로리 목표를 체격·활동량에 맞춰 계산 (targets.energy_basis = "body")
//   preferences? = { likes: string[], dislikes: string[] }  — 앱이 폰의 👍/👎 취향 모델(taste_model.dart)에서 뽑아 보냄 (각 6개까지).
//                  안 보내면 로그인한 사용자의 meal_feedback 기록으로 서버가 계산 (prefs.ts)
// 응답: { profile, meal_share, targets, preferences, month, menus: Result[] }  /  실패 시 { error: 코드 }

import {
  ACTIVITIES, type Activity, analyze, type Analysis, type Db, Matcher, mealTargets, type Menu, type MealTargets, type Profile,
} from "./nutrition.ts";
import { keysFrom, loadDb, loadMyFeedback, loadMyProfile, loadSeasonal } from "./data.ts";
import { type Candidate, suggest, type Suggestion } from "./suggest.ts";
import {
  forMealPlan, learnPreferences, menuPreference, parseInputPrefs, preferenceBonus, prefKey, type Preferences,
} from "./prefs.ts";

const TOTAL_BUDGET_MS = 130_000; // Supabase 무료 플랜 함수 한도 150초 안쪽
const MEAL_PLAN_TIMEOUT_MS = 70_000;
const MIN_TIME_FOR_REVISE_MS = 25_000;
const SNACK_SHARE = 0.2; // meal_share가 이보다 작으면 간식

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json; charset=utf-8" } });
}

function parseProfile(v: unknown): Profile | null {
  const p = v as { sex?: unknown; birth_year?: unknown; height_cm?: unknown; weight_kg?: unknown; activity_level?: unknown } | null;
  const year = Number(p?.birth_year);
  if (!((p?.sex === "M" || p?.sex === "F") && Number.isInteger(year))) return null;
  const num = (x: unknown) => (x === undefined || x === null || x === "" ? null : Number(x));
  return {
    sex: p.sex, birth_year: year,
    height_cm: num(p.height_cm), weight_kg: num(p.weight_kg),
    activity_level: ACTIVITIES.includes(p.activity_level as Activity) ? p.activity_level as Activity : null,
  };
}

function parseMenus(v: unknown): Menu[] {
  if (!Array.isArray(v)) return [];
  return v.slice(0, 5).map((m) => ({
    name: String(m?.name ?? "").slice(0, 40),
    description: typeof m?.description === "string" ? m.description.slice(0, 120) : "",
    steps: Array.isArray(m?.steps) ? m.steps.filter((s: unknown) => typeof s === "string").slice(0, 10) : [],
    ingredients: (Array.isArray(m?.ingredients) ? m.ingredients : [])
      .map((i: { name?: unknown; grams?: unknown }) => ({ name: String(i?.name ?? "").trim().slice(0, 30), grams: Number(i?.grams) }))
      .filter((i: { name: string; grams: number }) => i.name && Number.isFinite(i.grams) && i.grams > 0 && i.grams <= 1000)
      .slice(0, 15),
  })).filter((m) => m.name && m.ingredients.length > 0);
}

/** meal-plan 함수 부르기 (같은 프로젝트 안) */
async function callMealPlan(req: Request, body: unknown, timeoutMs: number): Promise<{ menus?: Menu[]; error?: string; status: number }> {
  const url = `${Deno.env.get("SUPABASE_URL")}/functions/v1/meal-plan`;
  const headers: Record<string, string> = { "Content-Type": "application/json" };
  const apikey = req.headers.get("apikey");
  if (apikey) headers.apikey = apikey;
  const auth = req.headers.get("Authorization");
  if (auth) headers.Authorization = auth;
  try {
    const res = await fetch(url, { method: "POST", headers, body: JSON.stringify(body), signal: AbortSignal.timeout(timeoutMs) });
    const data = await res.json().catch(() => ({}));
    return { menus: parseMenus(data?.menus), error: data?.error, status: res.status };
  } catch (error) {
    const timedOut = error instanceof DOMException && error.name === "TimeoutError";
    return { error: timedOut ? "timeout" : "upstream_unreachable", status: timedOut ? 504 : 502 };
  }
}

/** 이번 달 (한국 시간 기준) */
const thisMonthKst = () => new Date(Date.now() + 9 * 3600_000).getUTCMonth() + 1;

/** 메뉴 여러 개에 차례로 추천 (앞 메뉴에서 추천한 재료는 뒤 메뉴에서 덜 고르게) */
function suggestionsForAll(
  list: Analysis[], candidates: Candidate[], mt: MealTargets, prefs: Preferences, matcher: Matcher,
): Suggestion[][] {
  const used = new Set<string>();
  const taste = prefs.likes.length || prefs.dislikes.length
    ? {
      likes: new Set(prefs.likes.map((x) => x.name)),
      dislikes: new Set(prefs.dislikes.map((x) => x.name)),
      keyOf: (c: Candidate) => prefKey(matcher, c.name),
    }
    : undefined;
  return list.map((a) => {
    if (!candidates.length || a.issues.some((i) => i.revise)) return []; // 양 자체가 이상한 메뉴엔 곁들이기 추천 안 함
    const menuCodes = new Set(a.lines.map((l) => l.matched?.code).filter((c): c is string => !!c));
    const s = suggest(a.nutrients, candidates, menuCodes, mt, used, taste);
    s.forEach((x) => used.add(x.name));
    return s;
  });
}

/** 앱에 돌려줄 모양 */
type Pref = { likes: string[]; dislikes: string[] };

function toResult(a: Analysis, revised: boolean, suggestions: Suggestion[], preference: Pref) {
  return {
    name: a.menu.name,
    description: a.menu.description ?? "",
    steps: a.menu.steps ?? [],
    revised,
    score: a.score,
    /** 5단계: 이 메뉴에 들어 있는 좋아하는/싫어하는 재료 */
    preference,
    ok: !a.needsRevise,
    scale: a.scale,
    ingredients: a.lines.map((l) => ({
      name: l.name,
      grams: l.grams,
      original_grams: l.originalGrams,
      matched: l.matched,
      match_method: l.method,
      estimated: !l.confident && l.method !== "skip",
      seasoning: l.seasoning,
    })),
    nutrients: a.nutrients,
    ratios: Object.fromEntries(Object.entries(a.ratios).map(([k, v]) => [k, Math.round(v * 100)])),
    issues: a.issues.map((i) => i.message),
    unmatched: a.unmatched,
    feedback: a.feedback,
    /** 4단계: 부족한 영양소를 채울 제철 재료 (최대 3개, 없으면 빈 배열) */
    suggestions,
  };
}

const round1 = (o: Record<string, number | undefined>) =>
  Object.fromEntries(Object.entries(o).map(([k, v]) => [k, Math.round((v ?? 0) * 10) / 10]));

function targetsSummary(mt: MealTargets) {
  return {
    age: mt.age,
    energy_kcal: Math.round(mt.energy),
    /** "body" = 키·몸무게·활동량으로 계산, "standard" = 성별·나이 기준표 값 */
    energy_basis: mt.energyBasis,
    activity_level: mt.activity,
    min: round1(mt.min),
    max: round1(mt.max),
  };
}

const prefSummary = (p: Preferences) => ({
  likes: p.likes, dislikes: p.dislikes, liked_menus: p.likedMenus, disliked_menus: p.dislikedMenus, feedback_count: p.count,
});

export async function handle(
  req: Request, deps = { loadDb, loadMyProfile, callMealPlan, loadSeasonal, loadMyFeedback },
): Promise<Response> {
  const started = Date.now();
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  let input: Record<string, unknown>;
  try {
    input = await req.json();
  } catch {
    return json({ error: "bad_request" }, 400);
  }

  const keys = keysFrom(req);
  if (!keys) return json({ error: "not_configured" }, 500);

  let db: Db;
  try {
    db = await deps.loadDb(keys);
  } catch (error) {
    console.error("loadDb", error);
    return json({ error: "db_unavailable" }, 502);
  }

  const profile = parseProfile(input.profile) ?? (await deps.loadMyProfile(keys));
  if (!profile) return json({ error: "profile_required" }, 400); // 앱: 신체 정보 입력 화면으로

  // 끼니 비율: 0.1(간식) ~ 0.5. 0.2 미만이면 간식으로 보고 meal-plan에 간식을 달라고 함
  const share = Math.min(0.5, Math.max(0.1, Number(input.meal_share) || 1 / 3));
  const mealType = share < SNACK_SHARE ? "snack" : "meal";
  const mt = mealTargets(db, profile, share);
  if (!mt) return json({ error: "no_targets_for_age" }, 400);

  const matcher = new Matcher(db);
  // 5단계: 재료 취향. 앱이 보낸 preferences가 먼저, 없으면 로그인한 사용자의 👍/👎 기록으로 계산
  const prefs = parseInputPrefs(input.preferences, matcher) ?? learnPreferences(await deps.loadMyFeedback(keys), matcher);
  const prefOf = (a: Analysis) => menuPreference(a.lines.map((l) => l.name), prefs, matcher);
  const mealPlanPrefs = prefs.likes.length || prefs.dislikes.length || prefs.dislikedMenus.length ? forMealPlan(prefs) : undefined;
  const base = {
    profile, meal_share: Math.round(share * 100) / 100, targets: targetsSummary(mt), preferences: prefSummary(prefs),
  };

  // 계산만 할 때는 month를 안 보내도 됨 (이번 달 제철로 추천)
  const month = input.month === undefined && Array.isArray(input.menus) ? thisMonthKst() : Number(input.month);
  if (!Number.isInteger(month) || month < 1 || month > 12) return json({ error: "bad_request" }, 400);
  const seasonal = deps.loadSeasonal(keys, db, month).catch((error) => {
    console.error("loadSeasonal", error); // 추천을 못 해도 나머지 결과는 돌려줌
    return [] as Candidate[];
  });

  // B) 계산만
  if (Array.isArray(input.menus)) {
    const menus = parseMenus(input.menus);
    if (!menus.length) return json({ error: "bad_request" }, 400);
    const analyses = menus.map((m) => analyze(m, matcher, mt));
    const sugg = suggestionsForAll(analyses, await seasonal, mt, prefs, matcher);
    return json({ ...base, month, menus: analyses.map((a, i) => toResult(a, false, sugg[i], prefOf(a))) });
  }

  // A) 추천
  const foods = Array.isArray(input.foods) ? input.foods : [];
  const proposed = await deps.callMealPlan(
    req,
    {
      month, foods, pantry: input.pantry, count: input.count, preferences: mealPlanPrefs,
      meal_type: mealType, target_kcal: Math.round(mt.energy),
    },
    MEAL_PLAN_TIMEOUT_MS,
  );
  if (!proposed.menus?.length) return json({ error: proposed.error ?? "no_menus" }, proposed.status >= 400 ? proposed.status : 502);

  let results = proposed.menus.map((m) => ({ analysis: analyze(m, matcher, mt), revised: false }));

  // 안 맞는 메뉴는 시간이 남아 있으면 LLM에게 한 번씩 고쳐 받기 (동시에)
  const remaining = TOTAL_BUDGET_MS - (Date.now() - started);
  const toRevise = results.filter((r) => r.analysis.needsRevise && r.analysis.feedback);
  if (toRevise.length && remaining > MIN_TIME_FOR_REVISE_MS) {
    const timeout = Math.min(MEAL_PLAN_TIMEOUT_MS, remaining - 5_000);
    const revisedList = await Promise.all(toRevise.map((r) =>
      deps.callMealPlan(
        req,
        {
          month, foods, pantry: input.pantry, preferences: mealPlanPrefs, meal_type: mealType, target_kcal: Math.round(mt.energy),
          revise: { menu: r.analysis.menu, feedback: r.analysis.feedback },
        },
        timeout,
      )
    ));
    results = results.map((r) => {
      const i = toRevise.indexOf(r);
      const menu = i >= 0 ? revisedList[i].menus?.[0] : undefined;
      if (!menu) return r;
      const again = analyze(menu, matcher, mt);
      // 고친 게 더 나을 때만 바꿈
      return again.score >= r.analysis.score ? { analysis: again, revised: true } : r;
    });
  }

  // 순서: 영양 점수 + 취향 점수 (싫어하는 재료가 든 메뉴는 뒤로)
  const ranked = results
    .map((r) => ({ ...r, pref: prefOf(r.analysis) }))
    .sort((a, b) => (b.analysis.score + preferenceBonus(b.pref)) - (a.analysis.score + preferenceBonus(a.pref)));
  const candidates = await seasonal;
  const sugg = suggestionsForAll(ranked.map((r) => r.analysis), candidates, mt, prefs, matcher);
  console.log(
    `meal-recommend ${ranked.length} menus (${mealType}), revised ${toRevise.length}, seasonal ${candidates.length}, ` +
      `feedback ${prefs.count} (like ${prefs.likes.length}/dislike ${prefs.dislikes.length}), ${Date.now() - started}ms`,
  );
  return json({ ...base, month, menus: ranked.map((r, i) => toResult(r.analysis, r.revised, sugg[i], r.pref)) });
}


