class GoogleAuthConfig {
  const GoogleAuthConfig._();

  static const String serverClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );

  static String? get initializationServerClientId {
    final value = serverClientId.trim();
    return value.isEmpty ? null : value;
  }
}
