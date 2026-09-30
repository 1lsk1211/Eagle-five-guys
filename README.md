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

```powershell
flutter pub get
flutter run -d <device-id> --dart-define=KAKAO_JAVASCRIPT_KEY=<JavaScript-key>
```

키 없이 실행하면 카카오 지도 대신 프로토타입 지도 화면을 사용합니다.
Kakao Developers에서 앱의 Android 패키지명 및 iOS Bundle ID를 플랫폼에 등록해야
실제 앱에서 지도가 표시됩니다. 키는 소스 코드에 저장하지 말고 개발 환경이나
빌드 비밀값으로 전달하세요.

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
