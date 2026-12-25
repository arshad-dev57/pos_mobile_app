import 'dart:convert';
import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/controllers/shift_controller.dart';
import 'package:bisonstechs_pos_mobile/core/config/app_config.dart';
import 'package:bisonstechs_pos_mobile/core/storage/auth_store.dart';
import 'package:bisonstechs_pos_mobile/models/auth_models.dart';
import 'package:bisonstechs_pos_mobile/services/backend_api_service.dart';
import 'package:flutter_test/flutter_test.dart';

String _makeJwt(int expSeconds) {
  final header = base64Url.encode(utf8.encode('{"alg":"HS256","typ":"JWT"}'));
  final payload = base64Url.encode(utf8.encode('{"sub":"u1","exp":$expSeconds}'));
  return '$header.$payload.sig';
}

void main() {
  group('AppConfig', () {
    test('defaults to live Railway API URL', () {
      expect(
        AppConfig.resolveApiUrl(),
        'https://accountbackend-production-eaf5.up.railway.app',
      );
    });

    test('normalizes https localhost to http', () {
      expect(
        AppConfig.normalizeLocalApiUrl('https://127.0.0.1:5000/'),
        'http://127.0.0.1:5000',
      );
      expect(
        AppConfig.normalizeLocalApiUrl('https://localhost:5000///'),
        'http://localhost:5000',
      );
    });
  });

  group('AuthStore', () {
    test('decodes JWT exp in milliseconds and checks expiry', () {
      final futureSec =
          (DateTime.now().millisecondsSinceEpoch ~/ 1000) + 3600;
      final token = _makeJwt(futureSec);

      final expMs = AuthStore.instance.decodeJwtExpMs(token);
      expect(expMs, futureSec * 1000);

      final validSession = AuthSession(
        accessToken: token,
        savedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
      expect(AuthStore.instance.isExpired(validSession), isFalse);

      final pastSec = (DateTime.now().millisecondsSinceEpoch ~/ 1000) - 60;
      final expiredSession = AuthSession(
        accessToken: _makeJwt(pastSec),
        savedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
      expect(AuthStore.instance.isExpired(expiredSession), isTrue);
    });
  });

  group('BackendApiService.pickAuth', () {
    test('extracts token, refreshToken, and user from nested or root', () {
      final picked = BackendApiService.instance.pickAuth({
        'data': {
          'accessToken': 'tok_123',
          'refreshToken': 'ref_456',
          'user': {'id': 'u1', 'email': 'cashier@test.com'},
        },
      });
      expect(picked.token, 'tok_123');
      expect(picked.refreshToken, 'ref_456');
      expect(picked.user?['email'], 'cashier@test.com');
    });
  });

  group('AuthController scoping', () {
    final auth = AuthController.instance;

    test('identifies admin roles and scopes non-admin locations/terminals', () {
      final admin = {'id': 'u1', 'role': 'admin'};
      expect(auth.isAdminUser(admin), isTrue);
      expect(auth.getUserLocationIds(admin), isNull);

      final cashier = {
        'id': 'u2',
        'role': 'cashier',
        'locationIds': ['loc1'],
        'assignedTerminalId': 't2',
      };
      expect(auth.isAdminUser(cashier), isFalse);

      final locs = [
        {'id': 'loc1', 'name': 'Store 1'},
        {'id': 'loc2', 'name': 'Store 2'},
      ];
      expect(auth.filterLocationsForUser(cashier, locs).length, 1);

      final terms = [
        {'id': 't1', 'locationId': 'loc1'},
        {'id': 't2', 'locationId': 'loc1'},
      ];
      final filteredTerms = auth.filterTerminalsForUser(cashier, terms);
      expect(filteredTerms.length, 1);
      expect(filteredTerms.first['id'], 't2');
    });

    test('keeps optical, restaurant, and retail POS modes from company', () {
      expect(
        CompanyOption.fromJson({'id': 'c1', 'name': 'Optic', 'posMode': 'optical'})
            .posMode,
        'optical',
      );
      expect(
        CompanyOption.fromJson({
          'id': 'c2',
          'name': 'Cafe',
          'posMode': 'restaurant',
        }).posMode,
        'restaurant',
      );
      expect(
        CompanyOption.fromJson({'id': 'c3', 'name': 'Shop', 'posMode': 'retail'})
            .posMode,
        'retail',
      );
      expect(
        auth.resolvePosMode({
          'company': {'posMode': 'optical'},
        }),
        'optical',
      );
      expect(auth.resolvePosMode({'posMode': 'restaurant'}), 'restaurant');
      expect(auth.resolvePosMode({'posMode': 'warehouse'}), 'retail');
    });
  });

  group('ShiftController & TerminalItem', () {
    test('parses terminal with and without location', () {
      final t1 = TerminalItem.fromJson({
        'id': 'term-1',
        'name': 'Main Counter',
        'code': 'T-001',
        'locationId': 'loc-1',
        'location': {'id': 'loc-1', 'name': 'Karachi Store'},
      });
      expect(t1.id, 'term-1');
      expect(t1.locationName, 'Karachi Store');
      expect(t1.locationId, 'loc-1');

      final t2 = TerminalItem.fromJson({
        'id': 'term-2',
        'code': 'T-002',
      });
      expect(t2.name, 'T-002');
      expect(t2.locationName, 'All inventory');
    });

    test('validates terminal selection before opening shift', () async {
      final ctrl = ShiftController();
      final ok = await ctrl.openShift('500');
      expect(ok, isFalse);
      expect(ctrl.errorMessage, 'Select a terminal');
      ctrl.dispose();
    });
  });
}

