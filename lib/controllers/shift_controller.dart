import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/database/local_db.dart';
import '../core/database/master_sqlite_db.dart';
import '../core/storage/auth_store.dart';
import '../services/master_sync_service.dart';
import '../services/pos_api_service.dart';
import 'auth_controller.dart';

class TerminalItem {
  final String id;
  final String name;
  final String code;
  final String locationName;
  final String locationId;
  final Map<String, dynamic> raw;

  const TerminalItem({
    required this.id,
    required this.name,
    required this.code,
    required this.locationName,
    this.locationId = '',
    this.raw = const {},
  });

  factory TerminalItem.fromJson(Map<String, dynamic> json) {
    final loc = json['location'] is Map
        ? Map<String, dynamic>.from(json['location'] as Map)
        : null;
    final locName = (loc?['name'] ?? json['locationName'] ?? '').toString().trim();
    final locId =
        (json['locationId'] ?? loc?['id'] ?? '').toString().trim();
    final name = (json['name'] ?? json['code'] ?? 'Terminal').toString();
    final code = (json['code'] ?? '').toString();

    return TerminalItem(
      id: (json['id'] ?? json['_id'] ?? '').toString().trim(),
      name: name,
      code: code,
      locationName: locName.isNotEmpty ? locName : 'All inventory',
      locationId: locId,
      raw: Map<String, dynamic>.from(json),
    );
  }
}

/// Mirrors `accounting-desktop/src/renderer/shift.js` and `main.cjs` shift handlers.
class ShiftController extends ChangeNotifier {
  final AuthController _auth = AuthController.instance;
  final AuthStore _authStore = AuthStore.instance;
  final PosApiService _posApi = PosApiService.instance;
  final LocalDb _localDb = LocalDb.instance;
  final MasterSqliteDb _masterSqlite = MasterSqliteDb.instance;

  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _hasOpenShift = false;
  String? _errorMessage;

  List<TerminalItem> _terminals = const [];
  String _selectedTerminalId = '';
  Map<String, dynamic>? _suspendedShift;
  Map<String, dynamic>? _activeShift;
  int _catalogProductCount = 0;

  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  bool get hasOpenShift => _hasOpenShift;
  bool get hasSuspendedShift => _suspendedShift != null;
  String? get errorMessage => _errorMessage;
  List<TerminalItem> get terminals => _terminals;
  String get selectedTerminalId => _selectedTerminalId;
  Map<String, dynamic>? get suspendedShift => _suspendedShift;
  Map<String, dynamic>? get activeShift => _activeShift;
  int get catalogProductCount => _catalogProductCount;

  Map<String, dynamic>? get user => _auth.currentUser;
  bool get isAdmin => _auth.isAdminUser(user);

  String get assignedTerminalId =>
      (user?['assignedTerminalId'] ?? user?['assigned_terminal_id'] ?? '')
          .toString()
          .trim();

  bool get isTerminalLocked =>
      _terminals.length == 1 || assignedTerminalId.isNotEmpty;

  String get userDisplayName {
    final u = user;
    if (u == null) return '';
    final full = [u['firstName'], u['lastName']]
        .where((e) => e != null && e.toString().trim().isNotEmpty)
        .join(' ')
        .trim();
    if (full.isNotEmpty) return full;
    return (u['name'] ?? u['email'] ?? '').toString();
  }

  String get companyDisplayName {
    final u = user;
    if (u == null) return 'Open Shift';
    final company = u['company'] is Map ? u['company'] as Map : null;
    final biz = u['businessDetails'] is Map ? u['businessDetails'] as Map : null;
    final name = (company?['name'] ??
            u['organizationName'] ??
            biz?['companyName'] ??
            '')
        .toString()
        .trim();
    return name.isNotEmpty ? name : 'Open Shift';
  }

  String get catalogStatusText => _catalogProductCount > 0
      ? 'Catalog ready · $_catalogProductCount products'
      : 'Catalog empty — use Sync to load from cloud';

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  void selectTerminal(String id) {
    if (isTerminalLocked) return;
    _selectedTerminalId = id;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> boot() async {
    _isLoading = true;
    _errorMessage = null;
    _hasOpenShift = false;
    _suspendedShift = null;
    notifyListeners();

    try {
      final session = _auth.session ?? await _authStore.getValidSession();
      final token = session?.accessToken ?? '';
      final currentUser = _auth.currentUser ?? session?.user;

      if (_masterSqlite.isOpen) {
        final counts = await _masterSqlite.getCatalogCounts();
        _catalogProductCount = counts['products'] ?? 0;
      }

      // Check current shift from server (fall back to local cache if offline)
      Map<String, dynamic>? shift;
      if (token.isNotEmpty) {
        final shiftRes = await _posApi.getCurrentShift(token);
        if (shiftRes.success && shiftRes.data is Map) {
          shift = Map<String, dynamic>.from(shiftRes.data as Map);
        } else if (shiftRes.status == null) {
          shift = await _localDb.getActiveShift();
        }
      } else {
        shift = await _localDb.getActiveShift();
      }

      if (shift != null) {
        final status = (shift['status'] ?? '').toString();
        if (status == 'Open') {
          _activeShift = shift;
          await _localDb.saveActiveShift(shift);
          _hasOpenShift = true;
          return;
        }
        if (status == 'Suspended') {
          _suspendedShift = shift;
          await _localDb.saveActiveShift(shift);
          return;
        }
      }

      var rawTerminals = <Map<String, dynamic>>[];
      if (token.isNotEmpty) {
        final termRes = await _posApi.listTerminals(token);
        if (termRes.success && termRes.data is List) {
          rawTerminals = (termRes.data as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        } else if (termRes.status == null) {
          rawTerminals = await _localDb.getTerminals();
        } else {
          _errorMessage = termRes.message.isNotEmpty
              ? termRes.message
              : 'Could not load terminals';
        }
      } else {
        rawTerminals = await _localDb.getTerminals();
      }

      final filtered = _auth
          .filterTerminalsForUser(currentUser, rawTerminals)
          .where((t) => !(t['id'] ?? '').toString().startsWith('local-term-'))
          .toList();

      if (filtered.isNotEmpty) {
        await _localDb.saveTerminals(filtered);
      }

      _terminals = filtered.map(TerminalItem.fromJson).toList();
      _selectedTerminalId = _terminals.isNotEmpty ? _terminals.first.id : '';
    } catch (err) {
      _errorMessage = 'Could not load shift data: $err';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Validates opening cash matching `shift.js` (`parseOpeningCash`).
  double? _parseOpeningCash(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      _errorMessage =
          'Opening cash is required. Enter the cash in the drawer before starting.';
      return null;
    }
    final amount = double.tryParse(text);
    if (amount == null || !amount.isFinite || amount <= 0) {
      _errorMessage = 'Opening cash must be greater than zero.';
      return null;
    }
    return amount;
  }

  bool _isNetworkAccessError(String? message) {
    if (message == null || message.isEmpty) return false;
    return RegExp(
      r'fetch|ECONNREFUSED|ENOTFOUND|network|timed out|Cannot reach|SocketException',
      caseSensitive: false,
    ).hasMatch(message);
  }

  Future<bool> openShift(String rawCash, {String notes = ''}) async {
    _errorMessage = null;
    if (_selectedTerminalId.isEmpty) {
      _errorMessage = 'Select a terminal';
      notifyListeners();
      return false;
    }

    final terminal = _terminals.cast<TerminalItem?>().firstWhere(
          (t) => t?.id == _selectedTerminalId,
          orElse: () => null,
        );
    if (terminal == null) {
      _errorMessage = 'Selected terminal is not available';
      notifyListeners();
      return false;
    }

    if (assignedTerminalId.isNotEmpty &&
        !isAdmin &&
        terminal.id != assignedTerminalId) {
      _errorMessage = 'You can only open a shift on your assigned terminal';
      notifyListeners();
      return false;
    }

    if (terminal.id.startsWith('local-term-') ||
        terminal.id == 'default-terminal') {
      _errorMessage =
          'No POS terminal is set up yet. Ask an admin to create one in POS Management → Terminals.';
      notifyListeners();
      return false;
    }

    final openingCash = _parseOpeningCash(rawCash);
    if (openingCash == null) {
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    notifyListeners();

    try {
      final session = _auth.session ?? await _authStore.getValidSession();
      final token = session?.accessToken ?? '';
      final currentUser = _auth.currentUser ?? session?.user;

      if (token.isNotEmpty) {
        final apiRes = await _posApi.openShift(
          token,
          terminalId: terminal.id,
          openingCash: openingCash,
          notes: notes,
        );

        if (apiRes.success && apiRes.data is Map) {
          final shiftMap = Map<String, dynamic>.from(apiRes.data as Map);
          final normalized = _normalizeShift(shiftMap, terminal);
          _activeShift = normalized;
          await _localDb.saveActiveShift(normalized);
          // Re-seed warehouse stock for this terminal's location.
          final loc = (normalized['locationId'] ?? terminal.locationId)
              .toString()
              .trim();
          unawaited(
            MasterSyncService.instance.refreshCatalog(
              token,
              locationId: loc.isEmpty ? null : loc,
            ),
          );
          return true;
        }

        if (apiRes.status != null && !_isNetworkAccessError(apiRes.message)) {
          final msg = apiRes.message;
          if (RegExp(
            r'already have an open|already in use|suspended shift',
            caseSensitive: false,
          ).hasMatch(msg)) {
            final cur = await _posApi.getCurrentShift(token);
            if (cur.success && cur.data is Map) {
              var existing = Map<String, dynamic>.from(cur.data as Map);
              if (existing['status'] == 'Suspended' && existing['id'] != null) {
                final resumed = await _posApi.resumeShift(
                  token,
                  existing['id'].toString(),
                );
                if (resumed.success && resumed.data is Map) {
                  existing = Map<String, dynamic>.from(resumed.data as Map);
                }
              }
              existing['status'] = 'Open';
              final normalized = _normalizeShift(existing, terminal);
              _activeShift = normalized;
              await _localDb.saveActiveShift(normalized);
              return true;
            }
          }
          _errorMessage = msg.isNotEmpty ? msg : 'Could not open shift';
          return false;
        }
      }

      // Offline fallback (mirrors main.cjs lines 2103-2128)
      final shiftId = 'local-shift-${DateTime.now().millisecondsSinceEpoch}';
      final locations = _auth.filterLocationsForUser(
        currentUser,
        await _localDb.getLocations(),
      );
      final location = locations.cast<Map<String, dynamic>?>().firstWhere(
            (l) => l != null && l['id'].toString() == terminal.locationId,
            orElse: () => null,
          );

      final localShift = <String, dynamic>{
        'id': shiftId,
        'terminalId': terminal.id,
        'locationId': location?['id'] ?? terminal.locationId,
        'userId': currentUser?['id'],
        'status': 'Open',
        'openingCash': openingCash,
        'notes': notes,
        'openedAt': DateTime.now().toIso8601String(),
        'cashFlows': <dynamic>[],
        'terminal': {
          ...terminal.raw,
          'id': terminal.id,
          'name': terminal.name,
          'code': terminal.code,
          'location': location ?? terminal.raw['location'],
          'locationId': location?['id'] ?? terminal.locationId,
        },
        'cashier': {
          'id': currentUser?['id'],
          'name': userDisplayName,
          'role': currentUser?['role'],
        },
      };

      _activeShift = localShift;
      await _localDb.saveActiveShift(localShift);
      await _localDb.addShiftActionToQueue({
        'action': 'open',
        'shiftId': shiftId,
        'payload': {
          'terminalId': terminal.id,
          'openingCash': openingCash,
          'notes': notes,
        },
      });
      return true;
    } catch (err) {
      _errorMessage = 'Could not open shift: $err';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<bool> resumeSuspendedShift() async {
    final shift = _suspendedShift;
    final shiftId = (shift?['id'] ?? '').toString();
    if (shift == null || shiftId.isEmpty) return false;

    _errorMessage = null;
    _isSubmitting = true;
    notifyListeners();

    try {
      final session = _auth.session ?? await _authStore.getValidSession();
      final token = session?.accessToken ?? '';

      if (token.isNotEmpty && !shiftId.startsWith('local-shift-')) {
        final apiRes = await _posApi.resumeShift(token, shiftId);
        if (apiRes.success && apiRes.data is Map) {
          final resumed = Map<String, dynamic>.from(apiRes.data as Map);
          resumed['status'] = 'Open';
          _activeShift = resumed;
          await _localDb.saveActiveShift(resumed);
          _suspendedShift = null;
          return true;
        }
        if (apiRes.status != null && !_isNetworkAccessError(apiRes.message)) {
          _errorMessage = apiRes.message.isNotEmpty
              ? apiRes.message
              : 'Could not resume shift';
          return false;
        }
      }

      // Offline fallback
      final localSaved = await _localDb.getActiveShift();
      if (localSaved != null && localSaved['id'].toString() == shiftId) {
        localSaved['status'] = 'Open';
        _activeShift = localSaved;
        await _localDb.saveActiveShift(localSaved);
        await _localDb.addShiftActionToQueue({
          'action': 'resume',
          'shiftId': shiftId,
        });
        _suspendedShift = null;
        return true;
      }

      _errorMessage = 'Shift not found locally or cannot resume';
      return false;
    } catch (err) {
      _errorMessage = 'Could not resume shift: $err';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Map<String, dynamic> _normalizeShift(
    Map<String, dynamic> serverShift,
    TerminalItem terminal,
  ) {
    return <String, dynamic>{
      ...serverShift,
      'terminalId': serverShift['terminalId'] ?? terminal.id,
      'locationId': serverShift['locationId'] ?? terminal.locationId,
      'terminal': serverShift['terminal'] ??
          {
            ...terminal.raw,
            'id': terminal.id,
            'name': terminal.name,
            'code': terminal.code,
          },
    };
  }
}

