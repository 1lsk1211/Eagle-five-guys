// 제철밥상 식단 제안 — LLM이 "재료 + 그램"이 들어 있는 메뉴를 JSON으로 제안하는 Edge Function.
// 영양 계산과 그램 조정은 앱(lib/data/meal_planner.dart 이후 단계)에서 우리 코드가 합니다.
//
// ai-chef와 같은 NVIDIA_API_KEY(프로젝트 secrets)를 그대로 씁니다. 키를 새로 넣을 필요 없음.
// 배포:  npx supabase functions deploy meal-plan --no-verify-jwt
//
// 요청 1) 새 메뉴:   { month, foods: string[], pantry?: [{name, grams}], count?: 1~3 }
// 요청 2) 고치기:    { month, foods, revise: { menu: Menu, feedback: string } }
// 응답:             { menus: Menu[] }   /  실패 시 { error: 코드 }
// Menu = { name, description, ingredients: [{ name, grams }], steps: string[] }
//   grams = 1인분 기준, 손질 후 "실제로 먹는 양"(g)

const NVIDIA_ENDPOINT = "https://integrate.api.nvidia.com/v1/chat/completions";
// 2026-11-17 측정: glm-5.3-flash는 125초 넘게 응답 없음, 이 모델(생각 모드 끔)은 0.5초에 올바른 JSON 메뉴를 줌
const DEFAULT_MODEL = "nvidia/nemotron-3.5-super-vl-120b-a12b";

// 누구나 호출할 수 있는 함수라서 서버에서 크기를 제한합니다.
const MAX_FOODS = 40;
const MAX_NAME_CHARS = 30;
const MAX_PANTRY = 20;
const MAX_FEEDBACK_CHARS = 500;
const MAX_INGREDIENTS = 15;
const MAX_STEPS = 10;
const MAX_TOKENS = 2500;
// 보통 몇 초면 끝나지만, NVIDIA 무료 서버가 붐빌 때를 대비한 여유 (Supabase 무료 플랜 함수 한도 150초 안쪽)
const TOTAL_BUDGET_MS = 60_000;
const MIN_RETRY_MS = 20_000; // 재시도할 시간이 이보다 적게 남으면 재시도 안 함

export type Ingredient = { name: string; grams: number };
export type Menu = { name: string; description: string; ingredients: Ingredient[]; steps: string[] };

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8" },
  });
}

const str = (v: unknown, max: number) => (typeof v === "string" ? v.trim().slice(0, max) : "");

/** LLM 답에서 JSON만 꺼내기: 생각 과정(<think>), ```json 코드 블록, 앞뒤 설명 글 제거 */
export function extractJson(text: string): unknown {
  const cleaned = text.replace(/<think>[\s\S]*?<\/think>/g, "").replace(/```(?:json)?/g, "");
  const start = cleaned.indexOf("{");
  const end = cleaned.lastIndexOf("}");
  if (start < 0 || end <= start) return null;
  try {
    return JSON.parse(cleaned.slice(start, end + 1));
  } catch {
    return null;
  }
}

/** 형식 검사 + 정리. 이상한 재료(그램이 숫자가 아님 등)는 빼고, 쓸 수 있는 메뉴만 남김 */
export function sanitizeMenus(data: unknown): Menu[] {
  const list = (data as { menus?: unknown })?.menus;
  if (!Array.isArray(list)) return [];
  const menus: Menu[] = [];
  for (const m of list) {
    const name = str(m?.name, 40);
    const ingredients: Ingredient[] = (Array.isArray(m?.ingredients) ? m.ingredients : [])
      .map((i: { name?: unknown; grams?: unknown }) => ({
        name: str(i?.name, MAX_NAME_CHARS),
        grams: Math.round(Number(i?.grams) * 10) / 10,
      }))
      .filter((i: Ingredient) => i.name !== "" && Number.isFinite(i.grams) && i.grams > 0 && i.grams <= 1000)
      .slice(0, MAX_INGREDIENTS);
    const steps = (Array.isArray(m?.steps) ? m.steps : [])
      .map((s: unknown) => str(s, 200))
      .filter((s: string) => s !== "")
      .slice(0, MAX_STEPS);
    if (name && ingredients.length >= 2) {
      menus.push({ name, description: str(m?.description, 120), ingredients, steps });
    }
  }
  return menus;
}

function systemPrompt(month: number, foods: string[]): string {
  return [
    "당신은 제철밥상 앱의 영양 식단 도우미예요.",
    `${month}월 제철 식재료: ${foods.join(", ")}.`,
    "규칙:",
    "- 제철 식재료를 우선 활용한 1인분 한 끼 메뉴를 제안하세요.",
    "- 재료마다 1인분 기준 '손질 후 실제로 먹는 양'을 그램(g) 숫자로 쓰세요.",
    "- 재료 이름은 지역명·상표 없이 일반 이름으로 쓰세요. (예: '영천마늘' → '마늘', '칠곡 딸기' → '딸기')",
    "- 간장, 소금, 기름 같은 양념도 그램으로 포함하세요. 물은 빼세요.",
    "- 밥이나 곡류가 들어가면 그것도 재료에 포함하세요.",
    "- 반드시 아래 JSON 형식으로만 답하고, 다른 글은 쓰지 마세요.",
    '{"menus":[{"name":"메뉴 이름","description":"한 줄 소개","ingredients":[{"name":"재료","grams":100}],"steps":["조리 순서 1","조리 순서 2"]}]}',
  ].join("\n");
}

function userPrompt(input: Record<string, unknown>, count: number): string | null {
  const revise = input.revise as { menu?: unknown; feedback?: unknown } | undefined;
  if (revise) {
    const [menu] = sanitizeMenus({ menus: [revise.menu] });
    const feedback = str(revise.feedback, MAX_FEEDBACK_CHARS);
    if (!menu || !feedback) return null;
    return [
      "아래 메뉴를 영양 계산 결과에 맞게 고쳐 주세요.",
      `메뉴: ${JSON.stringify(menu)}`,
      `계산 결과: ${feedback}`,
      "재료를 바꾸거나 추가해도 되지만, 메뉴의 성격은 최대한 유지하세요. 메뉴 1개를 같은 JSON 형식으로 주세요.",
    ].join("\n");
  }
  const pantry = Array.isArray(input.pantry)
    ? (input.pantry as { name?: unknown; grams?: unknown }[])
      .map((p) => ({ name: str(p?.name, MAX_NAME_CHARS), grams: Number(p?.grams) }))
      .filter((p) => p.name !== "")
      .slice(0, MAX_PANTRY)
    : [];
  const pantryText = pantry.length
    ? `집에 있는 재료: ${pantry.map((p) => (p.grams > 0 ? `${p.name} ${p.grams}g` : p.name)).join(", ")}. 이 재료를 먼저 쓰세요.`
    : "";
  return `${pantryText}\n서로 다른 메뉴 ${count}개를 제안해 주세요.`.trim();
}

/** Nemotron은 "생각 모드"를 끄면 훨씬 빠름(13초 → 0.5초). 다른 모델엔 안 붙임 */
function thinkingOff(model: string): Record<string, unknown> {
  return /nemotron/i.test(model) ? { chat_template_kwargs: { enable_thinking: false } } : {};
}

async function callLlm(apiKey: string, model: string, messages: unknown[], timeoutMs: number): Promise<Response | string> {
  const started = Date.now();
  try {
    const res = await fetch(NVIDIA_ENDPOINT, {
      method: "POST",
      headers: { "Authorization": `Bearer ${apiKey}`, "Content-Type": "application/json", "Accept": "application/json" },
      body: JSON.stringify({ model, max_tokens: MAX_TOKENS, temperature: 0.4, messages, ...thinkingOff(model) }),
      signal: AbortSignal.timeout(timeoutMs),
    });
    console.log(`NVIDIA ${model} ${res.status} ${Date.now() - started}ms`);
    if (res.status === 429) return json({ error: "rate_limited" }, 429);
    if (!res.ok) {
      console.error("NVIDIA API error", res.status, await res.text());
      return json({ error: "upstream_error", status: res.status }, 502);
    }
    const data = await res.json().catch(() => null);
    const content = data?.choices?.[0]?.message?.content;
    return typeof content === "string" ? content : "";
  } catch (error) {
    const timedOut = error instanceof DOMException && error.name === "TimeoutError";
    console.error(`NVIDIA ${model} ${timedOut ? "timeout" : "unreachable"} after ${Date.now() - started}ms`);
    return json({ error: timedOut ? "timeout" : "upstream_unreachable" }, timedOut ? 504 : 502);
  }
}

export async function handle(req: Request): Promise<Response> {
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const apiKey = Deno.env.get("NVIDIA_API_KEY");
  if (!apiKey) return json({ error: "not_configured" }, 500);
  // ai-chef의 NVIDIA_MODEL 설정과는 따로 감. 바꾸고 싶으면 secrets에 MEAL_PLAN_MODEL을 넣으면 됨
  const model = Deno.env.get("MEAL_PLAN_MODEL") || DEFAULT_MODEL;
  const deadline = Date.now() + TOTAL_BUDGET_MS;

  let input: Record<string, unknown>;
  try {
    input = await req.json();
  } catch {
    return json({ error: "bad_request" }, 400);
  }

  const month = Number(input.month);
  if (!Number.isInteger(month) || month < 1 || month > 12) return json({ error: "bad_request" }, 400);
  const foods = Array.isArray(input.foods)
    ? [...new Set(input.foods.filter((f): f is string => typeof f === "string" && f.trim() !== "")
      .map((f) => f.trim().slice(0, MAX_NAME_CHARS)))].slice(0, MAX_FOODS)
    : [];
  const count = input.revise ? 1 : Math.min(3, Math.max(1, Number(input.count) || 3));

  const user = userPrompt(input, count);
  if (!user) return json({ error: "bad_request" }, 400);

  const messages: { role: string; content: string }[] = [
    { role: "system", content: systemPrompt(month, foods) },
    { role: "user", content: user },
  ];

  // JSON이 깨져 오면 한 번만 다시 요청
  for (let attempt = 0; attempt < 2; attempt++) {
    const remaining = deadline - Date.now();
    if (attempt > 0 && remaining < MIN_RETRY_MS) break;
    const result = await callLlm(apiKey, model, messages, remaining);
    if (result instanceof Response) return result;
    const menus = sanitizeMenus(extractJson(result));
    if (menus.length > 0) return json({ menus: menus.slice(0, count) });
    messages.push({ role: "assistant", content: result.slice(0, 2000) });
    messages.push({ role: "user", content: "형식이 맞지 않아요. 설명 없이 JSON만 다시 보내 주세요." });
  }
  return json({ error: "invalid_json" }, 502);
}

Deno.serve(handle);
