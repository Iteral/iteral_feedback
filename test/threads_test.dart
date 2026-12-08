import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iteral_feedback/iteral_feedback.dart';
import 'package:shared_preferences/shared_preferences.dart';

const token = 'tok_aaaaaaaaaaaaaaaaaaaaaaaa';
const tokensKey = 'iteral.threads.itk_test';

void main() {
  late List<http.Request> requests;
  late bool unread;
  late List<Map<String, Object?>> messages;

  http.Response json(Object body, [int status = 200]) => http.Response(
        jsonEncode(body),
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

  Map<String, Object?> message(String from, String body, {String? author}) => {
        'from': from,
        'author': author,
        'body': body,
        'at': DateTime.utc(2026, 12, 1, 9, 30).toIso8601String(),
      };

  late MockClient mock;

  setUp(() {
    requests = [];
    unread = true;
    messages = [
      message('reporter', 'Map stays grey on the Dachstein tour'),
      message('team', 'Only on that tour?', author: 'Christof'),
    ];
    SharedPreferences.setMockInitialValues({});
    mock = MockClient((request) async {
      requests.add(request);
      final path = request.url.path;
      if (path.endsWith('/intake')) {
        return json({'ok': true, 'id': 'r_7', 'token': token}, 201);
      }
      if (path.endsWith('/threads')) {
        return json({
          'threads': [
            {
              'token': token,
              'title': 'Map stays grey',
              'unread': unread,
              'last': messages.last,
            },
          ],
        });
      }
      if (path.endsWith('/threads/$token')) {
        return json({
          'project': 'Wanderer',
          'kind': 'bug',
          'title': 'Map stays grey',
          'open': true,
          'email': false,
          'messages': messages,
        });
      }
      if (path.endsWith('/read')) {
        unread = false;
        return json({'ok': true});
      }
      if (path.endsWith('/messages')) {
        final body = (jsonDecode(request.body) as Map)['body'] as String;
        messages = [...messages, message('reporter', body)];
        return json(messages.last, 201);
      }
      return json({'project': 'Wanderer', 'releases': []});
    });
  });

  Widget app({bool replies = true}) => IteralFeedback(
        apiKey: 'itk_test',
        url: 'https://iteral.example.com',
        screenshots: false,
        replies: replies,
        httpClient: mock,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  TextButton(
                    onPressed: () => IteralFeedback.show(context),
                    child: const Text('Open'),
                  ),
                  TextButton(
                    onPressed: () => IteralFeedback.showReports(context),
                    child: const Text('Reports'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  group('IteralClient', () {
    test('asks for a token, lists, reads and answers without the key',
        () async {
      final client = IteralClient(
          apiKey: 'itk_test',
          url: 'https://iteral.example.com',
          httpClient: mock);
      final sent = await client
          .sendReport(const IteralReport(message: 'Crash', replies: true));
      expect(sent.id, 'r_7');
      expect(sent.token, token);
      expect(jsonDecode(requests.last.body)['replies'], isTrue);

      final list = await client.threads([token]);
      expect(requests.last.headers.containsKey('X-Iteral-Key'), isFalse);
      expect(jsonDecode(requests.last.body), {
        'tokens': [token],
      });
      expect(list.single.title, 'Map stays grey');
      expect(list.single.unread, isTrue);
      expect(list.single.last.author, 'Christof');
      expect(list.single.last.from, IteralSender.team);

      final thread = await client.thread(token);
      expect(thread.project, 'Wanderer');
      expect(thread.open, isTrue);
      expect(thread.messages.map((m) => m.from),
          [IteralSender.reporter, IteralSender.team]);

      final answer = await client.reply(token, 'Yes, only there');
      expect(answer.body, 'Yes, only there');
      expect(requests.last.url.path, '/api/v1/threads/$token/messages');

      await client.markThreadRead(token);
      expect(requests.last.url.path, '/api/v1/threads/$token/read');
      expect(await client.threads(const []), isEmpty);
    });
  });

  testWidgets('a report sent from the sheet shows up under My reports',
      (tester) async {
    unread = false;
    await tester.pumpWidget(app());
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    // Nothing sent from here yet: no way to My reports.
    expect(find.byKey(const Key('iteral-mine')), findsNothing);

    await tester.enterText(
        find.byKey(const Key('iteral-message')), 'Map stays grey');
    await tester.pump();
    await tester.tap(find.byKey(const Key('iteral-send')));
    await tester.pumpAndSettle();

    final intake = requests.firstWhere((r) => r.url.path.endsWith('/intake'));
    expect(jsonDecode(intake.body)['replies'], isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(tokensKey), [token]);
    expect(
        find.text('Replies show up here under “My reports”.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('iteral-mine')));
    await tester.pumpAndSettle();
    expect(find.text('Map stays grey'), findsOneWidget);
    expect(find.text('Christof: Only on that tour?'), findsOneWidget);

    // Opened after sending: back closes the window.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('My reports'), findsNothing);
  });

  testWidgets('without replies, sends no flag and remembers nothing',
      (tester) async {
    await tester.pumpWidget(app(replies: false));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('iteral-message')), 'Crash');
    await tester.pump();
    await tester.tap(find.byKey(const Key('iteral-send')));
    await tester.pumpAndSettle();

    final intake = requests.firstWhere((r) => r.url.path.endsWith('/intake'));
    expect((jsonDecode(intake.body) as Map).containsKey('replies'), isFalse);
    // The server sends no token without the flag; this one is ignored all the same.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(tokensKey), isNull);
    expect(find.text('Replies show up here under “My reports”.'), findsNothing);
  });

  testWidgets('a new reply puts a dot on the button; reading and answering',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      tokensKey: [token],
    });
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('iteral-launcher-dot')), findsOneWidget);

    await tester.tap(find.byKey(const Key('iteral-launcher')));
    await tester.pumpAndSettle();
    // The form links to My reports, with the dot.
    expect(find.bySemanticsLabel('My reports · New reply'), findsOneWidget);
    await tester.tap(find.byKey(const Key('iteral-mine')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('iteral-thread-dot')), findsOneWidget);

    await tester.tap(find.byKey(const Key('iteral-thread-$token')));
    await tester.pumpAndSettle();
    expect(find.text('Map stays grey on the Dachstein tour'), findsOneWidget);
    expect(find.text('Only on that tour?'), findsOneWidget);
    expect(find.textContaining('Christof ·'), findsOneWidget);
    expect(requests.any((r) => r.url.path.endsWith('/read')), isTrue);
    expect(find.byKey(const Key('iteral-launcher-dot')), findsNothing);

    await tester.enterText(
        find.byKey(const Key('iteral-reply')), 'Yes, only there');
    await tester.pump();
    await tester.tap(find.byKey(const Key('iteral-reply-send')));
    await tester.pumpAndSettle();
    final posted = requests.lastWhere((r) => r.url.path.endsWith('/messages'));
    expect(jsonDecode(posted.body), {'body': 'Yes, only there'});
    expect(find.text('Yes, only there'), findsOneWidget);
    expect(
        tester
            .widget<TextField>(find.byKey(const Key('iteral-reply')))
            .controller!
            .text,
        isEmpty);

    // Back to the list, back to the form.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('iteral-thread-dot')), findsNothing);
    expect(find.text('You: Yes, only there'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Send feedback'), findsOneWidget);
  });

  testWidgets('showReports opens the list alone', (tester) async {
    SharedPreferences.setMockInitialValues({
      tokensKey: [token],
    });
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reports'));
    await tester.pumpAndSettle();
    expect(find.text('My reports'), findsOneWidget);
    expect(find.text('Send feedback'), findsNothing);
    expect(find.bySemanticsLabel('Back'), findsNothing);
  });
}
