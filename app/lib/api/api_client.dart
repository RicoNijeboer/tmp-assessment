import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_exception.dart';

/// Thin HTTP client for the Ardo API.
///
/// Handles the base URL, JSON headers, the Bearer token and mapping of
/// error responses (401/422) to typed exceptions.
class ApiClient {
  ApiClient({http.Client? httpClient}) : _http = httpClient ?? http.Client();

  final http.Client _http;

  static const _timeout = Duration(seconds: 15);

  /// Where the API lives. Overridable per run, e.g.:
  /// flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8100/api
  /// (10.0.2.2 is your machine as seen from the Android emulator).
  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8100/api',
  );

  String? _token;

  set token(String? value) => _token = value;

  Map<String, String> get _headers => {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    if (_token != null) 'Authorization': 'Bearer $_token',
  };

  /// GETs [path] (relative to [baseUrl], e.g. `/v1/devices`) and returns the
  /// decoded JSON body, or null when the response has no body.
  ///
  /// Pass [query] for query parameters; they are URL-encoded for you.
  Future<Map<String, dynamic>?> get(String path, {Map<String, String>? query}) {
    return _send(() => _http.get(_uri(path, query), headers: _headers));
  }

  /// POSTs [body] as JSON to [path] and returns the decoded JSON body, or null
  /// when the response has no body.
  Future<Map<String, dynamic>?> post(String path, {Object? body}) {
    return _send(
      () => _http.post(
        _uri(path),
        headers: _headers,
        body: body == null ? null : jsonEncode(body),
      ),
    );
  }

  /// PATCHes [body] as JSON to [path] and returns the decoded JSON body, or
  /// null when the response has no body.
  Future<Map<String, dynamic>?> patch(String path, {Object? body}) {
    return _send(
      () => _http.patch(
        _uri(path),
        headers: _headers,
        body: body == null ? null : jsonEncode(body),
      ),
    );
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final uri = Uri.parse('$baseUrl$path');
    return query == null ? uri : uri.replace(queryParameters: query);
  }

  Future<Map<String, dynamic>?> _send(
    Future<http.Response> Function() request,
  ) async {
    final http.Response response;
    try {
      response = await request().timeout(_timeout);
    } on TimeoutException {
      throw ApiException(
        'De server reageerde niet op tijd. Probeer het opnieuw.',
      );
    } on http.ClientException {
      throw ApiException(
        'Kan geen verbinding maken met de server. Controleer je verbinding en probeer het opnieuw.',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _exceptionFor(response);
    }
    if (response.body.isEmpty) return null;
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  ApiException _exceptionFor(http.Response response) {
    final message = _messageFrom(response);

    switch (response.statusCode) {
      case 401:
        return UnauthenticatedException(message);
      case 422:
        return ValidationException(message, _errorsFrom(response));
      default:
        return ApiException(message, statusCode: response.statusCode);
    }
  }

  String _messageFrom(http.Response response) {
    try {
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final message = json['message'];
      if (message is String && message.isNotEmpty) return message;
    } catch (_) {
      // Non-JSON body, fall through to the generic message.
    }
    return 'Er ging iets mis (${response.statusCode}). Probeer het opnieuw.';
  }

  Map<String, List<String>> _errorsFrom(http.Response response) {
    try {
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final errors = json['errors'] as Map<String, dynamic>? ?? {};
      return errors.map(
        (field, messages) => MapEntry(
          field,
          (messages as List).map((m) => m.toString()).toList(),
        ),
      );
    } catch (_) {
      return {};
    }
  }
}
