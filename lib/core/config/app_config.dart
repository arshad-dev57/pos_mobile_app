
class AppConfig {
  AppConfig._();

  /// Local backend (nodemon on this machine).
  static const String localApiUrl = 'http://localhost:5000';

  /// Live Railway backend — uncomment this and comment [localApiUrl] to switch.
  // static const String liveApiUrl =
  //     'https://accountbackend-production-eaf5.up.railway.app';

  // Live:
  // static const String defaultApiUrl = liveApiUrl;

  // Local:
  static const String defaultApiUrl = localApiUrl;


  static const String _envApiUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: '',
  );

  static String stripSlash(String? url) {
    final raw = (url ?? '').trim();
    return raw.replaceAll(RegExp(r'/+$'), '');
  }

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

