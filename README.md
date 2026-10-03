# Eagle-five-guys — 제철밥상

지역별 제철 농·수산물을 달력과 지도에서 확인하는 Flutter 앱입니다. 지도에서
산지별 음식을 탐색하고, 음식 핀을 선택해 제철 정보를 확인할 수 있습니다.

## 주요 기능

- 대한민국 지도에서 지역별 제철 음식 탐색
- 음식 종류별 지도 필터와 제철 음식 마커
- 날짜 선택과 한 달 전체를 볼 수 있는 월간 캘린더
- 제철 음식 상세 정보와 지역 정보
- 홈, 캘린더, 지도, MY 화면

## 기술 스택

- Flutter / Dart
- Kakao Maps JavaScript SDK (`kakao_map_plugin`)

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

1. Supabase Dashboard > SQL Editor에서 [supabase/schema.sql](supabase/schema.sql)을 실행합니다.
   (`foods`, `food_spots` 테이블, 읽기 전용 RLS 정책, 시드 데이터 생성 · 시드는 한 번만 실행)
2. 앱은 시작할 때 `food_spots` + `foods`를 한 번에 받아오고, 날짜·카테고리 필터는 앱 안에서 처리합니다.
3. 키가 없거나, 연결에 실패하거나, 테이블이 비어 있으면 `lib/data/local_foods.dart`의 기본 데이터를 사용합니다.
   현재 어떤 데이터를 쓰는지는 MY 화면에서 확인할 수 있습니다.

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
supabase/schema.sql       DB 스키마 + RLS + 시드 데이터
```

## 테스트

```powershell
flutter analyze
flutter test
```

## 팀

- FE — 캘린더 / 지도 / 기획 / 디자인: 김동욱, 윤대한
- BE — 백엔드 API: 이유찬, 전재호
- BE — 데이터 구축: 강민석
- PM: 전재호
