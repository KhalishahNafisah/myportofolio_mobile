import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:myportofolio_mobile/models/experience.dart';
import 'package:myportofolio_mobile/services/api_client.dart';

import '../fixtures/experience_json.dart';

class ExperienceBackend {
  final experiences = <Map<String, dynamic>>[];
  final createdBodies = <Map<String, dynamic>>[];
  final createTokens = <String?>[];
  final readTokens = <String?>[];
  var logins = 0;
  var logouts = 0;
  var rejectLogin = false;
  var offline = false;
  int? nextCreateError;
  Completer<void>? createGate;

  http.Response _json(Object? data, int status) => http.Response(
    jsonEncode(data),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  Future<http.Response> respond(http.Request request) async {
    if (request.url.path == '/api/v1/auth/token/' && request.method == 'POST') {
      logins++;
      return rejectLogin
          ? _json({
              'non_field_errors': ['Invalid credentials'],
            }, 400)
          : _json({'token': 'token-$logins'}, 200);
    }
    if (request.url.path == '/api/v1/auth/logout/' &&
        request.method == 'POST') {
      logouts++;
      return http.Response('', 204);
    }
    if (request.url.path != '/api/v1/experiences/') {
      return http.Response('Not found', 404);
    }
    if (request.method == 'GET') {
      readTokens.add(request.headers['authorization']);
      return _json(experiences, 200);
    }
    if (request.method != 'POST') return http.Response('Not allowed', 405);

    final body =
        jsonDecode(utf8.decode(request.bodyBytes)) as Map<String, dynamic>;
    createdBodies.add(body);
    createTokens.add(request.headers['authorization']);
    final gate = createGate;
    if (gate != null) await gate.future;
    if (offline) throw http.ClientException('offline');
    final error = nextCreateError;
    nextCreateError = null;
    if (error != null) return _json({'detail': 'Request rejected'}, error);
    final saved = <String, dynamic>{
      ...experienceJson,
      ...body,
      'id':
          'c2851f31-802f-47f7-941c-${(experiences.length + 1).toString().padLeft(12, '0')}',
      'category_display': Experience.categories[body['category']],
      'is_ongoing': body['ended_at'] == null,
      'star_count': 0,
      'is_starred': false,
    };
    experiences.add(saved);
    return _json(saved, 201);
  }

  ApiClient get api =>
      ApiClient(client: MockClient(respond), baseUrl: 'http://backend.test');
}
