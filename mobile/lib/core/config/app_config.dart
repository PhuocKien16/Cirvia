class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080/api/v1',
  );

  static const String dataMode = String.fromEnvironment(
    'DATA_MODE',
    defaultValue: 'mock', // 'api' or 'mock'
  );

  static bool get isMockMode => dataMode.toLowerCase() == 'mock';
}
