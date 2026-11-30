import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:myportofolio_mobile/models/experience.dart';
import 'package:myportofolio_mobile/services/api_client.dart';

import 'fixtures/experience_json.dart';

void main() {
  ApiClient clientFor(Future<http.Response> Function(http.Request) handler) {
    final api = ApiClient(
      client: MockClient(handler),
      baseUrl: 'http://backend.test',
    );
    addTearDown(api.close);
    return api;
  }

  http.Response jsonResponse(Object? data, int status) => http.Response(
    jsonEncode(data),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  test(
    'GET experiences is public and decodes UTF-8 and nullable fields',
    () async {
      final api = clientFor((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/v1/experiences/');
        expect(request.headers['accept'], 'application/json');
        expect(request.headers.containsKey('authorization'), isFalse);
        return jsonResponse([
          {
            ...experienceJson,
            'thumbnail': null,
            'ended_at': null,
            'is_ongoing': true,
          },
        ], 200);
      });

      final experiences = await api.getExperiences();
      expect(experiences.single.id, experienceJson['id']);
      expect(experiences.single.title, 'Research Assistant café');
      expect(experiences.single.categoryDisplay, 'Research');
      expect(experiences.single.thumbnail, isEmpty);
      expect(experiences.single.startedAt, DateTime.utc(2026, 11, 1, 9, 30));
      expect(experiences.single.endedAt, isNull);
      expect(experiences.single.isOngoing, isTrue);
    },
  );

  test('GET experiences returns an empty list for an empty backend', () async {
    final api = clientFor((_) async => jsonResponse([], 200));
    expect(await api.getExperiences(), isEmpty);
  });

  test(
    'POST sends the token and writable fields, then reads server fields',
    () async {
      final api = clientFor((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/experiences/');
        expect(request.headers['authorization'], 'Token owner-token');
        expect(request.headers['accept'], 'application/json');
        expect(
          request.headers['content-type'],
          'application/json; charset=UTF-8',
        );
        expect(jsonDecode(utf8.decode(request.bodyBytes)), {
          'title': 'Research Assistant café',
          'description': experienceJson['description'],
          'category': 'research',
          'thumbnail': 'https://example.com/work.png',
          'ended_at': '2026-11-30T09:00:00.000Z',
        });
        return jsonResponse(experienceJson, 201);
      });

      final saved = await api.createExperience(
        Experience.fromJson(experienceJson),
        token: 'owner-token',
      );
      expect(saved.id, experienceJson['id']);
      expect(saved.title, 'Research Assistant café');
      expect(saved.startedAt, DateTime.utc(2026, 11, 1, 9, 30));
      expect(saved.endedAt, DateTime.utc(2026, 11, 30, 9));
      expect(saved.starCount, 3);
      expect(saved.isOngoing, isFalse);
    },
  );

  test('POST supports an ongoing experience without a thumbnail', () async {
    final api = clientFor((request) async {
      final payload = jsonDecode(request.body) as Map<String, dynamic>;
      expect(payload['ended_at'], isNull);
      expect(payload['thumbnail'], isEmpty);
      return jsonResponse({
        ...experienceJson,
        ...payload,
        'is_ongoing': true,
      }, 201);
    });

    final saved = await api.createExperience(
      const Experience(
        title: 'Flutter Intern',
        description: 'Mobile development',
      ),
      token: 'owner-token',
    );
    expect(saved.title, 'Flutter Intern');
    expect(saved.thumbnail, isEmpty);
    expect(saved.endedAt, isNull);
    expect(saved.isOngoing, isTrue);
  });

  for (final status in [400, 401, 403, 503]) {
    test(
      'POST preserves HTTP $status as an ApiException for the form',
      () async {
        const body = '{"detail":"Request rejected by Django."}';
        final api = clientFor((_) async => http.Response(body, status));

        await expectLater(
          api.createExperience(
            const Experience(
              title: 'Flutter Intern',
              description: 'Mobile development',
            ),
            token: 'expired-or-forbidden-token',
          ),
          throwsA(
            isA<ApiException>()
                .having((error) => error.statusCode, 'status', status)
                .having((error) => error.message, 'response body', body),
          ),
        );
      },
    );
  }

  test('GET server errors are not treated as an empty list', () async {
    final api = clientFor(
      (_) async => http.Response('<html>Unavailable</html>', 503),
    );

    await expectLater(
      api.getExperiences(),
      throwsA(
        isA<ApiException>()
            .having((error) => error.statusCode, 'status', 503)
            .having(
              (error) => error.userMessage,
              'user message',
              isNot(contains('<html>')),
            ),
      ),
    );
  });

  for (final body in ['not JSON', '{"results":[]}', '[null]']) {
    test('GET rejects an invalid response: $body', () async {
      final api = clientFor((_) async => http.Response(body, 200));
      await expectLater(api.getExperiences(), throwsFormatException);
    });
  }

  test(
    'POST rejects a successful response that is not a JSON object',
    () async {
      final api = clientFor((_) async => jsonResponse([], 201));

      await expectLater(
        api.createExperience(
          const Experience(
            title: 'Flutter Intern',
            description: 'Mobile development',
          ),
          token: 'owner-token',
        ),
        throwsFormatException,
      );
    },
  );

  test(
    'GET propagates a network failure so the list can offer Retry',
    () async {
      final api = clientFor((_) async => throw http.ClientException('offline'));
      await expectLater(
        api.getExperiences(),
        throwsA(isA<http.ClientException>()),
      );
    },
  );
}
