# 🦅 Eagle-five-guys — 🍎제철밥상🍎

전국 각지에서 지금 제철을 맞은 농·수산물을 **월별 캘린더와 지도** 위에서 한눈에 확인할 수 있는 서비스입니다.
월이 바뀔 때마다 자동으로 추천 식재료가 갱신되어, 사용자는 언제 어디서 어떤 제철 음식을 만날 수 있는지 쉽게 알 수 있습니다.

---

## 📌 프로젝트 소개

- 대한민국의 **제철 농·수산물을 월별 캘린더**에 시각적으로 제공합니다.
- 월별 **제철 식재료가 자동으로 강조 표시**됩니다.
- "지금 어디서 뭐가 맛있을까?"라는 궁금증을 하나로 해결합니다.

## ✨ 주요 기능

| 기능 | 설명 |
|---|---|
| 🗓️ 제철 캘린더 | 월별로 제철에 맞는 농·수산물 시각화 |
| 🗺️ 제철 지도 | 대한민국 지도에서 지역별 제철 농·수산물을 핀으로 표시, 종류별 필터 |
| 🍂 월별 강조 표시 | 선택한 날짜의 달에 맞는 제철 음식만 지도·홈·캘린더에 표시 |
| 🔍 상세 정보 | 선택한 농·수산물의 특징, 산지, 제철 시기 제공 |

## 🛠️ 기술 스택

- Flutter / Dart
- Kakao Maps JavaScript SDK (`kakao_map_plugin`)
- Supabase (PostgreSQL + RLS)

## 실행

### 1. 키 파일 만들기 (처음 한 번)

API 키는 git에 올리지 않고 각자 `env.json` 파일에 넣어 사용합니다.

```powershell
Copy-Item env.example.json env.json
```

`env.json`에 팀 채널로 공유받은 키를 채웁니다. 이 파일은 `.gitignore`에 들어 있어
커밋되지 않습니다. 값이 비어 있어도 실행은 됩니다(아래 참고).

```json
{
  "KAKAO_JAVASCRIPT_KEY": "카카오 JavaScript 키",
  "SUPABASE_URL": "https://xxxx.supabase.co",
  "SUPABASE_PUBLISHABLE_KEY": "sb_publishable_..."
}
```

### 2. 실행

- **VS Code**: 실행 및 디버그(F5) → `제철밥상` 선택
- **Android Studio**: Run 설정의 Additional run args에 `--dart-define-from-file=env.json`
- **터미널**:

```powershell
flutter pub get
flutter run --dart-define-from-file=env.json
```

카카오 지도는 Android/iOS에서만 동작합니다(Windows·Chrome 불가).
`KAKAO_JAVASCRIPT_KEY`가 비어 있으면 카카오 지도 대신 간이 지도를 보여주고,
Supabase 값이 비어 있으면 앱 기본 데이터를 사용합니다.
지도가 하얗게 나오면 Kakao Developers에서 JavaScript 키가 맞는지, 카카오맵 사용 설정이
켜져 있는지 확인하세요.

> 키를 실수로 커밋했다면 파일 삭제만으로는 git 기록에 남으므로, 콘솔에서 키를 재발급하세요.

Supabase 값은 Supabase Dashboard의 **Project Settings → API**에서 확인합니다.
앱에는 Project URL과 publishable key(구형 프로젝트는 anon key)를 사용하고,
`service_role` 키는 절대로 앱이나 저장소에 넣지 마세요. 앱에서 접근하는 테이블에는 Row Level Security(RLS)
정책을 설정해야 합니다. 키가 설정되면 앱 시작 시 Supabase client를 초기화하며,
초기화된 client는 `SupabaseService.client`로 접근합니다.

### Supabase 데이터 준비

1. 새 프로젝트라면 Supabase Dashboard > SQL Editor에서 [supabase/schema.sql](supabase/schema.sql)을 실행합니다.
   (`food_groups`, `foods`, `regions`, `food_seasons`, `food_regions` 테이블과 읽기 전용 RLS 정책 생성 · 데이터는 없음)
   운영 DB에 반영된 변경 이력은 `supabase/migrations/`, 데이터 정제 기록은 `supabase/data_*.sql`에 있습니다.
2. 앱은 시작할 때 `foods`를 큰 분류(`food_groups`)·제철 월(`food_seasons`)·지역(`food_regions` → `regions`)과
   함께 한 번에 받아오고, 날짜·카테고리 필터는 앱 안에서 처리합니다. 검색 결과는 큰 분류별 폴더로 묶입니다.
3. 키가 없거나, 연결에 실패하거나, 테이블이 비어 있으면 `lib/data/local_foods.dart`의 기본 데이터를 사용합니다.
   현재 어떤 데이터를 쓰는지는 MY 화면에서 확인할 수 있습니다.
4. 빈 DB에 데이터를 채우려면 schema.sql 다음에 [supabase/seed.sql](supabase/seed.sql)을 실행합니다.
   테이블별 원본은 `supabase/data/*.csv`에 있습니다.

### 데이터 스냅샷 갱신

운영 DB 데이터를 고쳤으면 레포의 CSV·seed도 같이 갱신해서 커밋합니다.
`env.json`의 Supabase 키로 공개 테이블을 읽어오며, 추가 설치는 필요 없습니다.

```powershell
python scripts/export_data.py
git add supabase/data supabase/seed.sql
git commit -m "data: DB 스냅샷 갱신"
```

`profiles`(사용자 정보)는 내보내지 않습니다.

## 폴더 구조

```
lib/
  main.dart               앱 시작
  theme.dart              색상·테마
  models/food_spot.dart   제철 음식 모델 + 필터 함수
  data/                   Supabase 조회(food_repository) + 기본 데이터(local_foods)
  screens/                홈 / 캘린더 / 지도 / MY 화면과 공통 상태(home_shell)
  widgets/                공용 위젯 (주간 날짜 선택, 지도 마커, 상세 시트 등)
  utils/dates.dart        날짜 계산 유틸
supabase/schema.sql       DB 스키마 + RLS (현재 운영 DB 구조)
supabase/migrations/      운영 DB 변경 이력
supabase/data/            테이블별 데이터 CSV (scripts/export_data.py로 생성)
supabase/seed.sql         빈 DB에 데이터를 채우는 INSERT문 (같은 스크립트로 생성)
```

## 테스트

```powershell
flutter analyze
flutter test
```

## 👥 팀원

> **FE - 캘린더/지도/기획/디자인 : 김동욱, 윤대한**

> **BE - 백엔드 API : 이유찬, 전재호**

> **BE - 데이터 구축 : 강민석**

> **PM - 전재호**
