// meal-plan 테스트 (네트워크 없이 실행됨: NVIDIA 호출은 가짜 fetch로 대신함)
// 실행:  deno test --allow-env supabase/functions/meal-plan/handler_test.ts
import { deepStrictEqual as eq, ok, strictEqual as same } from "node:assert/strict";
import { extractJson, handle, sanitizeMenus } from "./handler.ts";

const MENU = { name: "두부된장국 정식", description: "담백한 한 끼", ingredients: [{ name: "밥", grams: 210 }, { name: "두부", grams: 100 }], steps: ["끓인다"] };

// ───────────────────────── extractJson ─────────────────────────

Deno.test("extractJson: 깨끗한 JSON", () => {
  eq(extractJson('{"menus":[]}'), { menus: [] });
});

Deno.test("extractJson: <think> 생각 과정과 앞뒤 설명 글 제거", () => {
  const text = '<think>두부를 쓰면 {좋겠다}</think>\n여기 있어요:\n{"menus":[{"name":"a"}]}\n맛있게 드세요!';
  eq(extractJson(text), { menus: [{ name: "a" }] });
});

Deno.test("extractJson: ```json 코드 블록", () => {
  eq(extractJson('```json\n{"menus":[1]}\n```'), { menus: [1] });
});

Deno.test("extractJson: 깨진 JSON이면 null", () => {
  same(extractJson('{"menus":[{"name":"a",}'), null); // 닫는 괄호 없음
  same(extractJson('{"menus": [ {"name": "a" ] }'), null); // 괄호 짝이 안 맞음
  same(extractJson("메뉴를 만들 수 없어요"), null); // JSON 자체가 없음
  same(extractJson(""), null);
});

// ───────────────────────── sanitizeMenus ─────────────────────────

Deno.test("sanitizeMenus: 정상 메뉴는 그대로", () => {
  eq(sanitizeMenus({ menus: [MENU] }), [MENU]);
});

Deno.test("sanitizeMenus: 그램 이상값(0, 음수, 1000 초과, 숫자 아님)은 재료에서 뺌", () => {
  const [m] = sanitizeMenus({
    menus: [{
      name: "테스트",
      ingredients: [
        { name: "밥", grams: 210 },
        { name: "두부", grams: "100" }, // 문자열 숫자는 허용
        { name: "소금", grams: 0 },
        { name: "간장", grams: -5 },
        { name: "무", grams: 5000 },
        { name: "대파", grams: "조금" },
        { name: "마늘" }, // grams 없음
        { name: "", grams: 10 }, // 이름 없음
      ],
    }],
  });
  eq(m.ingredients, [{ name: "밥", grams: 210 }, { name: "두부", grams: 100 }]);
});

Deno.test("sanitizeMenus: 소수점 그램은 0.1g 단위로 반올림", () => {
  const [m] = sanitizeMenus({ menus: [{ name: "a", ingredients: [{ name: "밥", grams: 210.456 }, { name: "깨", grams: 1.25 }] }] });
  eq(m.ingredients.map((i) => i.grams), [210.5, 1.3]);
});

Deno.test("sanitizeMenus: 쓸 재료가 2개 미만이거나 이름이 없는 메뉴는 버림", () => {
  eq(sanitizeMenus({ menus: [{ name: "a", ingredients: [{ name: "밥", grams: 210 }] }] }), []);
  eq(sanitizeMenus({ menus: [{ name: "", ingredients: MENU.ingredients }] }), []);
});

Deno.test("sanitizeMenus: 형식이 아예 다르면 빈 배열", () => {
  eq(sanitizeMenus(null), []);
  eq(sanitizeMenus({ menus: "없음" }), []);
  eq(sanitizeMenus({ candidates: [MENU] }), []);
});

Deno.test("sanitizeMenus: 이름·단계 길이와 개수 제한", () => {
  const [m] = sanitizeMenus({
    menus: [{
      name: "가".repeat(100),
      ingredients: Array.from({ length: 30 }, (_, i) => ({ name: `재료${i}`, grams: 10 })),
      steps: Array.from({ length: 30 }, (_, i) => `단계${i}`),
    }],
  });
  same(m.name.length, 40);
  same(m.ingredients.length, 15);
  same(m.steps.length, 10);
});

// ───────────────────────── handle (가짜 NVIDIA) ─────────────────────────

Deno.env.set("NVIDIA_API_KEY", "test-key");

const post = (body: unknown) =>
  new Request("http://localhost/meal-plan", { method: "POST", body: typeof body === "string" ? body : JSON.stringify(body) });

/** 차례대로 답하는 가짜 NVIDIA. 보낸 요청 본문은 sent에 쌓임 */
function fakeNvidia(...answers: (string | number)[]) {
  const sent: { messages: { role: string; content: string }[] }[] = [];
  const fn = (async (_url: unknown, init?: RequestInit) => {
    sent.push(JSON.parse(String(init?.body)));
    const a = answers.shift() ?? "";
    if (typeof a === "number") return new Response("error", { status: a });
    return Response.json({ choices: [{ message: { content: a } }] });
  }) as typeof fetch;
  return { fn, sent };
}

Deno.test("handle: 정상 → menus", async () => {
  const nv = fakeNvidia(JSON.stringify({ menus: [MENU] }));
  const res = await handle(post({ month: 11, foods: ["무"] }), nv.fn);
  same(res.status, 200);
  eq(await res.json(), { menus: [MENU] });
});

Deno.test("handle: <think>가 섞인 답도 처리", async () => {
  const nv = fakeNvidia(`<think>고민 중</think>${JSON.stringify({ menus: [MENU] })}`);
  same((await handle(post({ month: 11, foods: [] }), nv.fn)).status, 200);
});

Deno.test("handle: 깨진 JSON이면 한 번 다시 요청", async () => {
  const nv = fakeNvidia('{"menus":[', JSON.stringify({ menus: [MENU] }));
  const res = await handle(post({ month: 11, foods: [] }), nv.fn);
  same(res.status, 200);
  same(nv.sent.length, 2);
  ok(nv.sent[1].messages.at(-1)!.content.includes("JSON만"));
});

Deno.test("handle: 두 번 다 깨지면 invalid_json", async () => {
  const nv = fakeNvidia("아무 말", "또 아무 말");
  const res = await handle(post({ month: 11, foods: [] }), nv.fn);
  same(res.status, 502);
  eq(await res.json(), { error: "invalid_json" });
});

Deno.test("handle: NVIDIA 429 → rate_limited", async () => {
  const res = await handle(post({ month: 11, foods: [] }), fakeNvidia(429).fn);
  same(res.status, 429);
  eq(await res.json(), { error: "rate_limited" });
});

Deno.test("handle: 잘못된 요청", async () => {
  const nv = fakeNvidia();
  same((await handle(post("이건 JSON이 아님"), nv.fn)).status, 400);
  same((await handle(post({ month: 13, foods: [] }), nv.fn)).status, 400);
  same((await handle(post({ month: 11, revise: { menu: MENU } }), nv.fn)).status, 400); // feedback 없음
  same((await handle(new Request("http://localhost", { method: "GET" }), nv.fn)).status, 405);
  same(nv.sent.length, 0); // 잘못된 요청은 NVIDIA를 부르지 않음
});

Deno.test("handle: 간식·목표 칼로리·취향이 프롬프트에 들어감", async () => {
  const nv = fakeNvidia(JSON.stringify({ menus: [MENU] }));
  await handle(post({
    month: 11, foods: ["귤"], meal_type: "snack", target_kcal: 200,
    preferences: { likes: ["두부"], dislikes: ["굴"] },
  }), nv.fn);
  const system = nv.sent[0].messages[0].content;
  ok(system.includes("간식") && system.includes("200kcal"));
  ok(system.includes("싫어하는 재료: 굴"));
  ok(system.includes("좋아하는 재료: 두부"));
});

Deno.test("handle: count만큼만 돌려줌", async () => {
  const nv = fakeNvidia(JSON.stringify({ menus: [MENU, MENU, MENU] }));
  const res = await handle(post({ month: 11, foods: [], count: 2 }), nv.fn);
  same((await res.json()).menus.length, 2);
});
