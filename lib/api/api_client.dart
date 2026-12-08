import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';

class ApiException implements Exception {
  final int? status;
  final String message;
  final bool network; // no connection or timeout: safe to retry later
  ApiException(this.message, [this.status, this.network = false]);
  bool get unauthorized => status == 401;
  @override
  String toString() => message;
}

/// Thin HTTP wrapper: base URL, JSON, bearer token, timeouts and readable errors.
class ApiClient {
  ApiClient({http.Client? client}) : _http = client ?? http.Client();
  final http.Client _http;
  String? _token;

  /// Called when the server answers 401 so the app can send the user to login.
  void Function()? onUnauthorized;

  Future<void> loadToken() async => _token = (await SharedPreferences.getInstance()).getString('api_token');

  Future<void> setToken(String? t) async {
    _token = t;
    final p = await SharedPreferences.getInstance();
    t == null ? await p.remove('api_token') : await p.setString('api_token', t);
  }

  bool get hasToken => _token != null;

  Future<dynamic> get(String path, {Map<String, String>? query}) => _send('GET', path, query: query);
  Future<dynamic> post(String path, [Object? body]) => _send('POST', path, body: body);
  Future<dynamic> put(String path, [Object? body]) => _send('PUT', path, body: body);
  Future<dynamic> delete(String path, [Object? body]) => _send('DELETE', path, body: body);

  Future<dynamic> _send(String method, String path, {Map<String, String>? query, Object? body}) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path').replace(queryParameters: query);
    final req = http.Request(method, uri)
      ..headers['Accept'] = 'application/json'
      ..headers['Content-Type'] = 'application/json';
    if (_token != null) req.headers[ApiConfig.authHeader] = ApiConfig.authValue(_token!);
    if (body != null) req.body = jsonEncode(body);

    http.Response res;
    try {
      res = await http.Response.fromStream(await _http.send(req).timeout(ApiConfig.timeout));
    } on TimeoutException {
      throw ApiException('The server took too long to respond', null, true);
    } catch (_) {
      throw ApiException('Cannot reach the server. Check your internet connection', null, true);
    }

    dynamic data;
    if (res.body.isNotEmpty) {
      try {
        data = jsonDecode(res.body);
      } catch (_) {}
    }
    if (res.statusCode == 401) onUnauthorized?.call();
    if (res.statusCode < 200 || res.statusCode >= 300) {
      String? msg = data is Map ? (data['message'] ?? data['error'])?.toString() : null;
      // 422: { ok:false, errors:{ field:["..."] } }
      if ((msg == null || msg.isEmpty) && data is Map && data['errors'] is Map) {
        final first = (data['errors'] as Map).values.expand((v) => v is List ? v : [v]).firstOrNull;
        msg = first?.toString();
      }
      throw ApiException(msg ?? 'Request failed (${res.statusCode})', res.statusCode);
    }
    return data;
  }
}
