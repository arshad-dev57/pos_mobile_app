import 'package:bisonstechs_pos_mobile/services/print_preference_service.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/database/local_db.dart';
import '../core/database/master_sqlite_db.dart';
import '../core/permissions/pos_page_permissions.dart';
import '../core/storage/auth_store.dart';
import '../models/auth_models.dart';
import '../services/backend_api_service.dart';
import '../services/pos_api_service.dart';
import '../services/master_sync_service.dart';
import '../services/pos_data_service.dart';

enum LoginOutcome {
  failed,
  needsCompany,
  openShift,
  openPos,
}

class AuthActionResult {
  final bool success;
  final LoginOutcome outcome;
  final String message;
  final String? code;
  final String companyId;
  final List<CompanyOption> companies;

  const AuthActionResult({
    required this.success,
    required this.outcome,
    this.message = '',
    this.code,
    this.companyId = '',
    this.companies = const [],
  });
}

class PendingLoginState {
  final String token;
  final String refreshToken;
  final Map<String, dynamic> user;
  final List<CompanyOption> companies;
  final String activeCompanyId;

  const PendingLoginState({
    required this.token,
    required this.refreshToken,
    required this.user,
    required this.companies,
    required this.activeCompanyId,
  });
}

/// Auth & session controller mirroring `accounting-desktop/src/main.cjs` auth/scope flow.
class AuthController extends ChangeNotifier {
  AuthController._();
  static final AuthController instance = AuthController._();

  final AuthStore _authStore = AuthStore.instance;
  final BackendApiService _backendApi = BackendApiService.instance;
  final PosApiService _posApi = PosApiService.instance;
  final LocalDb _localDb = LocalDb.instance;
  final MasterSqliteDb _masterSqlite = MasterSqliteDb.instance;

  bool _isLoading = false;
  String? _errorMessage;
  AuthSession? _session;
  PendingLoginState? _pendingLogin;
  Map<String, dynamic>? _activeShift;
  String _rememberedEmail = '';

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  AuthSession? get session => _session;
  PendingLoginState? get pendingLogin => _pendingLogin;
  Map<String, dynamic>? get activeShift => _activeShift;
  String get rememberedEmail => _rememberedEmail;
  Map<String, dynamic>? get currentUser => _session?.user;
  String get activeCompanyId =>
      resolveCompanyId(_session?.user, _session);

  bool get canOpenProfile => canViewPosPage(PosPagePermissions.profile);

  String? get profilePhotoKey {
    final id = _currentUserId(currentUser);
    if (id.isEmpty) return null;
    return 'profilePhoto.${Uri.encodeComponent(activeCompanyId)}.${Uri.encodeComponent(id)}';
  }

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  Future<void> loadRememberedEmail() async {
    _rememberedEmail = (await _authStore.getRememberedEmail()) ?? '';
    notifyListeners();
  }

  // ─── Scope & User Helpers (same as main.cjs) ───────────────────────────────

  String resolveCompanyId(Map<String, dynamic>? user, [AuthSession? session]) {
    final sId = (session?.activeCompanyId ?? '').trim();
    if (sId.isNotEmpty) return sId;
    if (user == null) return '';
    final companyMap = user['company'] is Map
        ? Map<String, dynamic>.from(user['company'] as Map)
        : null;
    final candidates = [
      user['activeCompanyId'],
      user['companyId'],
      companyMap?['id'],
      companyMap?['_id'],
    ];
    for (final c in candidates) {
      final s = (c ?? '').toString().trim();
      if (s.isNotEmpty) return s;
    }
    return '';
  }

  bool isAdminUser(Map<String, dynamic>? user) {
    if (user == null) return false;
    final role = (user['role'] ?? '').toString().toLowerCase().trim();
    return role == 'admin' ||
        role == 'owner' ||
        role == 'superadmin' ||
        role == 'company_admin' ||
        user['isLocationAdmin'] == true;
  }

  /// Resolves the active company POS mode (`'retail'`, `'restaurant'`, or `'optical'`),
  /// mirroring `resolvePosMode(user)` in `accounting-desktop/src/main.cjs`.
  String resolvePosMode([Map<String, dynamic>? user]) {
    final u = user ?? _session?.user;
    if (u == null) return 'retail';
    final company = u['company'] is Map ? u['company'] as Map : null;
    final raw = (u['posMode'] ?? company?['posMode'] ?? 'retail')
        .toString()
        .toLowerCase()
        .trim();
    if (raw == 'restaurant' || raw == 'optical') return raw;
    return 'retail';
  }

  bool get isRestaurantPos => resolvePosMode() == 'restaurant';

  bool get isOpticalPos => resolvePosMode() == 'optical';

  String get posModeLabel {
    switch (resolvePosMode()) {
      case 'optical':
        return 'Optical';
      case 'restaurant':
        return 'Restaurant';
      default:
        return 'Retail';
    }
  }

  bool isKitchenUser([Map<String, dynamic>? user]) {
    final u = user ?? _session?.user;
    if (u == null) return false;
    return (u['role'] ?? '').toString().toLowerCase().trim() == 'kitchen';
  }

  bool isManagerUser([Map<String, dynamic>? user]) {
    final u = user ?? _session?.user;
    if (u == null) return false;
    final role = (u['role'] ?? '').toString().toLowerCase().trim();
    return isAdminUser(u) || role == 'manager';
  }

  /// Page keys granted to the signed-in user (`canView`).
  Set<String> grantedPosPages([Map<String, dynamic>? user]) {
    final u = user ?? _session?.user;
    return PosPagePermissions.grantedPagesFromUser(u);
  }

  /// Admin / owner / manager see every POS page.
  /// Others need an explicit `pos-*` permission (or legacy `pos` / `pos-register`).
  /// Users with **no** permission rows keep a safe cashier default so existing
  /// accounts are not locked out until admin re-allots.
  bool canViewPosPage(String page, [Map<String, dynamic>? user]) {
    final u = user ?? _session?.user;
    if (u == null) return false;
    if (page.trim().toLowerCase() == PosPagePermissions.profile) {
      return isAdminUser(u) ||
          grantedPosPages(u).contains(PosPagePermissions.profile);
    }
    if (isAdminUser(u) || isManagerUser(u)) return true;
    final key = page.trim().toLowerCase();
    if (key.isEmpty) return false;
    final granted = grantedPosPages(u);
    if (granted.isEmpty) {
      return PosPagePermissions.defaultCashierPages().contains(key);
    }
    return granted.contains(key);
  }

  bool canViewNavIndex(int index, [Map<String, dynamic>? user]) {
    final perm = PosPagePermissions.byNavIndex(index);
    if (perm == null) return true;
    return canViewPosPage(perm.page, user);
  }

  String _currentUserId(Map<String, dynamic>? user) {
    if (user == null) return '';
    return (user['id'] ?? user['_id'] ?? user['userId'] ?? '').toString().trim();
  }

  List<String>? getUserLocationIds(Map<String, dynamic>? user) {
    if (user == null) return const [];
    if (isAdminUser(user)) return null;
    final rawIds = user['locationIds'];
    if (rawIds is List && rawIds.isNotEmpty) {
      return rawIds.map((e) => e.toString()).toList();
    }
    final rawLocs = user['locations'];
    if (rawLocs is List && rawLocs.isNotEmpty) {
      return rawLocs
          .whereType<Map>()
          .map((l) => (l['id'] ?? l['_id'] ?? '').toString())
          .where((id) => id.isNotEmpty)
          .toList();
    }
    return null; // No warehouse assignment = company-wide access
  }

  List<Map<String, dynamic>> filterLocationsForUser(
    Map<String, dynamic>? user,
    List<Map<String, dynamic>> list,
  ) {
    final allowed = getUserLocationIds(user);
    if (allowed == null) return list;
    if (allowed.isEmpty) return const [];
    final set = allowed.toSet();
    return list
        .where((l) => set.contains((l['id'] ?? l['_id'] ?? '').toString()))
        .toList();
  }

  String _getUserAssignedTerminalId(Map<String, dynamic>? user) {
    if (user == null) return '';
    return (user['assignedTerminalId'] ?? user['assigned_terminal_id'] ?? '')
        .toString()
        .trim();
  }

  List<Map<String, dynamic>> filterTerminalsForUser(
    Map<String, dynamic>? user,
    List<Map<String, dynamic>> list,
  ) {
    final assignedTerminalId = _getUserAssignedTerminalId(user);
    if (assignedTerminalId.isNotEmpty && !isAdminUser(user)) {
      return list
          .where((t) => (t['id'] ?? '').toString() == assignedTerminalId)
          .toList();
    }

    final allowed = getUserLocationIds(user);
    if (allowed == null) return list;
    if (allowed.isEmpty) {
      return list.where((t) {
        final loc = t['location'] is Map ? t['location'] as Map : null;
        final locId = (t['locationId'] ?? loc?['id'] ?? '').toString().trim();
        return locId.isEmpty;
      }).toList();
    }
    final set = allowed.toSet();
    return list.where((t) {
      final loc = t['location'] is Map ? t['location'] as Map : null;
      final locId = (t['locationId'] ?? loc?['id'] ?? '').toString().trim();
      return locId.isEmpty || set.contains(locId);
    }).toList();
  }

  // ─── Startup Session Restore ───────────────────────────────────────────────

  Future<LoginOutcome> restoreSession() async {
    await _localDb.initialize();
    await loadRememberedEmail();

    final valid = await _authStore.getValidSession();
    if (valid == null || valid.user == null) {
      return LoginOutcome.failed;
    }

    final companyId = resolveCompanyId(valid.user, valid);
    if (companyId.isEmpty) {
      // Partial session without company — check if companies can be listed
      final listed = await _backendApi.listMyCompanies(valid.accessToken);
      if (listed.success && listed.companies.isNotEmpty) {
        _pendingLogin = PendingLoginState(
          token: valid.accessToken,
          refreshToken: valid.refreshToken,
          user: valid.user!,
          companies: listed.companies,
          activeCompanyId: listed.activeCompanyId,
        );
        _session = valid;
        notifyListeners();
        if (listed.companies.length > 1) {
          return LoginOutcome.needsCompany;
        }
        final res = await bindCompanyAndOpenPos(
          valid.accessToken,
          valid.refreshToken,
          valid.user!,
          listed.companies.first,
        );
        return res.outcome;
      }
      return LoginOutcome.failed;
    }

    _session = valid;
    _posApi.setActiveCompanyId(companyId);
    await _switchLocalDataForCompany(valid.user!);

    final access = await validateSessionAccess(valid.accessToken);
    if (!access.ok) {
      await _authStore.clearSession();
      _session = null;
      _errorMessage = access.message;
      notifyListeners();
      return LoginOutcome.failed;
    }

    // Refresh user profile if posMode is missing (e.g. older cached session)
    var activeUser = valid.user!;
    final companyMap = activeUser['company'] is Map ? activeUser['company'] as Map : null;
    if (activeUser['posMode'] == null && companyMap?['posMode'] == null && !access.offline) {
      final enriched = await _enrichUserProfile(
        activeUser,
        valid.accessToken,
        companyId: companyId,
      );
      if (enriched['posMode'] != null ||
          (enriched['company'] is Map && (enriched['company'] as Map)['posMode'] != null)) {
        activeUser = enriched;
        final updatedSession = valid.copyWith(user: activeUser);
        _session = updatedSession;
        await _authStore.writeSession(updatedSession);
      }
    }

    // Refresh caches first, hydrate shift, then catalog with location stock.
    unawaited(_refreshScopedCatalogCaches(valid.accessToken, activeUser));

    final shift = await _hydrateShiftFromServer(valid.accessToken, activeUser);
    final locId = _locationIdFromShift(shift);
    await _syncCatalogAfterLogin(
      valid.accessToken,
      online: !access.offline,
      locationId: locId,
    );
    if (shift != null && shift['status'] == 'Open') {
      return LoginOutcome.openPos;
    }
    return LoginOutcome.openShift;
  }

  // ─── Login Flow (mirrors ipcMain.handle('auth:login')) ─────────────────────

  Future<AuthActionResult> login({
    required String email,
    required String password,
    bool rememberMe = false,
  }) async {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty || password.length < 6) {
      const msg = 'Enter a valid email and password (min 6 characters).';
      _errorMessage = msg;
      notifyListeners();
      return const AuthActionResult(
        success: false,
        outcome: LoginOutcome.failed,
        message: msg,
      );
    }

    _errorMessage = null;
    _setLoading(true);
    try {
      if (rememberMe) {
        await _authStore.saveRememberedEmail(trimmedEmail);
        _rememberedEmail = trimmedEmail;
      } else {
        await _authStore.saveRememberedEmail('');
        _rememberedEmail = '';
      }

      final result = await _backendApi.login(trimmedEmail, password);
      if (!result.success || result.data == null) {
        final msg =
            result.message.isNotEmpty ? result.message : 'Invalid email or password';
        _errorMessage = msg;
        return AuthActionResult(
          success: false,
          outcome: LoginOutcome.failed,
          message: msg,
          code: result.code,
        );
      }

      return await _completeLoginAndOpenPos(result.data!);
    } catch (err) {
      final msg = 'Network error: $err';
      _errorMessage = msg;
      return AuthActionResult(
        success: false,
        outcome: LoginOutcome.failed,
        message: msg,
      );
    } finally {
      _setLoading(false);
    }
  }

  Future<AuthActionResult> _completeLoginAndOpenPos(
    Map<String, dynamic> rawBody,
  ) async {
    final picked = _backendApi.pickAuth(rawBody);
    final token = picked.token;
    final refreshToken = picked.refreshToken;
    var user = picked.user;

    if (token.isEmpty) {
      const msg = 'Login succeeded but no token was returned';
      _errorMessage = msg;
      return const AuthActionResult(
        success: false,
        outcome: LoginOutcome.failed,
        message: msg,
      );
    }

    user ??= await _backendApi.getMe(token);
    if (user == null) {
      const msg = 'Login succeeded but user profile could not be loaded';
      _errorMessage = msg;
      return const AuthActionResult(
        success: false,
        outcome: LoginOutcome.failed,
        message: msg,
      );
    }

    user = await _enrichUserProfile(user, token);

    if (user['locationIds'] is! List && user['locations'] is List) {
      user['locationIds'] = (user['locations'] as List)
          .whereType<Map>()
          .map((l) => (l['id'] ?? l['_id'] ?? '').toString())
          .where((id) => id.isNotEmpty)
          .toList();
    }
    user['isLocationAdmin'] ??= isAdminUser(user);

    // Temporarily clear company header so /companies/mine returns DB preferred company
    _posApi.setActiveCompanyId('');

    var companies = <CompanyOption>[];
    var erpActiveCompanyId = '';
    try {
      final companiesRes = await _backendApi.listMyCompanies(token);
      if (companiesRes.success) {
        companies = companiesRes.companies;
        erpActiveCompanyId = companiesRes.preferredCompanyId.isNotEmpty
            ? companiesRes.preferredCompanyId
            : companiesRes.activeCompanyId;
        if (erpActiveCompanyId == '__all__') erpActiveCompanyId = '';
      }
    } catch (err) {
      debugPrint('[scope] listMyCompanies failed: $err');
    }

    final fallbackCompanyId = resolveCompanyId(user);
    if (companies.isEmpty && fallbackCompanyId.isNotEmpty) {
      final companyMap = user['company'] is Map
          ? Map<String, dynamic>.from(user['company'] as Map)
          : const <String, dynamic>{};
      final bizMap = user['businessDetails'] is Map
          ? Map<String, dynamic>.from(user['businessDetails'] as Map)
          : const <String, dynamic>{};
      companies = [
        CompanyOption.fromJson({
          'id': fallbackCompanyId,
          'name': (companyMap['name'] ?? user['organizationName'] ?? 'Company')
              .toString(),
          'logo': (companyMap['logo'] ?? bizMap['logo'] ?? '').toString(),
          'posMode': companyMap['posMode'] ?? user['posMode'] ?? 'retail',
          'isPrimary': true,
        }),
      ];
      if (erpActiveCompanyId.isEmpty) erpActiveCompanyId = fallbackCompanyId;
    }

    // Multiple companies -> show picker
    if (companies.length > 1) {
      final preferred = companies.firstWhere(
        (c) => c.id == erpActiveCompanyId,
        orElse: () => companies.firstWhere(
          (c) => c.isPrimary,
          orElse: () => companies.first,
        ),
      );
      _pendingLogin = PendingLoginState(
        token: token,
        refreshToken: refreshToken,
        user: user,
        companies: companies,
        activeCompanyId:
            preferred.id.isNotEmpty ? preferred.id : erpActiveCompanyId,
      );
      final partialSession = AuthSession(
        accessToken: token,
        refreshToken: refreshToken,
        user: user,
        activeCompanyId: '',
        savedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
      await _authStore.writeSession(partialSession);
      _session = partialSession;
      notifyListeners();
      return AuthActionResult(
        success: true,
        outcome: LoginOutcome.needsCompany,
        companies: companies,
      );
    }

    // Single company
    final erpActive = companies.where((c) => c.id == erpActiveCompanyId).toList();
    if (erpActive.isNotEmpty) {
      return bindCompanyAndOpenPos(token, refreshToken, user, erpActive.first);
    }
    if (companies.length == 1 && companies.first.id.isNotEmpty) {
      return bindCompanyAndOpenPos(token, refreshToken, user, companies.first);
    }

    const msg = 'No company workspace is assigned to this account.';
    _errorMessage = msg;
    return const AuthActionResult(
      success: false,
      outcome: LoginOutcome.failed,
      message: msg,
    );
  }

  Future<AuthActionResult> selectCompany(String companyId) async {
    final id = companyId.trim();
    if (id.isEmpty) {
      return const AuthActionResult(
        success: false,
        outcome: LoginOutcome.failed,
        message: 'Select a company',
      );
    }

    final pending = _pendingLogin;
    final session = _session ?? await _authStore.getValidSession();
    final token = pending?.token ?? session?.accessToken ?? '';
    final refreshToken = pending?.refreshToken ?? session?.refreshToken ?? '';
    final user = pending?.user ?? session?.user;

    if (token.isEmpty || user == null) {
      return const AuthActionResult(
        success: false,
        outcome: LoginOutcome.failed,
        message: 'Please sign in again',
      );
    }

    _errorMessage = null;
    _setLoading(true);
    try {
      CompanyOption? company = (pending?.companies ?? [])
          .cast<CompanyOption?>()
          .firstWhere((c) => c?.id == id, orElse: () => null);

      if (company == null) {
        final listed = await _backendApi.listMyCompanies(token);
        company = listed.companies
            .cast<CompanyOption?>()
            .firstWhere((c) => c?.id == id, orElse: () => null);
      }
      company ??= CompanyOption(id: id, name: 'Company');

      return await bindCompanyAndOpenPos(token, refreshToken, user, company);
    } finally {
      _setLoading(false);
    }
  }

  Future<AuthActionResult> bindCompanyAndOpenPos(
    String token,
    String refreshToken,
    Map<String, dynamic> user,
    CompanyOption company,
  ) async {
    final companyId = company.id.trim();
    if (companyId.isEmpty) {
      const msg = 'Select a company for this POS session';
      _errorMessage = msg;
      return const AuthActionResult(
        success: false,
        outcome: LoginOutcome.failed,
        message: msg,
      );
    }

    _posApi.setActiveCompanyId(companyId);

    try {
      await _backendApi.setPrimaryCompany(token, companyId);
    } catch (err) {
      debugPrint('[scope] setPrimaryCompany failed: $err');
    }

    final existingCompany = user['company'] is Map
        ? Map<String, dynamic>.from(user['company'] as Map)
        : <String, dynamic>{};

    var boundUser = <String, dynamic>{
      ...user,
      'companyId': companyId,
      'activeCompanyId': companyId,
      'company': {
        ...existingCompany,
        ...company.toJson(),
        if (company.logo.trim().isEmpty &&
            (existingCompany['id'] ?? existingCompany['_id']) == companyId)
          'logo': existingCompany['logo'] ?? '',
        'id': companyId,
      },
      'organizationName': company.name.isNotEmpty
          ? company.name
          : (user['organizationName'] ?? existingCompany['name'] ?? '')
              .toString(),
    };

    boundUser = await _enrichUserProfile(boundUser, token, companyId: companyId);
    final enrichedCompany = boundUser['company'] is Map
        ? Map<String, dynamic>.from(boundUser['company'] as Map)
        : <String, dynamic>{};

    boundUser = <String, dynamic>{
      ...boundUser,
      'companyId': companyId,
      'activeCompanyId': companyId,
      'posMode': company.posMode,
      'company': {
        ...enrichedCompany,
        ...company.toJson(),
        if (company.logo.trim().isEmpty &&
            (enrichedCompany['id'] ?? enrichedCompany['_id']) == companyId)
          'logo': enrichedCompany['logo'] ?? '',
        'id': companyId,
        'posMode': company.posMode,
      },
    };

    final newSession = AuthSession(
      accessToken: token,
      refreshToken: refreshToken,
      user: boundUser,
      activeCompanyId: companyId,
      savedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    await _authStore.writeSession(newSession);
    _session = newSession;
    _pendingLogin = null;

    await _switchLocalDataForCompany(boundUser);
    await _resetActiveShiftForUser(boundUser);

    try {
      if (boundUser['locations'] is List &&
          (boundUser['locations'] as List).isNotEmpty) {
        final locs = (boundUser['locations'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        await _localDb.saveLocations(filterLocationsForUser(boundUser, locs));
      }
      await _refreshScopedCatalogCaches(token, boundUser);
    } catch (err) {
      debugPrint('[pos] scope cache seed failed: $err');
    }

    unawaited(
      _posApi.fetchTaxContext(token).then((taxRes) async {
        if (taxRes.success && taxRes.data is Map) {
          await _localDb.saveTaxContext(
            Map<String, dynamic>.from(taxRes.data as Map),
          );
        }
      }).catchError((err) {
        debugPrint('[pos] tax context fetch failed: $err');
      }),
    );

    final access = await validateSessionAccess(token);
    if (!access.ok) {
      await _authStore.clearSession();
      _session = null;
      _errorMessage = access.message;
      notifyListeners();
      return AuthActionResult(
        success: false,
        outcome: LoginOutcome.failed,
        code: access.code,
        message: access.message,
      );
    }

    // Hydrate shift BEFORE catalog so live warehouse seed gets locationId.
    final existingShift = await _hydrateShiftFromServer(token, boundUser);
    final locId = _locationIdFromShift(existingShift);
    await _syncCatalogAfterLogin(token, online: !access.offline, locationId: locId);
    notifyListeners();
    if (existingShift != null && existingShift['status'] == 'Open') {
      return AuthActionResult(
        success: true,
        outcome: LoginOutcome.openPos,
        companyId: companyId,
      );
    }

    return AuthActionResult(
      success: true,
      outcome: LoginOutcome.openShift,
      companyId: companyId,
    );
  }

  Future<Map<String, dynamic>> _enrichUserProfile(
    Map<String, dynamic> user,
    String token, {
    String? companyId,
  }) async {
    try {
      final me = await _backendApi.getMe(
        token,
        companyId: companyId ?? resolveCompanyId(user),
      );
      if (me == null) return user;
      final userCompany = user['company'] is Map
          ? Map<String, dynamic>.from(user['company'] as Map)
          : <String, dynamic>{};
      final meCompany = me['company'] is Map
          ? Map<String, dynamic>.from(me['company'] as Map)
          : <String, dynamic>{};
      final userBiz = user['businessDetails'] is Map
          ? Map<String, dynamic>.from(user['businessDetails'] as Map)
          : <String, dynamic>{};
      final meBiz = me['businessDetails'] is Map
          ? Map<String, dynamic>.from(me['businessDetails'] as Map)
          : <String, dynamic>{};

      // `/me` does not return permissions — keep login permissions.
      final loginPerms = user['permissions'];
      final mePerms = me['permissions'];
      return <String, dynamic>{
        ...user,
        ...me,
        'permissions': (mePerms is List && mePerms.isNotEmpty)
            ? mePerms
            : loginPerms,
        'company': {...userCompany, ...meCompany},
        'businessDetails': {...userBiz, ...meBiz},
        'organizationName': (me['organizationName'] ??
                user['organizationName'] ??
                meCompany['name'] ??
                '')
            .toString(),
      };
    } catch (err) {
      debugPrint('[scope] enrichUserProfile failed: $err');
      return user;
    }
  }

  Future<void> _switchLocalDataForCompany(Map<String, dynamic> user) async {
    var companyId = resolveCompanyId(user);
    if (companyId.isEmpty) {
      companyId = '_default';
    }
    if (_masterSqlite.isOpenForCompany(companyId) &&
        _localDb.activeCompanyId == companyId) {
      _activeShift = await _localDb.getActiveShift();
      return;
    }
    await _localDb.setCompanyScope(companyId);
    await _masterSqlite.switchCompany(companyId);
    _activeShift = await _localDb.getActiveShift();
  }

  String _locationIdFromShift(Map<String, dynamic>? shift) {
    if (shift == null) return '';
    final direct = (shift['locationId'] ?? '').toString().trim();
    if (direct.isNotEmpty) return direct;
    final terminal = shift['terminal'];
    if (terminal is Map) {
      final fromTerm = (terminal['locationId'] ?? '').toString().trim();
      if (fromTerm.isNotEmpty) return fromTerm;
      final loc = terminal['location'];
      if (loc is Map) {
        return (loc['id'] ?? '').toString().trim();
      }
    }
    return '';
  }

  /// Refresh the retail catalog before opening the POS. Restaurant menus
  /// are managed locally and should not be replaced by warehouse products.
  Timer? _catalogTimer;

  void _scheduleCatalogSync() {
    _catalogTimer?.cancel();
    final company = _masterSqlite.catalogCompany;
    _catalogTimer = Timer.periodic(const Duration(hours: 1), (timer) async {
      final session = _session;
      if (session == null || !_masterSqlite.isOpenForCompany(company)) {
        timer.cancel();
        return;
      }
      final sync = MasterSyncService.instance;
      if (sync.isSyncing) return;
      try {
        final ok = await PosDataService.instance.syncAllPending();
        if (ok && timer.isActive && _masterSqlite.isOpenForCompany(company)) {
          await sync.refreshCatalog(session.accessToken);
        }
      } catch (err) {
        debugPrint('[pos] hourly catalog sync: $err');
      }
    });
  }

  Future<void> _syncCatalogAfterLogin(
    String token, {
    required bool online,
    String? locationId,
  }) async {
    if (token.trim().isEmpty) return;
    if (_masterSqlite.isOpen) _scheduleCatalogSync();
    if (!online) return;
    try {
      await PrintPreferenceService.instance.sync(token);
    } catch (err) {
      debugPrint('[pos] Using cached sale print format: $err');
    }
    try {
      await PrintPreferenceService.instance.documents(token);
    } catch(err){debugPrint('[pos] Using cached document and stock settings: $err');}
    if (!_masterSqlite.isOpen) return;
    try {
      await PosDataService.instance.pushAllPendingLocalData(
        tokenOverride: token,
      );
    } catch (err) {
      debugPrint('[pos] login pending push skipped: $err');
    }
    if (resolvePosMode() != 'retail') return;
    try {
      await MasterSyncService.instance.refreshCatalog(
        token,
        locationId: locationId,
      );
    } catch (err) {
      debugPrint('[pos] using cached products: $err');
    }
  }

  Future<void> _resetActiveShiftForUser(Map<String, dynamic> user) async {
    try {
      final saved = await _localDb.getActiveShift();
      if (saved == null) {
        _activeShift = null;
        return;
      }
      final uid = _currentUserId(user);
      final cashier = saved['cashier'] is Map ? saved['cashier'] as Map : null;
      final shiftUser =
          (cashier?['id'] ?? saved['userId'] ?? saved['cashierId'] ?? '')
              .toString()
              .trim();
      final terminal = saved['terminal'] is Map ? saved['terminal'] as Map : null;
      final termLoc =
          terminal?['location'] is Map ? terminal!['location'] as Map : null;
      final locId = (terminal?['locationId'] ??
              termLoc?['id'] ??
              saved['locationId'] ??
              '')
          .toString()
          .trim();

      final allowed = getUserLocationIds(user);
      final locOk = allowed == null || locId.isEmpty || allowed.contains(locId);
      final userOk = shiftUser.isEmpty || uid.isEmpty || shiftUser == uid;
      final assignedTerminalId = _getUserAssignedTerminalId(user);
      final terminalOk = assignedTerminalId.isEmpty ||
          (saved['terminalId'] ?? '').toString() == assignedTerminalId;

      if (!locOk || !userOk || !terminalOk || saved['status'] == 'Closed') {
        await _localDb.saveActiveShift(null);
        _activeShift = null;
        return;
      }
      _activeShift = saved;
    } catch (_) {
      _activeShift = null;
    }
  }

  Future<void> _refreshScopedCatalogCaches(
    String token,
    Map<String, dynamic> user,
  ) async {
    var locations = <Map<String, dynamic>>[];
    var terminals = <Map<String, dynamic>>[];

    try {
      final locRes = await _posApi.listLocations(token);
      if (locRes.success && locRes.data is List) {
        locations = (locRes.data as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (err) {
      debugPrint('[scope] listLocations failed: $err');
    }

    if (locations.isEmpty && user['locations'] is List) {
      locations = (user['locations'] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }

    locations = filterLocationsForUser(user, locations);
    await _localDb.saveLocations(locations);

    try {
      final termRes = await _posApi.listTerminals(token);
      if (termRes.success && termRes.data is List) {
        terminals = (termRes.data as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (err) {
      debugPrint('[scope] listTerminals failed: $err');
    }

    terminals = filterTerminalsForUser(user, terminals)
        .where((t) => !(t['id'] ?? '').toString().startsWith('local-term-'))
        .toList();
    await _localDb.saveTerminals(terminals);
  }

  bool _isNetworkAccessError(String? message) {
    if (message == null || message.isEmpty) return false;
    return RegExp(
      r'fetch|ECONNREFUSED|ENOTFOUND|network|timed out|Cannot reach|SocketException',
      caseSensitive: false,
    ).hasMatch(message);
  }

  Future<SessionAccessResult> validateSessionAccess(String token) async {
    if (token.isEmpty) {
      return const SessionAccessResult(
        ok: false,
        code: 'NO_SESSION',
        message: 'Please sign in.',
      );
    }
    final res = await _posApi.fetchSessionStatus(token);
    if (res.success) {
      final payload = res.data is Map
          ? Map<String, dynamic>.from(res.data as Map)
          : <String, dynamic>{};
      if (payload['ok'] == false) {
        return SessionAccessResult(
          ok: false,
          code: (payload['code'] ?? 'SUBSCRIPTION_EXPIRED').toString(),
          message: (payload['message'] ??
                  'Your subscription has expired. Please subscribe to continue.')
              .toString(),
          data: payload,
        );
      }
      return SessionAccessResult(ok: true, code: 'OK', data: payload);
    }

    if (res.status == null && _isNetworkAccessError(res.message)) {
      return const SessionAccessResult(
        ok: true,
        code: 'OFFLINE',
        offline: true,
      );
    }
    if (res.code == 'COMPANY_INACTIVE') {
      return SessionAccessResult(
        ok: false,
        code: res.code!,
        message: res.message,
      );
    }
    if (res.status == 401) {
      return SessionAccessResult(
        ok: false,
        code: res.code ?? 'USER_INACTIVE',
        message: res.message.isNotEmpty
            ? res.message
            : 'Your account has been deactivated. Please contact support.',
      );
    }
    if (res.status == 403 && res.code != null) {
      return SessionAccessResult(
        ok: false,
        code: res.code!,
        message: res.message,
      );
    }
    return SessionAccessResult(
      ok: false,
      code: 'SESSION_INVALID',
      message: res.message.isNotEmpty
          ? res.message
          : 'Session expired. Please sign in again.',
    );
  }

  Future<Map<String, dynamic>?> _hydrateShiftFromServer(
    String token,
    Map<String, dynamic> user,
  ) async {
    if (token.isEmpty) return null;
    try {
      final res = await _posApi.getCurrentShift(token);
      if (!res.success || res.data is! Map) return null;
      final serverShift = Map<String, dynamic>.from(res.data as Map);
      final terminals =
          filterTerminalsForUser(user, await _localDb.getTerminals());
      final terminal = serverShift['terminal'] is Map
          ? Map<String, dynamic>.from(serverShift['terminal'] as Map)
          : terminals.cast<Map<String, dynamic>?>().firstWhere(
                (t) =>
                    t != null &&
                    t['id'].toString() == serverShift['terminalId'].toString(),
                orElse: () => null,
              );

      final normalized = <String, dynamic>{
        ...serverShift,
        'locationId': terminal?['locationId'] ??
            (terminal?['location'] is Map
                ? (terminal!['location'] as Map)['id']
                : null),
        'terminal': terminal,
      };
      _activeShift = normalized;
      await _localDb.saveActiveShift(normalized);
      return normalized;
    } catch (err) {
      debugPrint('[shift] server hydrate failed: $err');
      return null;
    }
  }

  Future<void> applyLocalUser(Map<String, dynamic> patch) async {
    final session = _session;
    if (session == null) return;
    final user = <String, dynamic>{
      ...?session.user,
      ...patch,
    };
    _session = session.copyWith(user: user);
    await _authStore.writeSession(_session!);
    notifyListeners();
  }

  Future<void> logout() async {
    _catalogTimer?.cancel();
    await _authStore.clearSession();
    _pendingLogin = null;
    _session = null;
    _activeShift = null;
    _errorMessage = null;
    _posApi.setActiveCompanyId('');
    try {
      await _localDb.saveActiveShift(null);
      await _masterSqlite.close();
    } catch (_) {
      // ignore
    }
    notifyListeners();
  }
}
