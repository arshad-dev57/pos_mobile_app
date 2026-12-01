import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/auth_models.dart';

/// Persistent session store with JWT expiry validation and in-memory fallback.
/// Mirrors `accounting-desktop/src/auth-store.cjs`.
class AuthStore {
  AuthStore._();
  static final AuthStore instance = AuthStore._();

  static const String _sessionKey = 'bison_pos_session_v1';
  static const String _rememberEmailKey = 'bison_pos_remember_email';

  AuthSession? _memorySession;

  int? decodeJwtExpMs(String? token) {
    if (token == null || token.isEmpty) return null;
    final parts = token.split('.');
    if (parts.length < 2) return null;
    try {
      var normalized = parts[1].replaceAll('-', '+').replaceAll('_', '/');
      while (normalized.length % 4 != 0) {
        normalized += '=';
      }
      final payloadJson = utf8.decode(base64Decode(normalized));
      final payload = jsonDecode(payloadJson);
      if (payload is! Map<String, dynamic>) return null;
      final expRaw = payload['exp'];
      final expSec = expRaw is num ? expRaw.toDouble() : double.tryParse('$expRaw');
      if (expSec == null || !expSec.isFinite || expSec <= 0) return null;
      return (expSec * 1000).round();
    } catch (_) {
      return null;
    }
  }

  AuthSession? normalizeSession(AuthSession? session) {
    if (session == null) return null;
    final accessToken = session.accessToken.trim();
    if (accessToken.isEmpty) return null;

    final expFromJwt = decodeJwtExpMs(accessToken);
    int? expiresAt = session.expiresAtMs ?? expFromJwt;
    // Guard: some callers accidentally store exp in seconds
    if (expiresAt != null && expiresAt > 0 && expiresAt < 1000000000000 && expFromJwt != null) {
      expiresAt = expFromJwt;
    }
    if (expiresAt == null || expiresAt <= 0) {
      expiresAt = expFromJwt;
    }

    final userCompanyId = (session.user?['companyId'] ?? '').toString().trim();
    final activeCompanyId = session.activeCompanyId.trim().isNotEmpty
        ? session.activeCompanyId.trim()
        : userCompanyId;

    return AuthSession(
      accessToken: accessToken,
      refreshToken: session.refreshToken.trim(),
      expiresAtMs: expiresAt,
      user: session.user,
      activeCompanyId: activeCompanyId,
      savedAtMs: session.savedAtMs > 0
          ? session.savedAtMs
          : DateTime.now().millisecondsSinceEpoch,
    );
  }

  bool isExpired(AuthSession? session) {
    final normalized = normalizeSession(session);
    if (normalized == null || normalized.accessToken.isEmpty) return true;
    final exp = normalized.expiresAtMs ?? decodeJwtExpMs(normalized.accessToken);
    if (exp == null) return false;
    return DateTime.now().millisecondsSinceEpoch >= exp - 15000;
  }

  Future<bool> writeSession(AuthSession session) async {
    final normalized = normalizeSession(session);
    if (normalized == null) {
      debugPrint('[pos] writeSession refused — missing accessToken');
      return false;
    }
    _memorySession = normalized;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_sessionKey, jsonEncode(normalized.toJson()));
      debugPrint(
        '[pos] session saved exp=${normalized.expiresAtMs != null ? DateTime.fromMillisecondsSinceEpoch(normalized.expiresAtMs!).toIso8601String() : 'none'} company=${normalized.activeCompanyId.isEmpty ? '-' : normalized.activeCompanyId}',
      );
      return true;
    } catch (err) {
      debugPrint('[pos] session write failed: $err');
      return false;
    }
  }

  Future<AuthSession?> readSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_sessionKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final parsed = normalizeSession(AuthSession.fromJson(decoded));
          if (parsed != null && parsed.accessToken.isNotEmpty) {
            _memorySession = parsed;
            return parsed;
          }
        }
      }
    } catch (err) {
      debugPrint('[pos] failed to read session: $err');
    }
    if (_memorySession != null && _memorySession!.accessToken.isNotEmpty) {
      return _memorySession;
    }
    return null;
  }

  Future<AuthSession?> getValidSession() async {
    final session = await readSession();
    if (session == null || session.accessToken.isEmpty) return null;
    if (isExpired(session)) {
      return null;
    }
    return session;
  }

  Future<void> clearSession() async {
    _memorySession = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_sessionKey);
    } catch (_) {
      // ignore
    }
  }

  Future<void> saveRememberedEmail(String email) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final trimmed = email.trim();
      if (trimmed.isEmpty) {
        await prefs.remove(_rememberEmailKey);
      } else {
        await prefs.setString(_rememberEmailKey, trimmed);
      }
    } catch (_) {
      // ignore
    }
  }

  Future<String?> getRememberedEmail() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_rememberEmailKey);
    } catch (_) {
      return null;
    }
  }
}

