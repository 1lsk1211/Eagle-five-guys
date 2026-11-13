# 제철 영양 식단 — 앱 ↔ 서버 약속

앱(프론트)은 이미 이 형식으로 요청하고 응답을 읽어요. 서버가 준비되기 전에는
앱 안 예시 계산기(`DemoMealPlanApi`)가 같은 형식으로 답해요.

- 서버로 바꾸기: `flutter run --dart-define-from-file=env.json --dart-define=MEAL_PLAN_SERVER=true`
- 앱 코드: `lib/data/meal_plan_api.dart`, `lib/models/meal_plan.dart`
- 계산 공식(서버에서 그대로 옮기면 됨): `lib/utils/meal_nutrition.dart`

## 1. 서버 함수 `meal-plan`

### 요청 (앱 → 서버)
```json
{
  "month": 11,
  "slot": "점심",
  "pantry": [ {"name": "상추"}, {"name": "닭", "grams": 300} ],
  "seasonal": ["포도"],
  "basics": true,
  "target": { "kcal": 700, "carb_g": 105, "protein_g": 26.3, "fat_g": 19.4,
              "sugar_g": 17.5, "fiber_g": 8.8, "calcium_mg": 262, "iron_mg": 4.2,
              "potassium_mg": 1225, "sodium_mg": 805, "vita_ug": 254,
              "vitc_mg": 35, "folate_ug": 140, "vitd_ug": 3.5 },
  "likes": ["닭가슴살", "구이 요리"],
  "dislikes": ["고등어"],
  "exclude": ["땅콩"],
  "count": 3
}
```
- 신체 정보(키·몸무게)는 안 보냄. `target`은 앱이 계산한 한 끼 목표
- `sugar_g`, `sodium_mg`는 상한(이 이하가 좋음)

### 응답 (서버 → 앱)
```json
{
  "candidates": [
    {
      "name": "닭가슴살 상추쌈 정식",
      "cooking": "구이",
      "dishes": ["닭가슴살 구이", "상추쌈", "밥"],
      "steps": ["...", "...", "..."],
      "ingredients": [
        {"name": "닭가슴살", "grams": 130, "source": "pantry", "category": "육류"},
        {"name": "포도", "grams": 90, "source": "seasonal", "category": "과일"},
        {"name": "쌀밥", "grams": 210, "source": "basic", "category": "곡물"}
      ],
      "nutrients": { "kcal": {"value": 698, "target": 700}, "protein_g": {"value": 31, "target": 26.3} },
      "nutrition_score": 0.82,
      "suggest": [ {"name": "두부", "reason": "칼슘이 부족해요", "grams": 100} ]
    }
  ],
  "model_version": "2026-11-14"
}
```
- `source`: `pantry` / `seasonal` / `basic` / `extra`
- `category`: 육류·수산물·채소·과일·곡물·기타 (축산물·버섯 등 DB 이름도 앱이 알아서 맞춤)
- `cooking`: 구이·볶음·국/찌개·샐러드·조림·기타 중 하나 (학습 특징에 씀)
- 특징값(features)은 **앱이 계산**해서 서버가 보낼 필요 없음
- 오류: 429 많은 요청, 404 함수 없음, 그 외 상태 코드는 "식단을 받지 못했어요"로 표시

## 2. 테이블

### `meal_feedback` (앱은 insert만)
| 칸 | 타입 | 예 |
|---|---|---|
| anonymous_id | text | 기기별 익명 id (32자리 16진수) |
| menu_name | text | 닭가슴살 상추쌈 정식 |
| features | jsonb | `{"cat:육류": 0.4, "ing:닭가슴살": 1, ...}` |
| schema_version | int | 1 |
| label | float | 1 (좋아요·만들었어요) / 0 (별로예요) |
| kind | text | like / dislike / cooked |
| was_first | bool | 1순위로 먼저 보여준 메뉴였는지 |
| created_at | timestamptz | |

RLS: anon·authenticated에게 **insert만** 허용 (select 금지).
앱은 실패하면 폰에 모아 뒀다가 다음에 다시 보냄.

### `model_weights` (앱은 읽기만)
| 칸 | 타입 | 설명 |
|---|---|---|
| version | text | 2026-11-14 |
| schema_version | int | 1 (앱의 `featureSchemaVersion`과 같아야 씀) |
| weights | jsonb | `{"ing:닭가슴살": 0.31, ...}` |
| bias | float | |
| score | float | 평가 점수 (AUC 등) |
| trained_at | timestamptz | 최신 것을 앱이 가져감 |

앱은 내 피드백이 하나도 없을 때만 이 값으로 시작함 (새 사용자 시작값).

## 3. 특징 목록 (schema_version 1)
`lib/utils/meal_features.dart`의 `featureNames` 순서 그대로:
- `cat:` 육류, 수산물, 채소, 과일, 곡물, 기타 (그램 비율)
- `cook:` 구이, 볶음, 국/찌개, 샐러드, 조림, 기타 (0/1)
- `ing:` 닭가슴살, 닭다리살, 돼지고기, 소고기, 고등어, 연어, 오징어, 새우, 두부, 달걀, 쌀밥, 상추, 시금치, 양파, 무, 배추김치, 버섯, 사과, 포도, 귤 (0/1)
- `nut:protein` 단백질 에너지 비율(30%면 1), `nut:sugar` 당류/30g, `nut:energy` 칼로리/목표/1.5
- `mix:seasonal`, `mix:pantry` 제철·집 재료 비율

이름을 바꾸거나 빼면 앱과 서버 둘 다 `schema_version`을 올려야 함.
