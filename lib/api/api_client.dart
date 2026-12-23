import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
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

  /// A form with files. Lists are sent as name[0], name[1]… the way the website reads them.
  Future<dynamic> upload(String path, Map<String, dynamic> fields, Map<String, ({String name, Uint8List bytes})> files) async {
    final req = http.MultipartRequest('POST', Uri.parse('${ApiConfig.baseUrl}$path'))..headers['Accept'] = 'application/json';
    if (_token != null) req.headers[ApiConfig.authHeader] = ApiConfig.authValue(_token!);
    for (final e in fields.entries) {
      final v = e.value;
      if (v is List) {
        for (var i = 0; i < v.length; i++) {
          req.fields['${e.key}[$i]'] = '${v[i]}';
        }
      } else if (v != null) {
        req.fields[e.key] = v is bool ? (v ? '1' : '0') : '$v';
      }
    }
    for (final e in files.entries) {
      req.files.add(http.MultipartFile.fromBytes(e.key, e.value.bytes, filename: e.value.name));
    }
    return _finish(await _wire(req, const Duration(minutes: 3)));
  }

  /// An export or a stored file. Returns the bytes and the name the server gave it.
  Future<({Uint8List bytes, String? name})> download(String path, {Map<String, String>? query, Object? body}) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path').replace(queryParameters: query);
    final req = http.Request(body == null ? 'GET' : 'POST', uri)..headers['Accept'] = '*/*';
    if (_token != null) req.headers[ApiConfig.authHeader] = ApiConfig.authValue(_token!);
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    final res = await _wire(req, const Duration(minutes: 3));
    // a refusal comes back as JSON instead of a file
    if (res.statusCode >= 300 || (res.headers['content-type'] ?? '').contains('application/json')) {
      _finish(res);
      throw ApiException('The website did not send a file', res.statusCode);
    }
    return (bytes: res.bodyBytes, name: RegExp(r'filename="?([^";]+)').firstMatch(res.headers['content-disposition'] ?? '')?[1]);
  }

  Future<http.Response> _wire(http.BaseRequest req, Duration limit) async {
    try {
      return await http.Response.fromStream(await _http.send(req).timeout(limit));
    } on TimeoutException {
      throw ApiException('The server took too long to respond', null, true);
    } catch (_) {
      throw ApiException('Cannot reach the server. Check your internet connection', null, true);
    }
  }

  Future<dynamic> _send(String method, String path, {Map<String, String>? query, Object? body}) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path').replace(queryParameters: query);
    final req = http.Request(method, uri)
      ..headers['Accept'] = 'application/json'
      ..headers['Content-Type'] = 'application/json';
    if (_token != null) req.headers[ApiConfig.authHeader] = ApiConfig.authValue(_token!);
    if (body != null) req.body = jsonEncode(body);

    return _finish(await _wire(req, ApiConfig.timeout));
  }

  dynamic _finish(http.Response res) {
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
