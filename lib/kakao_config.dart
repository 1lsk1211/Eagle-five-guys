/// 카카오 지도 설정
///
/// Kakao Developers의 JavaScript 키를 실행할 때
/// `--dart-define=KAKAO_JAVASCRIPT_KEY=...`로 넘김
abstract final class KakaoConfig {
  static const javascriptKey = String.fromEnvironment('KAKAO_JAVASCRIPT_KEY');

  static bool get isConfigured => javascriptKey.isNotEmpty;

  /// 실제 카카오 지도를 쓸지. 테스트에선 false로 바꿔 간이 지도 사용
  static bool useLiveMap = isConfigured;
}
