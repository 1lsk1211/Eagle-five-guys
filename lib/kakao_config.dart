/// Kakao Maps 설정입니다.
///
/// Kakao Developers의 앱 키 > JavaScript 키를 아래 값에 입력하세요.
/// 실제 운영 앱에서는 이 파일을 저장소에 올리지 않도록 관리하는 편이 좋습니다.
abstract final class KakaoConfig {
  static const javascriptKey = String.fromEnvironment(
    'KAKAO_JAVASCRIPT_KEY',
  );

  static bool get isConfigured =>
      javascriptKey.isNotEmpty && !javascriptKey.startsWith('여기에_');

  static bool useLiveMap = isConfigured;
}
