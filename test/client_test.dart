import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iteral_feedback/iteral_feedback.dart';

void main() {
  test('sends a report with key header and JSON body', () async {
    late http.Request request;
    final client = IteralClient(
      apiKey: 'itk_test',
      url: 'https://iteral.example.com',
      httpClient: MockClient((r) async {
        request = r;
        return http.Response(jsonEncode({'ok': true, 'id': 'r_42'}), 201);
      }),
    );

    final id = await client.send(
      IteralReport(
        kind: IteralKind.idea,
        message: 'Dark map please',
        email: ' anna@example.com ',
        appVersion: '1.4.0',
        context: const {'platform': 'ios 19'},
        screenshotPng: Uint8List.fromList([1, 2, 3]),
      ),
    );

    expect(id, 'r_42');
    expect(request.method, 'POST');
    expect(request.url.toString(), 'https://iteral.example.com/api/v1/intake');
    expect(request.headers['X-Iteral-Key'], 'itk_test');
    expect(jsonDecode(request.body), {
      'kind': 'idea',
      'message': 'Dark map please',
      'email': 'anna@example.com',
      'appVersion': '1.4.0',
      'context': {'platform': 'ios 19'},
      'screenshot': {'contentType': 'image/png', 'base64': 'AQID'},
    });
  });

  test('keeps a path prefix in the url', () {
    final client =
        IteralClient(apiKey: 'k', url: 'https://example.com/iteral/');
    expect(client.baseUrl.toString(), 'https://example.com/iteral/api/v1/');
  });

  test('reads the project config', () async {
    final client = IteralClient(
      apiKey: 'itk_test',
      url: 'https://iteral.example.com',
      httpClient: MockClient((r) async {
        expect(r.url.path, '/api/v1/intake/config');
        return http.Response(
          jsonEncode({'project': 'Wanderer'}),
          200,
        );
      }),
    );
    final config = await client.config();
    expect(config.project, 'Wanderer');
  });

  test('turns API errors into IteralException', () async {
    final client = IteralClient(
      apiKey: 'itk_bad',
      url: 'https://iteral.example.com',
      httpClient: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'error': {'code': 'rate_limited', 'message': 'Too many reports.'},
          }),
          429,
        ),
      ),
    );
    expect(
      () => client.send(const IteralReport(message: 'x')),
      throwsA(
        isA<IteralException>()
            .having((e) => e.status, 'status', 429)
            .having((e) => e.code, 'code', 'rate_limited'),
      ),
    );
  });

  test('reads the changelog, newest first as sent', () async {
    final client = IteralClient(
      apiKey: 'itk_test',
      url: 'https://iteral.example.com',
      httpClient: MockClient((request) async {
        expect(request.url.toString(),
            'https://iteral.example.com/api/v1/intake/changelog');
        expect(request.headers['X-Iteral-Key'], 'itk_test');
        return http.Response(
          jsonEncode({
            'project': 'App',
            'releases': [
              {
                'version': '0.9.0',
                'name': '',
                'releasedAt': '2026-12-01T10:00:00.000Z',
                'notes': '- GPS',
              },
            ],
          }),
          200,
        );
      }),
    );
    final releases = await client.changelog();
    expect(releases.single.version, '0.9.0');
    expect(releases.single.releasedAt, DateTime.utc(2026, 12, 1, 10));
    expect(releases.single.notes, '- GPS');
  });

  test('loads surveys and skips kinds it does not know', () async {
    final client = IteralClient(
      apiKey: 'itk_test',
      url: 'https://iteral.example.com',
      httpClient: MockClient((r) async {
        expect(r.url.path, '/api/v1/intake/surveys');
        return http.Response(
          jsonEncode({
            'surveys': [
              {
                'id': 's1',
                'kind': 'choice',
                'question': 'Why?',
                'followUp': '',
                'choices': ['A', 'B'],
                'trigger': 'manual',
                'delaySeconds': 0,
                'sample': 40,
                'pagePath': '/map',
              },
              {'id': 's2', 'kind': 'rating', 'question': 'Stars?'},
            ],
          }),
          200,
        );
      }),
    );
    final surveys = await client.surveys();
    expect(surveys, hasLength(1));
    expect(surveys.single.kind, IteralSurveyKind.choice);
    expect(surveys.single.choices, ['A', 'B']);
    expect(surveys.single.automatic, isFalse);
    expect(surveys.single.sample, 40);
    expect(surveys.single.pagePath, '/map');
  });

  test('sends a survey answer', () async {
    late http.Request request;
    final client = IteralClient(
      apiKey: 'itk_test',
      url: 'https://iteral.example.com',
      httpClient: MockClient((r) async {
        request = r;
        return http.Response(jsonEncode({'ok': true}), 201);
      }),
    );
    await client.answerSurvey(
      'nps 1',
      const IteralSurveyAnswer(score: 10, text: '  ', email: 'a@b.at'),
    );
    expect(request.url.path, '/api/v1/intake/surveys/nps%201/responses');
    expect(request.headers['X-Iteral-Key'], 'itk_test');
    expect(jsonDecode(request.body),
        {'score': 10, 'email': 'a@b.at', 'context': <String, Object?>{}});
  });
}
