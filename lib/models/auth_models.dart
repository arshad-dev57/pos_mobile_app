/// Auth, company, and API response models mirroring `accounting-desktop`.
class AuthSession {
  final String accessToken;
  final String refreshToken;
  final int? expiresAtMs;
  final Map<String, dynamic>? user;
  final String activeCompanyId;
  final int savedAtMs;

  const AuthSession({
    required this.accessToken,
    this.refreshToken = '',
    this.expiresAtMs,
    this.user,
    this.activeCompanyId = '',
    required this.savedAtMs,
  });

  AuthSession copyWith({
    String? accessToken,
    String? refreshToken,
    int? expiresAtMs,
    Map<String, dynamic>? user,
    String? activeCompanyId,
    int? savedAtMs,
  }) {
    return AuthSession(
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      expiresAtMs: expiresAtMs ?? this.expiresAtMs,
      user: user ?? this.user,
      activeCompanyId: activeCompanyId ?? this.activeCompanyId,
      savedAtMs: savedAtMs ?? this.savedAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'expiresAt': expiresAtMs,
        'user': user,
        'activeCompanyId': activeCompanyId,
        'savedAt': savedAtMs,
      };

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    final rawExp = json['expiresAt'];
    int? expMs;
    if (rawExp is num && rawExp > 0) {
      expMs = rawExp.toInt();
    } else if (rawExp is String) {
      expMs = int.tryParse(rawExp);
    }

    final rawSaved = json['savedAt'];
    int savedMs = DateTime.now().millisecondsSinceEpoch;
    if (rawSaved is num && rawSaved > 0) {
      savedMs = rawSaved.toInt();
    }

    final userMap = json['user'] is Map
        ? Map<String, dynamic>.from(json['user'] as Map)
        : null;

    final companyFromUser = (userMap?['companyId'] ?? '').toString().trim();

    return AuthSession(
      accessToken: (json['accessToken'] ?? '').toString().trim(),
      refreshToken: (json['refreshToken'] ?? '').toString().trim(),
      expiresAtMs: expMs,
      user: userMap,
      activeCompanyId:
          (json['activeCompanyId'] ?? companyFromUser).toString().trim(),
      savedAtMs: savedMs,
    );
  }
}

class CompanyOption {
  final String id;
  final String name;
  final String logo;
  final String email;
  final String businessType;
  final String posMode;
  final bool isPrimary;
  final Map<String, dynamic> raw;

  const CompanyOption({
    required this.id,
    required this.name,
    this.logo = '',
    this.email = '',
    this.businessType = '',
    this.posMode = 'retail',
    this.isPrimary = false,
    this.raw = const {},
  });

  factory CompanyOption.fromJson(Map<String, dynamic> json) {
    final rawMode = (json['posMode'] ?? 'retail').toString().toLowerCase().trim();
    return CompanyOption(
      id: (json['id'] ?? json['_id'] ?? '').toString().trim(),
      name: (json['name'] ?? 'Company').toString(),
      logo: (json['logo'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      businessType: (json['businessType'] ?? '').toString(),
      posMode: rawMode == 'restaurant' || rawMode == 'optical' ? rawMode : 'retail',
      isPrimary: json['isPrimary'] == true,
      raw: Map<String, dynamic>.from(json),
    );
  }

  Map<String, dynamic> toJson() => {
        ...raw,
        'id': id,
        'name': name,
        'logo': logo,
        'email': email,
        'businessType': businessType,
        'posMode': posMode,
        'isPrimary': isPrimary,
      };
}

class ApiResponse<T> {
  final bool success;
  final int? status;
  final String? code;
  final bool retryable;
  final String message;
  final T? data;

  const ApiResponse({
    required this.success,
    this.status,
    this.code,
    this.retryable = false,
    this.message = '',
    this.data,
  });
}

class CompanyListResult {
  final bool success;
  final String message;
  final List<CompanyOption> companies;
  final String activeCompanyId;
  final String preferredCompanyId;

  const CompanyListResult({
    required this.success,
    this.message = '',
    this.companies = const [],
    this.activeCompanyId = '',
    this.preferredCompanyId = '',
  });
}

class SessionAccessResult {
  final bool ok;
  final String code;
  final String message;
  final bool offline;
  final Map<String, dynamic>? data;

  const SessionAccessResult({
    required this.ok,
    required this.code,
    this.message = '',
    this.offline = false,
    this.data,
  });
}

