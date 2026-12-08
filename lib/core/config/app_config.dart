/// Application environment & API configuration.
/// Mirrors `accounting-desktop/src/config.cjs`.
class AppConfig {
  AppConfig._();

  static const String defaultApiUrl =
      'https://bisonstechsbackend-production-e21d6ff9.up.railway.app';

  static const String _envApiUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: '',
  );

  static String stripSlash(String? url) {
    final raw = (url ?? '').trim();
    return raw.replaceAll(RegExp(r'/+$'), '');
  }

  /// Local backend is plain HTTP — https://localhost causes TLS handshake errors.
  static String normalizeLocalApiUrl(String? url) {
    final raw = stripSlash(url);
    if (raw.isEmpty) return raw;
    try {
      final uri = Uri.parse(raw);
      final host = uri.host.toLowerCase();
      final isLocal =
          host == 'localhost' || host == '127.0.0.1' || host == '::1';
      if (isLocal && uri.scheme == 'https') {
        return stripSlash(uri.replace(scheme: 'http').toString());
      }
    } catch (_) {
      // Keep as-is if unparseable
    }
    return raw;
  }

  static String resolveApiUrl() {
    final fromEnv = normalizeLocalApiUrl(_envApiUrl);
    if (fromEnv.isNotEmpty) return fromEnv;
    return defaultApiUrl;
  }
}

