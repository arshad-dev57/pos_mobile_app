import '../core/database/local_db.dart';
import '../models/auth_models.dart';
import 'pos_api_service.dart';

typedef DocumentSettingsRequest =
    Future<ApiResponse<dynamic>> Function(
      String token,
      String company, [
      Map<String, dynamic>? change,
    ]);

class PrintPreferenceService {
  PrintPreferenceService(
    this.request, {
    DocumentSettingsRequest? documentsRequest,
  }) : _documentsRequest =
           documentsRequest ?? PosApiService.instance.documentSettings;

  final DocumentSettingsRequest _documentsRequest;

  static final instance = PrintPreferenceService(
    PosApiService.instance.printSettings,
  );

  final Future<ApiResponse<dynamic>> Function(
    String token,
    String companyId,
    String? mode,
  )
  request;
  final _db = LocalDb.instance;

  Future<void> documents(String token, {String? field, Object? value}) async {
    final company = _db.activeCompanyId;
    if (company.isEmpty || company == '_default' || token.isEmpty) {
      throw StateError('Sign in to a company.');
    }
    final res = await _documentsRequest(
      token,
      company,
      field == null ? null : {'field': field, 'value': value},
    );
    if (!res.success ||
        res.data is! Map ||
        (field != null && !res.data.containsKey(field))) {
      throw StateError(
        res.message.isEmpty ? 'Document settings unavailable' : res.message,
      );
    }
    await _cacheDocumentSettings(company, Map<String, dynamic>.from(res.data));
  }

  Future<void> saveSettings(String token, Map<String, dynamic> changes) async {
    final company = _db.activeCompanyId;
    if (company.isEmpty || company == '_default' || token.isEmpty) {
      throw StateError('Sign in to a company.');
    }
    final res = await _documentsRequest(token, company, {'settings': changes});
    if (!res.success ||
        res.data is! Map ||
        changes.keys.any(
          (key) => key == 'oauthClientSecret'
              ? res.data['hasOauthClientSecret'] != true
              : !res.data.containsKey(key),
        )) {
      throw StateError(
        res.message.isEmpty ? 'Could not save settings.' : res.message,
      );
    }
    await _cacheDocumentSettings(company, Map<String, dynamic>.from(res.data));
  }

  Future<void> _cacheDocumentSettings(
    String company,
    Map<String, dynamic> values,
  ) async {
    void checkCompany() {
      if (company != _db.activeCompanyId) throw StateError('Company changed.');
    }

    checkCompany();
    final settings = await _db.getPosSettings();
    checkCompany();
    final receipt = values.remove('receiptTemplate');
    if (receipt is Map) {
      await _db.saveReceiptSettings(Map<String, dynamic>.from(receipt));
    }
    checkCompany();
    // Re-reading the same configured sequence must preserve locally issued numbers.
    final localNext = settings['invoiceNext'];
    final remoteNext = values['invoiceNext'];
    if (remoteNext is int &&
        localNext is int &&
        localNext > remoteNext &&
        settings['invoicePrefix'] == values['invoicePrefix']) {
      values['invoiceNext'] = localNext;
    }
    final token = values.remove('restaurantToken');
    if (token is Map &&
        values['restaurantTokenRevision'] !=
            settings['restaurantTokenRevision']) {
      await _db.saveRestaurantTokenSettings(Map<String, dynamic>.from(token));
    }
    checkCompany();
    await _db.savePosSettings({...settings, ...values});
  }

  Future<void> refresh(String token) async {
    final company = _db.activeCompanyId;
    await sync(token);
    if (company != _db.activeCompanyId) throw StateError('Company changed.');
    await documents(token);
  }

  // A null mode reads the company preference. Only explicit settings changes write it.
  Future<void> sync(String token, {String? mode}) async {
    final company = _db.activeCompanyId;
    if (company.isEmpty || company == '_default' || token.isEmpty) {
      throw StateError('Sign in to a company to save print settings.');
    }
    final response = await request(token, company, mode);
    if (!response.success || response.data is! Map) {
      throw StateError(
        response.message.isEmpty
            ? 'Could not sync print settings.'
            : response.message,
      );
    }
    final units = response.data['itemUnits'];
    if (mode == null && units is List && company == _db.activeCompanyId) {
      await _db.writeJson('item_units.json', units);
    }
    final codes = response.data['itemCodesEnabled'];
    if (mode == null && codes is bool && company == _db.activeCompanyId) {
      await _cacheCodes(company, codes);
    }
    final flags = (response.data as Map)['additionalCharges'];
    if (mode == null && flags is Map && _db.activeCompanyId == company) {
      await cacheCharges(company, flags);
    }
    final value = (response.data as Map)['salePrintMode'];
    if (mode == null && value == null) return;
    if ((value != 'receipt' && value != 'report') ||
        (mode != null && mode != value)) {
      throw StateError('The server did not confirm the print format.');
    }
    if (_db.activeCompanyId != company) return;
    final settings = await _db.getPosSettings();
    if (_db.activeCompanyId != company) return;
    if (settings['salePrintMode'] == value &&
        settings['syncedPrintMode'] == value) {
      return;
    }
    await _db.savePosSettings({
      ...settings,
      'salePrintMode': value,
      'syncedPrintMode': value,
    });
    if (_db.activeCompanyId == company &&
        (await _db.getPosSettings())['salePrintMode'] != value) {
      throw StateError(
        'Print format saved online. Sign in again to refresh this device.',
      );
    }
  }

  Future<void> _cacheCodes(String company, bool enabled) async {
    final settings = await _db.getPosSettings();
    if (_db.activeCompanyId != company ||
        settings['itemCodesEnabled'] == enabled) {
      return;
    }
    await _db.savePosSettings({...settings, 'itemCodesEnabled': enabled});
  }

  Future<void> saveItemCodes(String token, bool enabled) async {
    final company = _db.activeCompanyId;
    if (company.isEmpty || company == '_default' || token.isEmpty) {
      throw StateError('Sign in to a company first.');
    }
    final response = await PosApiService.instance.saveItemCodes(
      token,
      company,
      enabled,
    );
    if (!response.success ||
        response.data is! Map ||
        response.data['itemCodesEnabled'] != enabled) {
      throw StateError(
        response.message.isEmpty
            ? 'Could not save item scanning'
            : response.message,
      );
    }
    await _cacheCodes(company, enabled);
    if ((await _db.getPosSettings())['itemCodesEnabled'] != enabled ||
        company != _db.activeCompanyId) {
      throw StateError('Saved online. Sign in again to refresh.');
    }
  }

  static const labels = {
    'shipping': 'Shipping',
    'packaging': 'Packaging',
    'adjustment': 'Adjustment',
  };
  static Map<String, bool> flags(Map settings) {
    final raw = settings['additionalCharges'];
    return {for (final key in labels.keys) key: raw is Map && raw[key] == true};
  }

  Future<void> cacheCharges(String company, Map values) async {
    final settings = await _db.getPosSettings();
    if (company != _db.activeCompanyId) return;
    final next = flags({'additionalCharges': values});
    if (next.keys.every((key) => flags(settings)[key] == next[key])) return;
    await _db.savePosSettings({...settings, 'additionalCharges': next});
  }

  Future<void> saveCharges(String token, Map<String, bool> values) async {
    final company = _db.activeCompanyId;
    if (company.isEmpty || token.isEmpty || company == '_default') {
      throw StateError('Sign in to a company first.');
    }
    final result = await PosApiService.instance.saveCharges(
      token,
      company,
      values,
    );
    if (!result.success ||
        result.data is! Map ||
        !labels.keys.every((k) => result.data[k] == values[k])) {
      throw StateError(
        result.message.isEmpty ? 'Could not save charges' : result.message,
      );
    }
    if (company != _db.activeCompanyId) throw StateError('Company changed');
    await cacheCharges(company, result.data as Map);
    final cached = flags(await _db.getPosSettings());
    if (values.keys.any((key) => cached[key] != values[key])) {
      throw StateError('Saved online. Sign in again to refresh.');
    }
  }
}
