/// Kakao Maps 설정입니다.
///
/// Kakao Developers의 앱 키 > JavaScript 키를 실행 시
/// `--dart-define=KAKAO_JAVASCRIPT_KEY=...`로 전달하세요.
abstract final class KakaoConfig {
  static const javascriptKey = String.fromEnvironment('KAKAO_JAVASCRIPT_KEY');

  static bool get isConfigured => javascriptKey.isNotEmpty;

  /// 실제 카카오 지도를 쓸지 여부. 테스트에서는 false로 바꿔 간이 지도를 씁니다.
  static bool useLiveMap = isConfigured;
}
