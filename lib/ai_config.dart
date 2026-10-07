/// NVIDIA Build(무료 API) 설정입니다. `env.json`으로 전달합니다.
abstract final class AiConfig {
  static const apiKey = String.fromEnvironment('NVIDIA_API_KEY');
  static const model = String.fromEnvironment(
    'NVIDIA_MODEL',
    defaultValue: 'google/gemma-4-31b-it',
  );

  static bool get isConfigured => apiKey.isNotEmpty;
}
