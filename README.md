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
   (`food_groups`, `foods`, `regions`, `food_seasons`, `food_regions` 테이블과 읽기 전용 RLS 정책,
   로그인용 `profiles` 테이블과 함수 생성 · 데이터는 없음)
   운영 DB에 반영된 변경 이력은 `supabase/migrations/`, 데이터 정제 기록은 `supabase/data_*.sql`에 있습니다.
   운영 데이터까지 똑같이 넣으려면 이어서 [supabase/seed.sql](supabase/seed.sql)을 실행합니다(회원 정보 제외).
2. 앱은 처음 실행할 때 `foods`를 큰 분류(`food_groups`)·제철 월(`food_seasons`)·지역(`food_regions` → `regions`)과
   함께 한 번에 받아 폰에 저장합니다. 다음부터는 저장본으로 바로 띄우고, `food_data_version`의 숫자가
   바뀌었을 때만(데이터 표를 고치면 트리거가 올림) 다시 받습니다. 날짜·카테고리 필터는 앱 안에서 처리하고,
   검색 결과는 큰 분류별 폴더로 묶입니다.
3. 키가 없거나, 연결에 실패하거나, 테이블이 비어 있으면 `lib/data/local_foods.dart`의 기본 데이터를 사용합니다.
   현재 어떤 데이터를 쓰는지는 MY 화면에서 확인할 수 있습니다.

### AI 셰프 (Supabase Edge Function)

AI 메뉴 추천은 앱이 NVIDIA API를 직접 부르지 않고 Supabase Edge Function
[`supabase/functions/ai-chef`](supabase/functions/ai-chef/index.ts)을 거칩니다.
`env.json`에 넣은 값은 APK 안에 그대로 들어가 누구나 꺼낼 수 있어서, NVIDIA API 키는 서버에만 둡니다.
앱 쪽에는 Supabase 설정만 있으면 됩니다.

처음 한 번(또는 함수를 고쳤을 때) 배포합니다. [Supabase CLI](https://supabase.com/docs/guides/cli)는 `npx`로 바로 쓸 수 있습니다.

```powershell
npx supabase login
npx supabase link --project-ref <프로젝트 ref>   # Dashboard URL의 /project/<ref>
npx supabase secrets set NVIDIA_API_KEY=nvapi-...
npx supabase functions deploy ai-chef
```

[supabase/config.toml](supabase/config.toml)에 `verify_jwt = false`가 들어 있어 로그인하지 않은 사용자도 AI 셰프를 쓸 수 있습니다
(전에 쓰던 `--no-verify-jwt` 옵션과 같은 효과).
대신 함수가 요청 크기(식재료 40개, 대화 6턴, 답변 1500토큰)를 서버에서 제한합니다.
모델을 바꾸려면 `npx supabase secrets set NVIDIA_MODEL=...`을 설정합니다.

### AI 영양 식단 (Supabase Edge Function `meal-recommend`)

"제철 식단 짜기"는 `meal-recommend` 함수 하나만 부릅니다. 함수가 AI(`meal-plan`)로 메뉴를 받고,
성분표로 영양을 계산해 내 한 끼 목표와 비교합니다. 로그인하지 않아도 되게 폰의 내 정보와 취향을
요청마다 같이 보냅니다(서버에 저장하지 않음). 요청·응답 모양은 [docs/meal_plan_contract.md](docs/meal_plan_contract.md)에 있습니다.
인터넷이 없거나 내 정보가 없으면 앱 안 예시 계산기로 대신 보여줍니다.

### DB 변경 반영

스키마를 바꿀 때는 `supabase/migrations/`에 파일을 추가하고 운영 DB에 올립니다.
이 CLI 버전은 기본 대상이 로컬 DB라서 `--remote`가 필요합니다.

```powershell
npx supabase db push --remote --dry-run   # 올라갈 파일 확인
npx supabase db push --remote
```

`schema.sql`도 같이 고쳐 두면 새 프로젝트를 만들 때 바로 같은 구조가 됩니다.
`supabase config push`는 쓰지 마세요(Auth 설정이 CLI 기본값으로 덮어써질 수 있음).

### 보안 메모

- 앱(publishable key)은 데이터 테이블을 **읽기만** 할 수 있습니다. 로그인한 사용자는 본인 행만
  읽고 쓸 수 있습니다(`profiles` 수정, `user_body` 내 정보, `meal_feedback` 👍/👎 기록).
  새 테이블을 만들면 Supabase 기본값으로 anon에게 모든 권한이 열리므로 RLS와 권한을 직접 정리하세요.
- `foods.is_visible = false`인 품목은 RLS로 앱·API에서 숨겨집니다(대시보드에서는 보임).
- `email_for_username`은 로그인 전에 불러야 해서 anon도 호출할 수 있습니다. 아이디를 알면 이메일을 알 수 있는데,
  과제용이라 허용했습니다(Security Advisor 경고 2건은 이 때문).
- 유출 비밀번호 검사(Leaked Password Protection)는 Pro 플랜 기능이라 꺼져 있습니다(Free 플랜).
  대신 비밀번호는 최소 8자입니다(앱 검증 + Dashboard > Authentication > Sign In / Providers > Email의 Minimum password length, 현재 8).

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
supabase/seed.sql         운영 데이터 (회원 정보 제외)
supabase/functions/       Edge Function (ai-chef)
supabase/config.toml      CLI 설정 (함수 JWT 설정만)
```

## 출시 빌드 (Android)

1. **업로드 키 만들기 (한 사람만, 처음 한 번).** Android Studio에 들어 있는 `keytool`을 씁니다.

   ```powershell
   mkdir $HOME\keys
   & "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkey -v `
     -keystore $HOME\keys\jecheolbapsang-upload.jks -storetype JKS `
     -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

   이 `.jks` 파일과 비밀번호를 잃어버리면 스토어 업데이트가 막히므로 따로 백업합니다(git에는 올리지 않음).
2. `android/key.properties.example`을 `android/key.properties`로 복사해 비밀번호와 경로를 채웁니다.
   이 파일이 없으면 release 빌드도 디버그 키로 서명됩니다(테스트용으로는 그대로 써도 됩니다).
3. 빌드합니다. 버전은 `pubspec.yaml`의 `version: 1.0.0+1`(이름+빌드 번호)을 올려서 관리합니다.

   ```powershell
   flutter build appbundle --release --dart-define-from-file=env.json   # 플레이스토어 업로드용 .aab
   flutter build apk --release --dart-define-from-file=env.json         # 직접 나눠 줄 .apk
   ```

   결과물은 `build/app/outputs/bundle/release/app-release.aab`, `build/app/outputs/flutter-apk/app-release.apk`입니다.
4. 실제 폰에 release APK를 설치해 지도·로그인·AI 셰프가 되는지 확인합니다.

패키지명은 `com.eaglefiveguys.jecheolbapsang`, 앱 아이콘 원본은 `assets/icon/`에 있습니다.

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
