// meal-recommend 테스트 (네트워크 없이 실행됨: DB·meal-plan 호출은 가짜로 대신함)
// 실행:  deno test --allow-env supabase/functions/meal-recommend/handler_test.ts
import { deepStrictEqual as eq, ok, strictEqual as same } from "node:assert/strict";
import { handle } from "./handler.ts";
import { analyze, Matcher, mealTargets, type Menu } from "./nutrition.ts";
import { learnPreferences, menuPreference } from "./prefs.ts";
import { suggest } from "./suggest.ts";
import { candidates, db } from "./test_fixture.ts";

const m = new Matcher(db);
const year = new Date().getFullYear();
const woman22 = { sex: "F" as const, birth_year: year - 22 };
const boy4 = { sex: "M" as const, birth_year: year - 4 };
const woman = mealTargets(db, woman22)!;
const kid = mealTargets(db, boy4)!;

const GOOD: Menu = {
  name: "두부된장국 정식", description: "", steps: ["끓인다"],
  ingredients: [
    { name: "밥", grams: 210 }, { name: "두부", grams: 100 }, { name: "된장", grams: 12 },
    { name: "배추", grams: 80 }, { name: "느타리버섯", grams: 40 }, { name: "달걀", grams: 50 },
  ],
};
const SIDE_ONLY: Menu = { name: "무나물볶음", ingredients: [{ name: "무", grams: 200 }, { name: "국간장", grams: 5 }, { name: "참기름", grams: 3 }] };
const FIXED: Menu = {
  name: "무나물볶음 정식",
  ingredients: [{ name: "밥", grams: 210 }, { name: "무", grams: 150 }, { name: "두부", grams: 120 }, { name: "국간장", grams: 5 }, { name: "참기름", grams: 3 }],
};
const pct = (a: ReturnType<typeof analyze>, key: string) => a.nutrients.find((r) => r.key === key)!.percent!;

// ───────────────────────── 1) 재료 이름 → 성분표 ─────────────────────────

Deno.test("재료 연결: 별명·손질 앞말·부위", () => {
  const code = (n: string) => m.match(n).item?.code ?? null;
  same(code("밥"), "A013000A039a");
  same(code("쌀밥"), "A013000A039a");
  same(code("계란"), "J0030000000a");
  same(code("다진마늘"), "F053000B060a");
  same(code("다진 마늘"), "F053000B060a");
  same(code("돼지고기 삼겹살"), "I014000F110a");
  same(code("돼지 앞다리살"), "I014000D210a");
  same(code("국간장"), "R0010030009a");
  same(m.match("국간장").confident, false); // 이름 일부로 찾은 건 "추정"
});

Deno.test("재료 연결: 김치는 생배추로 대신 계산하지 않음, 물은 계산에서 뺌", () => {
  same(m.match("배추김치").item, null);
  same(m.match("물").method, "skip");
});

// ───────────────────────── 2) 한 끼 목표 ─────────────────────────

Deno.test("목표: 성별·나이 기준표 (하루 ÷ 3)", () => {
  same(Math.round(woman.energy), 667);
  same(woman.energyBasis, "standard");
  same(Math.round(kid.energy), 467);
  same(mealTargets(db, { sex: "F", birth_year: year - 2 }), null); // 3세 미만은 기준 없음
});

Deno.test("목표: 키·몸무게·활동량으로 계산", () => {
  const day = (p: object) => Math.round(mealTargets(db, { ...woman22, ...p }, 1)!.energy);
  same(day({ height_cm: 160, weight_kg: 55 }), 2080); // 활동량 기본값 low
  same(day({ height_cm: 160, weight_kg: 55, activity_level: "sedentary" }), 1878);
  same(day({ height_cm: 160, weight_kg: 55, activity_level: "very_active" }), 2633);
  // 비만이면 BMI 25 몸무게(64kg)로 계산해서 목표가 지나치게 커지지 않음
  ok(day({ height_cm: 160, weight_kg: 95 }) < day({ height_cm: 160, weight_kg: 64.1 }) + 2);
  // 키를 m로 잘못 넣으면 기준표 값
  same(mealTargets(db, { ...woman22, height_cm: 1.6, weight_kg: 55 })!.energyBasis, "standard");
});

// ───────────────────────── 3) 분석·그램 조정 ─────────────────────────

Deno.test("분석: 균형 잡힌 한 끼는 고칠 필요 없음", () => {
  const a = analyze(GOOD, m, woman);
  same(a.needsRevise, false);
  ok(pct(a, "energy_kcal") >= 85 && pct(a, "energy_kcal") <= 115);
});

Deno.test("분석: 상추 3g 같은 말이 안 되는 메뉴는 AI에게 다시 요청", () => {
  const a = analyze({ name: "상추쌈", ingredients: [{ name: "상추", grams: 3 }, { name: "소금", grams: 1 }] }, m, woman);
  same(a.needsRevise, true);
  ok(a.issues.some((i) => i.code === "too_small"));
  ok(a.feedback?.startsWith("계산 결과:"));
});

Deno.test("그램 조정: 밥은 늘려도 380kcal(250g)을 넘지 않고, 한 번에 1.4배까지만", () => {
  const a = analyze({ name: "작은 밥상", ingredients: [{ name: "밥", grams: 180 }, { name: "두부", grams: 60 }, { name: "배추", grams: 50 }] }, m, woman);
  const rice = a.lines.find((l) => l.name === "밥")!;
  ok(rice.grams <= 250);
  ok(a.lines.every((l) => l.grams <= Math.ceil(l.originalGrams * 1.4 / 5) * 5));
});

Deno.test("그램 조정: 4세 아이는 어른 양을 줄임", () => {
  const a = analyze(GOOD, m, kid);
  ok(a.lines.find((l) => l.name === "밥")!.grams < 210);
});

Deno.test("간식(0.1): 작은 양도 '너무 적다'로 걸리지 않음", () => {
  const snack = mealTargets(db, woman22, 0.1)!;
  const a = analyze({ name: "달걀과 두부", ingredients: [{ name: "달걀", grams: 100 }, { name: "두부", grams: 60 }] }, m, snack);
  same(a.issues.length, 0);
});

// ───────────────────────── 4) 제철 곁들이기 ─────────────────────────

const sideFor = (menu: Menu, mt = woman) => {
  const a = analyze(menu, m, mt);
  return suggest(a.nutrients, candidates, new Set(a.lines.map((l) => l.matched?.code ?? "")), mt);
};

Deno.test("곁들이기: 부족한 비타민을 채우는 제철 재료, 1회 분량", () => {
  const [first] = sideFor(GOOD);
  same(first.name, "시금치");
  same(first.grams, 70);
  ok(first.fills.some((f) => f.key === "vit_a_ug_rae" && f.after > f.before));
});

Deno.test("곁들이기: 칼로리가 크게 모자라면 든든한 재료도 추천", () => {
  const s = sideFor({ name: "작은 정식", ingredients: [{ name: "밥", grams: 100 }, { name: "무", grams: 60 }, { name: "두부", grams: 40 }, { name: "간장", grams: 5 }] });
  ok(s.some((x) => x.fills.some((f) => f.key === "energy_kcal")));
});

Deno.test("곁들이기: 유자처럼 한 접시로 먹지 않는 재료는 안 나옴, 아이는 양을 줄임", () => {
  ok(!sideFor(GOOD).some((x) => x.name === "유자"));
  ok(sideFor(GOOD, kid).every((x) => x.grams <= 70));
});

// ───────────────────────── 5) 👍/👎 취향 ─────────────────────────

const now = new Date().toISOString();
const FEEDBACK = [
  { menu_name: "무조림 정식", ingredients: ["밥", "무", "간장"], rating: -1, created_at: now },
  { menu_name: "무국", ingredients: ["무", "대파", "국간장"], rating: -1, created_at: now },
  { menu_name: "두부조림", ingredients: ["두부", "간장", "밥"], rating: 1, created_at: now },
  { menu_name: "두부된장국", ingredients: ["두부", "된장", "애호박"], rating: 1, created_at: now },
];

Deno.test("취향: 같은 재료에 두 번 이상 쌓여야 정해지고, 양념은 빠짐", () => {
  const p = learnPreferences(FEEDBACK, m);
  eq(p.likes.map((x) => x.name), ["두부"]);
  eq(p.dislikes.map((x) => x.name), ["무"]);
  ok(![...p.likes, ...p.dislikes].some((x) => x.name === "간장")); // 양념
  ok(!p.dislikes.some((x) => x.name === "파")); // 한 번뿐
  same(p.count, 4);
});

Deno.test("취향: 오래된 평가는 약하게 (30일마다 절반)", () => {
  const old = new Date(Date.now() - 60 * 86_400_000).toISOString();
  const p = learnPreferences(FEEDBACK.map((f) => ({ ...f, created_at: old })), m);
  same(p.dislikes.length, 0); // -2 × 0.25 = -0.5
});

Deno.test("취향: 메뉴에 든 좋아하는/싫어하는 재료", () => {
  eq(menuPreference(["밥", "무", "부침용 두부"], learnPreferences(FEEDBACK, m), m), { likes: ["두부"], dislikes: ["무"] });
});

// ───────────────────────── 6) 전체 흐름 (가짜 DB·meal-plan) ─────────────────────────

Deno.env.set("SUPABASE_URL", "https://example.supabase.co");
const post = (body: unknown, headers: Record<string, string> = { apikey: "pk" }) =>
  new Request("http://localhost/meal-recommend", { method: "POST", headers, body: JSON.stringify(body) });

function fakeDeps(over: Record<string, unknown> = {}) {
  const calls: Record<string, unknown>[] = [];
  const deps = {
    loadDb: async () => db,
    loadMyProfile: async (k: { auth: string }) => (k.auth === "Bearer user-jwt" ? woman22 : null),
    loadSeasonal: async (_k: unknown, _d: unknown, month: number) => (month === 11 ? candidates : []),
    loadMyFeedback: async () => [] as typeof FEEDBACK,
    callMealPlan: async (_r: Request, body: Record<string, unknown>) => {
      calls.push(body);
      return body.revise ? { menus: [FIXED], status: 200 } : { menus: [SIDE_ONLY, GOOD], status: 200 };
    },
    ...over,
  };
  return { deps: deps as Parameters<typeof handle>[1], calls };
}

Deno.test("흐름: 추천 → 안 맞는 메뉴는 AI에게 한 번 고쳐 받고 점수순 정렬", async () => {
  const { deps, calls } = fakeDeps();
  const res = await handle(post({ month: 11, foods: ["무", "배추"], profile: woman22 }), deps);
  same(res.status, 200);
  const j = await res.json();
  same(calls.length, 2);
  ok(calls[1].revise);
  same(j.menus.length, 2);
  ok(j.menus[0].score >= j.menus[1].score);
  ok(j.menus.some((x: { revised: boolean }) => x.revised));
  same(j.month, 11);
});

Deno.test("흐름: 로그인 사용자는 user_body로, 아니면 profile_required", async () => {
  const { deps } = fakeDeps();
  same((await handle(post({ month: 11, foods: [] }, { apikey: "pk", Authorization: "Bearer user-jwt" }), deps)).status, 200);
  const res = await handle(post({ month: 11, foods: [] }), deps);
  same(res.status, 400);
  eq(await res.json(), { error: "profile_required" });
});

Deno.test("흐름: 간식은 meal_type·목표 칼로리를 meal-plan에 넘기고, 0.1 아래는 0.1로", async () => {
  const { deps, calls } = fakeDeps();
  const j = await (await handle(post({ month: 11, foods: ["귤"], meal_share: 0.05, profile: woman22 }), deps)).json();
  same(j.meal_share, 0.1);
  same(calls[0].meal_type, "snack");
  same(calls[0].target_kcal, 200);
});

Deno.test("흐름: 앱이 보낸 취향은 meal-plan과 메뉴 결과에 반영", async () => {
  const { deps, calls } = fakeDeps();
  const j = await (await handle(post({
    month: 11, foods: ["무"], profile: woman22, preferences: { likes: ["두부"], dislikes: ["무", "시금치"] },
  }), deps)).json();
  eq((calls[0].preferences as { dislikes: string[] }).dislikes, ["무", "시금치"]);
  ok(j.menus.every((x: { suggestions: { name: string }[] }) => !x.suggestions.some((s) => s.name === "시금치")));
  // 무가 든 메뉴는 뒤로
  ok(j.menus[0].preference.dislikes.length <= j.menus.at(-1).preference.dislikes.length);
});

Deno.test("흐름: 계산만(B) 모드는 AI를 부르지 않음", async () => {
  const { deps, calls } = fakeDeps();
  const res = await handle(post({ menus: [GOOD], profile: woman22 }), deps);
  same(res.status, 200);
  same(calls.length, 0);
});

Deno.test("흐름: 오류 코드", async () => {
  const { deps } = fakeDeps();
  same((await handle(post({ month: 13, foods: [], profile: woman22 }), deps)).status, 400);
  same((await handle(new Request("http://localhost", { method: "GET" }), deps)).status, 405);
  same((await handle(post({ menus: [GOOD], profile: { sex: "F", birth_year: year - 2 } }), deps)).status, 400);
  const timeout = fakeDeps({ callMealPlan: async () => ({ error: "timeout", status: 504 }) }).deps;
  eq(await (await handle(post({ month: 11, foods: [], profile: woman22 }), timeout)).json(), { error: "timeout" });
  const noDb = fakeDeps({ loadDb: async () => { throw new Error("down"); } }).deps;
  same((await handle(post({ menus: [GOOD], profile: woman22 }), noDb)).status, 502);
});

Deno.test("흐름: 제철 후보를 못 불러와도 나머지 결과는 정상", async () => {
  const { deps } = fakeDeps({ loadSeasonal: async () => { throw new Error("season"); } });
  const res = await handle(post({ menus: [GOOD], profile: woman22 }), deps);
  same(res.status, 200);
  eq((await res.json()).menus[0].suggestions, []);
});
