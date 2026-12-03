import 'dart:convert';

import 'package:ardo_app/api/api_client.dart';
import 'package:ardo_app/api/api_exception.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// An [ApiClient] whose every request gets [response]. [onRequest] sees the
/// request that was sent.
ApiClient clientReturning(
  http.Response response, {
  void Function(http.Request)? onRequest,
}) {
  return ApiClient(
    httpClient: MockClient((request) async {
      onRequest?.call(request);
      return response;
    }),
  );
}

void main() {
  group('ApiClient', () {
    test('sends JSON headers and the bearer token', () async {
      late http.Request seen;
      final client = clientReturning(
        http.Response(jsonEncode({'data': []}), 200),
        onRequest: (request) => seen = request,
      )..token = 'abc';

      await client.get('/v1/devices');

      expect(seen.headers['Accept'], 'application/json');
      expect(seen.headers['Authorization'], 'Bearer abc');
    });

    test('encodes query parameters', () async {
      late http.Request seen;
      final client = clientReturning(
        http.Response(jsonEncode({'data': []}), 200),
        onRequest: (request) => seen = request,
      );

      await client.get('/v1/things', query: {'q': 'a b'});

      expect(seen.url.path, '/api/v1/things');
      expect(seen.url.queryParameters, {'q': 'a b'});
    });

    test('sends the body of a PATCH as JSON', () async {
      late http.Request seen;
      final client = clientReturning(
        http.Response(jsonEncode({'data': {}}), 200),
        onRequest: (request) => seen = request,
      );

      await client.patch('/v1/things/1', body: {'name': 'Nieuw'});

      expect(seen.method, 'PATCH');
      expect(seen.url.path, '/api/v1/things/1');
      expect(seen.headers['Content-Type'], startsWith('application/json'));
      expect(jsonDecode(seen.body), {'name': 'Nieuw'});
    });

    test('a 401 is an UnauthenticatedException', () async {
      final client = clientReturning(
        http.Response(jsonEncode({'message': 'Unauthenticated.'}), 401),
      );

      expect(
        client.get('/v1/devices'),
        throwsA(isA<UnauthenticatedException>()),
      );
    });

    test('a 422 is a ValidationException with the errors per field', () async {
      final client = clientReturning(
        http.Response(
          jsonEncode({
            'message': 'The email field is required.',
            'errors': {
              'email': ['The email field is required.'],
            },
          }),
          422,
        ),
      );

      await expectLater(
        client.post('/v1/auth/login', body: {}),
        throwsA(
          isA<ValidationException>().having(
            (e) => e.firstErrorFor('email'),
            'email error',
            'The email field is required.',
          ),
        ),
      );
    });

    test('any other error carries the status and a readable message', () async {
      final client = clientReturning(http.Response('<html>oops</html>', 500));

      await expectLater(
        client.get('/v1/devices'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 500)
              .having((e) => e.message, 'message', contains('500')),
        ),
      );
    });
  });
}
