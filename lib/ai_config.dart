/// NVIDIA Build(무료 API) 설정입니다. `env.json`으로 전달합니다.
abstract final class AiConfig {
  static const apiKey = String.fromEnvironment('NVIDIA_API_KEY');
  static const model = String.fromEnvironment(
    'NVIDIA_MODEL',
    defaultValue: 'z-ai/glm-5.3-flash',
  );

  static bool get isConfigured => apiKey.isNotEmpty;
}
