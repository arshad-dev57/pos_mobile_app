import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../../models/auth_models.dart';

/// Shared HTTP client for Bisonstechs backend & POS APIs.
/// Mirrors the request helpers in `backend-api.cjs` and `pos-api.cjs`.
class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  final http.Client _client = http.Client();

  /// Active company for this POS session — sent as X-Company-Id on every API call.
  String _activeCompanyId = '';

  String get activeCompanyId => _activeCompanyId;

  String setActiveCompanyId(String? companyId) {
    _activeCompanyId = (companyId ?? '').trim();
    return _activeCompanyId;
  }

  Uri _buildUri(String pathname) {
    final base = AppConfig.resolveApiUrl();
    final path = pathname.startsWith('/') ? pathname : '/$pathname';
    return Uri.parse('$base$path');
  }

  Map<String, dynamic> _decodeJson(String body) {
    if (body.trim().isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      return <String, dynamic>{'data': decoded};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  Future<ApiResponse<Map<String, dynamic>>> postPublic(
    String pathname,
    Map<String, dynamic> body, {
    Duration timeout = const Duration(seconds: 45),
  }) async {
    final uri = _buildUri(pathname);
    try {
      final res = await _client
          .post(
            uri,
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(timeout);

      final data = _decodeJson(res.body);
      if (res.statusCode < 200 ||
          res.statusCode >= 300 ||
          data['success'] == false) {
        return ApiResponse<Map<String, dynamic>>(
          success: false,
          status: res.statusCode,
          code: data['code']?.toString(),
          message: (data['message'] ?? 'Request failed (${res.statusCode})')
              .toString(),
        );
      }
      return ApiResponse<Map<String, dynamic>>(
        success: true,
        status: res.statusCode,
        data: data,
      );
    } on TimeoutException {
      return const ApiResponse<Map<String, dynamic>>(
        success: false,
        message:
            'Server took too long to respond. Check your internet / API URL.',
      );
    } catch (err) {
      return ApiResponse<Map<String, dynamic>>(
        success: false,
        message: 'Cannot reach the API. Check API_URL. ($err)',
      );
    }
  }

  Future<ApiResponse<dynamic>> authRequest(
    String accessToken,
    String method,
    String pathname, {
    Map<String, dynamic>? body,
    String? companyIdOverride,
    bool unwrapData = true,
    Duration timeout = const Duration(seconds: 45),
  }) async {
    final uri = _buildUri(pathname);
    final companyId = companyIdOverride ?? _activeCompanyId;
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $accessToken',
    };
    if (companyId.isNotEmpty) {
      headers['X-Company-Id'] = companyId;
    }

    try {
      late http.Response res;
      final encoded = body == null ? null : jsonEncode(body);
      switch (method.toUpperCase()) {
        case 'GET':
          res = await _client.get(uri, headers: headers).timeout(timeout);
          break;
        case 'POST':
          res = await _client
              .post(uri, headers: headers, body: encoded)
              .timeout(timeout);
          break;
        case 'PUT':
          res = await _client
              .put(uri, headers: headers, body: encoded)
              .timeout(timeout);
          break;
        case 'PATCH':
          res = await _client
              .patch(uri, headers: headers, body: encoded)
              .timeout(timeout);
          break;
        case 'DELETE':
          res = await _client
              .delete(uri, headers: headers, body: encoded)
              .timeout(timeout);
          break;
        default:
          throw UnsupportedError('Unsupported HTTP method: $method');
      }

      final data = _decodeJson(res.body);
      if (res.statusCode < 200 ||
          res.statusCode >= 300 ||
          data['success'] == false) {
        return ApiResponse<dynamic>(
          success: false,
          status: res.statusCode,
          code: data['code']?.toString(),
          retryable: data['retryable'] == true ||
              (res.statusCode >= 500 && res.statusCode != 409),
          message: (data['message'] ?? 'Request failed (${res.statusCode})')
              .toString(),
        );
      }

      return ApiResponse<dynamic>(
        success: true,
        status: res.statusCode,
        message: (data['message'] ?? '').toString(),
        data: unwrapData && data.containsKey('data') ? data['data'] : data,
      );
    } on TimeoutException {
      return const ApiResponse<dynamic>(
        success: false,
        message: 'Network request timed out.',
      );
    } catch (err) {
      return ApiResponse<dynamic>(
        success: false,
        message: 'Cannot reach the POS API. ($err)',
      );
    }
  }
}

