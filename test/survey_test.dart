import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iteral_feedback/iteral_feedback.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late List<({String path, Map<String, dynamic> body})> sent;
  late List<Map<String, Object?>> surveys;
  late MockClient mock;

  const nps = {
    'id': 'nps1',
    'kind': 'nps',
    'question': 'How likely are you to recommend Wanderer?',
    'followUp': 'What is the main reason?',
    'choices': <String>[],
    'trigger': 'auto',
    'delaySeconds': 3,
    'sample': 100,
    'pagePath': '',
  };

  setUp(() {
    sent = [];
    surveys = [nps];
    SharedPreferences.setMockInitialValues({});
    mock = MockClient((request) async {
      if (request.method == 'GET') {
        return http.Response(
          jsonEncode(request.url.path.endsWith('/surveys')
              ? {'surveys': surveys}
              : {'releases': []}),
          200,
        );
      }
      sent.add((
        path: request.url.path,
        body: jsonDecode(request.body) as Map<String, dynamic>,
      ));
      return http.Response(jsonEncode({'ok': true}), 201);
    });
  });

  Widget app({GlobalKey<NavigatorState>? navigatorKey, String home = '/'}) =>
      IteralFeedback(
        apiKey: 'itk_test',
        url: 'https://iteral.example.com',
        appVersion: '2.0.0',
        screenshots: false,
        httpClient: mock,
        child: MaterialApp(
          navigatorKey: navigatorKey,
          initialRoute: home,
          supportedLocales: const [Locale('en'), Locale('de')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          onGenerateRoute: (settings) => MaterialPageRoute(
            settings: settings,
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => IteralFeedback.showSurvey(context, 'pick'),
                  child: Text('Page ${settings.name}'),
                ),
              ),
            ),
          ),
        ),
      );

  /// Unmounts the app, so no survey timer is left running.
  Future<void> unmount(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  testWidgets('asks an automatic NPS survey after its delay', (tester) async {
    await tester.pumpWidget(app());
    await tester.pump(const Duration(seconds: 2));
    expect(find.text(nps['question']! as String), findsNothing);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text(nps['question']! as String), findsOneWidget);

    await tester.tap(find.byKey(const Key('iteral-score-9')));
    await tester.pumpAndSettle();
    expect(find.text('What is the main reason?'), findsOneWidget);

    await tester.enterText(
        find.byKey(const Key('iteral-survey-text')), 'Offline maps');
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();

    expect(sent, hasLength(1));
    expect(sent.single.path, '/api/v1/intake/surveys/nps1/responses');
    expect(sent.single.body['score'], 9);
    expect(sent.single.body['text'], 'Offline maps');
    expect(sent.single.body['appVersion'], '2.0.0');
    expect(sent.single.body['context'], contains('platform'));
    expect(find.text('Thank you for your answer!'), findsOneWidget);
    // The thank-you goes by itself.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Thank you for your answer!'), findsNothing);
    await unmount(tester);

    // Once per person: the next start does not ask again.
    await tester.pumpWidget(app());
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.text(nps['question']! as String), findsNothing);
    await unmount(tester);
  });

  testWidgets('a survey from day 2 of use waits for the second day',
      (tester) async {
    surveys = [
      {...nps, 'trigger': 'manual', 'showWhen': 'usage', 'usageDays': 2},
    ];
    await tester.pumpWidget(app());
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.text(nps['question']! as String), findsNothing);
    await unmount(tester);

    // The next day: a second day of use.
    final prefs = await SharedPreferences.getInstance();
    final stored =
        jsonDecode(prefs.getString('iteral.surveys.itk_test')!) as Map;
    expect(stored['usageDays'], 1);
    await prefs.setString('iteral.surveys.itk_test',
        jsonEncode({...stored, 'lastDay': '2000-01-01'}));
    await tester.pumpWidget(app());
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text(nps['question']! as String), findsOneWidget);
    await unmount(tester);
  });

  testWidgets(
      'one automatic survey per cool-down, closing asks once more later',
      (tester) async {
    surveys = [
      {...nps, 'retryDays': 7},
      {...nps, 'id': 'nps2', 'question': 'Second question?'},
    ];
    await tester.pumpWidget(app());
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text(nps['question']! as String), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await unmount(tester);

    // The other survey waits for the cool-down (14 days by default).
    await tester.pumpWidget(app());
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.text('Second question?'), findsNothing);
    expect(find.text(nps['question']! as String), findsNothing);
    await unmount(tester);

    // Eight days after closing it, past the cool-down: it comes back once.
    final prefs = await SharedPreferences.getInstance();
    final stored =
        jsonDecode(prefs.getString('iteral.surveys.itk_test')!) as Map;
    final seen = (stored['seen'] as Map)['nps1'] as Map;
    expect(seen['answered'], isFalse);
    expect(seen['skips'], 1);
    final earlier =
        DateTime.now().subtract(const Duration(days: 8)).millisecondsSinceEpoch;
    await prefs.setString(
        'iteral.surveys.itk_test',
        jsonEncode({
          ...stored,
          'seen': {
            'nps1': {...seen, 'at': earlier},
          },
          // Past the 14-day cool-down.
          'lastShownAt': DateTime.now()
              .subtract(const Duration(days: 15))
              .millisecondsSinceEpoch,
        }));
    surveys = [
      {...nps, 'retryDays': 7},
    ];
    await tester.pumpWidget(app());
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text(nps['question']! as String), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a survey only for signed-in people waits for identify',
      (tester) async {
    surveys = [
      {...nps, 'audience': 'identified'},
    ];
    await tester.pumpWidget(app());
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.text(nps['question']! as String), findsNothing);
    await unmount(tester);
  });

  testWidgets('a survey created while the app is open shows after a while',
      (tester) async {
    surveys = [];
    await tester.pumpWidget(app());
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.text(nps['question']! as String), findsNothing);

    // Created in Iteral meanwhile: picked up by the next lookup, then its delay.
    surveys = [nps];
    await tester.pump(const Duration(minutes: 5));
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text(nps['question']! as String), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('closing after a score still sends the score', (tester) async {
    await tester.pumpWidget(app());
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('iteral-score-3')));
    await tester.pumpAndSettle();
    // A tap beside the sheet closes it.
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    expect(sent.single.body['score'], 3);
    expect(sent.single.body.containsKey('text'), isFalse);
    expect(find.text('Thank you for your answer!'), findsNothing);
    await unmount(tester);
  });

  testWidgets('waits for the route named in pagePath, found by itself',
      (tester) async {
    surveys = [
      {...nps, 'delaySeconds': 0, 'pagePath': '/settings'},
    ];
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(app(navigatorKey: key));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text(nps['question']! as String), findsNothing);

    key.currentState!.pushNamed('/settings');
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text(nps['question']! as String), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('waits while the feedback window is open', (tester) async {
    await tester.pumpWidget(app());
    await tester.tap(find.byKey(const Key('iteral-launcher')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.text(nps['question']! as String), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text(nps['question']! as String), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('showSurvey asks a manual choice survey once', (tester) async {
    surveys = [
      {
        'id': 'pick',
        'kind': 'choice',
        'question': 'What do you use Wanderer for?',
        'followUp': '',
        'choices': ['Hiking', 'Cycling'],
        'trigger': 'manual',
        'delaySeconds': 0,
        'sample': 100,
        'pagePath': '',
      },
    ];
    await tester.pumpWidget(app());
    await tester.tap(find.text('Page /'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cycling'));
    await tester.pumpAndSettle();

    expect(sent.single.path, '/api/v1/intake/surveys/pick/responses');
    expect(sent.single.body['choice'], 'Cycling');
    expect(find.text('Thank you for your answer!'), findsOneWidget);

    await tester.tap(find.text('Page /'));
    await tester.pumpAndSettle();
    expect(find.text('What do you use Wanderer for?'), findsNothing);
    await unmount(tester);
  });
}
