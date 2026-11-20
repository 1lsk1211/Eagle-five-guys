# 제철 영양 식단 — 앱 ↔ 서버 약속

앱은 Supabase 서버 함수 `meal-recommend` 하나만 불러요.
서버가 AI(`meal-plan`)로 메뉴를 받고, 성분표로 영양을 계산하고, 안 맞으면 AI에게 한 번 고쳐 받아요.

- 앱 코드: `lib/data/meal_plan_api.dart`, `lib/data/meal_recommend_parser.dart`, `lib/models/meal_plan.dart`
- 서버 코드: `supabase/functions/meal-recommend/` (앱이 부르는 함수), `supabase/functions/meal-plan/` (meal-recommend가 안에서 부르는 AI 함수. 앱은 직접 안 부름)
- 서버 테스트: `deno test --allow-env supabase/functions/` (네트워크 없이 돌아감)
- 서버를 못 쓰면(인터넷 끊김, Supabase 설정 없음, 내 정보 없음) 앱 안 예시 계산기(`DemoMealPlanApi`)로 바꾸고 화면에 이유를 보여줘요.
- 서버가 답은 했는데 실패하면(시간 초과, 메뉴 못 만듦 등) 예시로 숨기지 않고 오류 + "다시 시도"를 보여줘요.
- 앱은 140초까지 기다려요 (서버 한도 130초).

## 요청 (앱 → 서버)
```json
{
  "month": 11,
  "foods": ["무", "고등어"],
  "pantry": [ {"name": "두부", "grams": 150}, {"name": "쌀밥"}, {"name": "달걀"} ],
  "count": 3,
  "meal_share": 0.35,
  "preferences": { "likes": ["두부"], "dislikes": ["땅콩", "가지"] },
  "profile": {
    "sex": "F", "birth_year": 2016,
    "height_cm": 140, "weight_kg": 33,
    "activity_level": "active"
  }
}
```
- `foods`: 고른 제철 재료 (최대 40개)
- `pantry`: 집 재료 + 제철이 아닌 추가 재료. "기본 재료는 집에 있어요"를 켜면 쌀밥·달걀·배추김치도 넣음 (최대 20개)
- 빼고 싶은 재료는 앱이 `foods`·`pantry`에서 미리 빼고, 그 재료가 든 메뉴는 결과에서도 버림
- `meal_share`: 아침 0.25 · 점심 0.35 · 저녁 0.30 · 간식 0.10 (서버는 0.1~0.5로 자름).
  0.2 미만이면 서버가 AI에게 "밥·국 없는 간식"을 달라고 하고, 양 검사 기준(최소 g)도 비율에 맞춰 줄임
- `preferences`: 폰의 👍/👎 취향 모델에서 뽑은 재료 이름 (많아야 6개씩). 빼고 싶은 재료도 `dislikes`에 넣음.
  서버가 정식으로 받음: AI 요청("싫어하는 재료는 쓰지 마세요"), 메뉴 순서(싫어하는 재료가 든 메뉴는 뒤로), 곁들이기 추천(싫어하는 재료 제외)에 반영.
  없으면 안 보냄 (로그인한 사람은 서버가 `meal_feedback`으로 대신 계산)
- `pantry`: 처음 제안할 때와 AI가 영양에 맞춰 고칠 때 모두 AI에게 "이 재료를 먼저 쓰세요"로 전달
- `profile`: 폰에 저장된 내 정보. 서버엔 저장 안 됨 (로그인 없이도 됨)
  - `activity_level`: sedentary · low · active · very_active
  - 서버(v5~)가 키·몸무게·활동량으로 한 끼 칼로리 목표를 계산함 (2020 섭취기준 공식).
    응답 `targets.energy_basis`가 `body`면 이렇게 계산한 값, `standard`면 성별·나이 평균

## 응답 (서버 → 앱)
`{ profile, meal_share, month, targets, menus: [...] }`, 실패하면 `{ error: 코드 }`

앱이 쓰는 값:
- 목표: `targets.energy_kcal`, `targets.energy_basis` → 영양 카드에 "내 체격·활동량에 맞춘 한 끼 목표 ○○kcal"
- 메뉴: `name`, `description`, `steps`, `revised`(AI가 한 번 고침), `score`(0~100), `issues`
- 재료: `name`, `grams`, `matched`(null이면 "영양 정보 없음"), `estimated`(true면 "추정")
- 영양: `key`, `amount`, `target`, `status`(ok·low·high·unknown), `note`
  - 앱에 있는 12개만 보여줌 (포화지방·티아민·리보플라빈은 안 보여줌)
- 곁들이기 추천: `name`, `grams`, `peak`, `fills[{label, before, after}]`

재료 출처(집 재료·제철·기본 재료·추가)는 서버가 안 알려줘서 앱이 요청과 이름을 비교해서 정해요.

## 오류 코드 → 화면 문구
| 코드 | 문구 |
|---|---|
| `profile_required` | 식단을 짜려면 내 정보(성별·태어난 해)가 필요해요. |
| `no_targets_for_age` | 만 3세 이상만 추천할 수 있어요. 내 정보를 확인해 주세요. |
| `upstream_error`, `upstream_unreachable` | AI 추천을 지금 쓸 수 없어요. 잠시 후 다시 시도해 주세요. |
| `rate_limited` / 429 | 요청이 많아요. 잠시 후 다시 시도해 주세요. |
| `timeout` / 504 | 응답이 너무 늦어요. 잠시 후 다시 시도해 주세요. |
| `no_menus`, `invalid_json` | 추천할 메뉴를 만들지 못했어요. 다시 시도해 주세요. |
| 404 | 식단 서버가 아직 준비되지 않았어요. |

## 서버에 부탁했던 것 (반영됨)
- 기본 재료를 AI 요청에 넣기 → `pantry`를 제안·수정 요청 모두에 넣음
- `preferences`를 정식으로 받기 → 반영 (위 설명)
- 간식(0.10)도 받기 → `meal_share` 하한 0.1
