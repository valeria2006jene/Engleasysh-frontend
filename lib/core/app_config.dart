class AppConfig {
  static const String _configuredBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://engleasysh-api.onrender.com',
  );

  static String get baseUrl =>
      _configuredBaseUrl.replaceAll(RegExp(r'/$'), '');
}