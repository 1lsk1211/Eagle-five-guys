// 제철밥상 AI 셰프 — NVIDIA Build API(OpenAI 호환)를 대신 호출하는 Edge Function.
//
// NVIDIA API 키는 앱(APK)에 넣으면 누구나 꺼내 쓸 수 있어서 서버(Supabase secrets)에만 둡니다.
// 앱은 lib/data/ai_chef.dart에서 `supabase.functions.invoke('ai-chef')`로 이 함수를 부릅니다.
//
// 배포:
//   npx supabase secrets set NVIDIA_API_KEY=nvapi-...      (NVIDIA_MODEL도 바꾸려면 함께)
//   npx supabase functions deploy ai-chef --no-verify-jwt
//
// 요청 본문: { month: 1~12, foods: string[], history: [{ text, fromUser }] }
// 응답:      { reply: string }  /  실패 시 { error: 코드 }

const NVIDIA_ENDPOINT = "https://integrate.api.nvidia.com/v1/chat/completions";
const DEFAULT_MODEL = "z-ai/glm-5.3-flash";

// 누구나 호출할 수 있는 함수라서, 무료 API 사용량을 지키려고 서버에서 크기를 제한합니다.
const MAX_FOODS = 40;
const MAX_FOOD_CHARS = 30;
const MAX_TURNS = 6;
const MAX_TURN_CHARS = 1000;
// 답이 길수록 늦어지므로 메뉴 2~3개면 충분한 길이로 제한합니다.
const MAX_TOKENS = 700;
const TIMEOUT_MS = 55_000;

type Turn = { role: "user" | "assistant"; content: string };

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8" },
  });
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const apiKey = Deno.env.get("NVIDIA_API_KEY");
  if (!apiKey) return json({ error: "not_configured" }, 500);
  const model = Deno.env.get("NVIDIA_MODEL") || DEFAULT_MODEL;

  let input: Record<string, unknown>;
  try {
    input = await req.json();
  } catch {
    return json({ error: "bad_request" }, 400);
  }

  const month = Number(input.month);
  if (!Number.isInteger(month) || month < 1 || month > 12) {
    return json({ error: "bad_request" }, 400);
  }

  const foods = Array.isArray(input.foods)
    ? [
      ...new Set(
        input.foods
          .filter((f): f is string => typeof f === "string" && f.trim() !== "")
          .map((f) => f.trim().slice(0, MAX_FOOD_CHARS)),
      ),
    ].slice(0, MAX_FOODS)
    : [];

  const history: Turn[] = Array.isArray(input.history)
    ? input.history
      .filter((t) => t && typeof t.text === "string" && t.text.trim() !== "")
      .slice(-MAX_TURNS)
      .map((t) => ({
        role: t.fromUser === true ? "user" : "assistant",
        content: String(t.text).slice(0, MAX_TURN_CHARS),
      }))
    : [];
  if (history.length === 0 || history[history.length - 1].role !== "user") {
    return json({ error: "bad_request" }, 400);
  }

  const system = "당신은 제철밥상 앱의 요리 도우미예요. " +
    `${month}월 제철 식재료: ${foods.join(", ")}. ` +
    "이 재료를 우선 활용해 메뉴 2~3개와 간단한 조리 순서를 짧게 알려 주세요. " +
    "메뉴마다 3줄 이내로 쓰고, 인사말이나 덧붙이는 설명은 빼세요. " +
    "한국어로, 마크다운 기호(#, *, |) 없이 짧은 줄로 답하세요.";

  let upstream: Response;
  try {
    upstream = await fetch(NVIDIA_ENDPOINT, {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${apiKey}`,
        "Content-Type": "application/json",
        "Accept": "application/json",
      },
      body: JSON.stringify({
        model,
        max_tokens: MAX_TOKENS,
        temperature: 0.6,
        messages: [{ role: "system", content: system }, ...history],
        // GLM 계열은 기본으로 답하기 전에 긴 '생각(reasoning)'을 먼저 만들어서 느립니다.
        // 메뉴 추천에는 필요 없으니 꺼서 바로 답하게 합니다.
        chat_template_kwargs: { enable_thinking: false },
      }),
      signal: AbortSignal.timeout(TIMEOUT_MS),
    });
  } catch (error) {
    const timedOut = error instanceof DOMException && error.name === "TimeoutError";
    return json({ error: timedOut ? "timeout" : "upstream_unreachable" }, timedOut ? 504 : 502);
  }

  if (upstream.status === 429) return json({ error: "rate_limited" }, 429);
  if (!upstream.ok) {
    console.error("NVIDIA API error", upstream.status, await upstream.text());
    // 401/403은 서버에 넣은 키 문제라 사용자에게는 일반 오류로 보여 줍니다.
    return json({ error: "upstream_error", status: upstream.status }, 502);
  }

  const data = await upstream.json().catch(() => null);
  const reply = data?.choices?.[0]?.message?.content;
  if (typeof reply !== "string" || reply.trim() === "") {
    return json({ error: "empty_reply" }, 502);
  }
  return json({ reply: reply.trim() });
});
