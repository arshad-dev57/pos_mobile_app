import '../core/network/api_client.dart';
import '../models/auth_models.dart';

class PickedAuth {
  final String token;
  final String refreshToken;
  final Map<String, dynamic>? user;

  const PickedAuth({
    required this.token,
    required this.refreshToken,
    required this.user,
  });
}

/// Auth and company API calls mirroring `accounting-desktop/src/backend-api.cjs`.
class BackendApiService {
  BackendApiService._();
  static final BackendApiService instance = BackendApiService._();

  final ApiClient _api = ApiClient.instance;

  Future<ApiResponse<Map<String, dynamic>>> login(
    String email,
    String password,
  ) {
    // Same as accounting-desktop: password-only login (directLogin: true).
    return _api.postPublic('/api/users/login', {
      'email': email,
      'password': password,
      'directLogin': true,
      'client': 'desktop',
    });
  }

  PickedAuth pickAuth(Map<String, dynamic>? body) {
    final root = body ?? const <String, dynamic>{};
    final nested = root['data'] is Map
        ? Map<String, dynamic>.from(root['data'] as Map)
        : const <String, dynamic>{};

    final token = (root['token'] ??
            root['accessToken'] ??
            nested['token'] ??
            nested['accessToken'] ??
            '')
        .toString()
        .trim();

    final refreshToken =
        (root['refreshToken'] ?? nested['refreshToken'] ?? '')
            .toString()
            .trim();

    final rawUser = root['user'] ?? nested['user'];
    final user = rawUser is Map
        ? Map<String, dynamic>.from(rawUser)
        : null;

    return PickedAuth(
      token: token,
      refreshToken: refreshToken,
      user: user,
    );
  }

  Future<Map<String, dynamic>?> getMe(
    String accessToken, {
    String? companyId,
  }) async {
    final res = await _api.authRequest(
      accessToken,
      'GET',
      '/api/users/me',
      companyIdOverride: companyId ?? '',
      unwrapData: false,
    );
    if (!res.success || res.data is! Map) return null;
    final map = Map<String, dynamic>.from(res.data as Map);
    final raw = map['user'] ?? map['data'];
    if (raw is Map) {
      return Map<String, dynamic>.from(raw);
    }
    return null;
  }

  Future<CompanyListResult> listMyCompanies(String accessToken) async {
    final res = await _api.authRequest(
      accessToken,
      'GET',
      '/api/companies/mine',
      companyIdOverride: '',
      unwrapData: false,
    );
    if (!res.success || res.data is! Map) {
      return CompanyListResult(
        success: false,
        message: res.message.isNotEmpty ? res.message : 'Failed to load companies',
      );
    }

    final root = Map<String, dynamic>.from(res.data as Map);
    final payload = root['data'] is Map
        ? Map<String, dynamic>.from(root['data'] as Map)
        : root;

    final rawList = payload['companies'];
    final companies = rawList is List
        ? rawList
            .whereType<Map>()
            .map((e) => CompanyOption.fromJson(Map<String, dynamic>.from(e)))
            .where((c) => c.id.isNotEmpty)
            .toList()
        : <CompanyOption>[];

    final preferred = (payload['preferredCompanyId'] ?? '').toString().trim();
    final active = (payload['activeCompanyId'] ?? '').toString().trim();
    final resolved = preferred.isNotEmpty ? preferred : active;

    return CompanyListResult(
      success: true,
      companies: companies,
      activeCompanyId: resolved,
      preferredCompanyId: resolved,
    );
  }

  Future<ApiResponse<dynamic>> setPrimaryCompany(
    String accessToken,
    String companyId,
  ) {
    return _api.authRequest(
      accessToken,
      'PUT',
      '/api/companies/active',
      companyIdOverride: companyId,
      body: {'companyId': companyId},
    );
  }
}

