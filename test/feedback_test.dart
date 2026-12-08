import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iteral_feedback/iteral_feedback.dart';
import 'package:iteral_feedback/src/style.dart' show PrimaryButton, Toggle;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late List<Map<String, dynamic>> sent;
  late MockClient mock;

  setUp(() {
    sent = [];
    SharedPreferences.setMockInitialValues({});
    mock = MockClient((request) async {
      if (request.method == 'GET') {
        return http.Response(
            jsonEncode({'project': 'App', 'releases': []}), 200);
      }
      sent.add(jsonDecode(request.body) as Map<String, dynamic>);
      return http.Response(jsonEncode({'ok': true, 'id': 'r_7'}), 201);
    });
  });

  Widget app({Locale locale = const Locale('en'), bool launcher = true}) =>
      IteralFeedback(
        apiKey: 'itk_test',
        url: 'https://iteral.example.com',
        appVersion: '2.0.0',
        screenshots: false,
        launcher: launcher,
        httpClient: mock,
        child: MaterialApp(
          locale: locale,
          supportedLocales: const [Locale('en'), Locale('de')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () {
                    IteralFeedback.of(context)
                      ..identify(
                          id: 'u_4711', name: 'Anna', email: 'anna@example.com')
                      ..setContext({'plan': 'pro'});
                    IteralFeedback.show(context);
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

  final send = find.byKey(const Key('iteral-send'));

  testWidgets('sends a report from the window', (tester) async {
    await tester.pumpWidget(app());
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Send feedback'), findsOneWidget);
    // Signed in: the sheet says who sends instead of asking for an address.
    expect(find.text('Sent as Anna'), findsOneWidget);
    expect(find.byKey(const Key('iteral-email')), findsNothing);

    await tester.tap(find.text('Suggest an idea'));
    await tester.enterText(
        find.byKey(const Key('iteral-message')), 'Offline maps\nfor Austria');
    await tester.pump();
    await tester.tap(send);
    await tester.pumpAndSettle();

    expect(sent, hasLength(1));
    final body = sent.single;
    expect(body['kind'], 'idea');
    expect(body['message'], 'Offline maps\nfor Austria');
    expect(body['name'], 'Anna');
    expect(body['userId'], 'u_4711');
    expect(body['email'], 'anna@example.com');
    expect(body['appVersion'], '2.0.0');
    expect((body['context'] as Map)['plan'], 'pro');
    expect((body['context'] as Map).containsKey('platform'), isTrue);
    expect(body.containsKey('screenshot'), isFalse);

    expect(find.text('Send feedback'), findsNothing);
    expect(
        find.text('Thank you! Your feedback has been sent.'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Thank you! Your feedback has been sent.'), findsNothing);
  });

  testWidgets('speaks German and keeps the window open on errors',
      (tester) async {
    mock = MockClient((_) async =>
        http.Response('{"error":{"code":"internal","message":"x"}}', 500));
    await tester.pumpWidget(app(locale: const Locale('de')));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Feedback senden'), findsOneWidget);
    expect(find.text('Senden'), findsOneWidget);
    expect(tester.widget<PrimaryButton>(send).onPressed, isNull);

    await tester.enterText(
        find.byKey(const Key('iteral-message')), 'Absturz beim Teilen');
    await tester.pump();
    await tester.tap(send);
    await tester.pumpAndSettle();

    expect(find.text('Senden fehlgeschlagen. Bitte versuch es noch einmal.'),
        findsOneWidget);
    expect(find.text('Feedback senden'), findsOneWidget);
  });

  testWidgets('the floating button opens the window with a screenshot',
      (tester) async {
    await tester.pumpWidget(
      IteralFeedback(
        apiKey: 'itk_test',
        url: 'https://iteral.example.com',
        httpClient: mock,
        child: const MaterialApp(home: Scaffold(body: Text('Wanderer'))),
      ),
    );
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('iteral-launcher')));
      // toImage is real async work: give it a moment outside the fake clock.
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.text('Send feedback'), findsOneWidget);
    expect(find.text('Attach screenshot'), findsOneWidget);

    // The row switches the screenshot off; there is no preview to open.
    expect(find.byType(Image), findsNothing);
    await tester.tap(find.text('Attach screenshot'));
    await tester.pump();
    expect(
        tester.widget<Toggle>(find.byKey(const Key('iteral-screenshot'))).value,
        isFalse);

    // A tap beside the sheet closes it.
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('Send feedback'), findsNothing);
  });

  testWidgets('without a signed-in person, asks for an optional email',
      (tester) async {
    await tester.pumpWidget(IteralFeedback(
      apiKey: 'itk_test',
      url: 'https://iteral.example.com',
      screenshots: false,
      httpClient: mock,
      child: const MaterialApp(home: Scaffold(body: Text('Wanderer'))),
    ));
    await tester.tap(find.byKey(const Key('iteral-launcher')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('iteral-sender')), findsNothing);

    await tester.enterText(find.byKey(const Key('iteral-message')), 'Crash');
    await tester.enterText(
        find.byKey(const Key('iteral-email')), 'hiker@example.com');
    await tester.pump();
    await tester.tap(send);
    await tester.pumpAndSettle();

    final body = sent.single;
    expect(body['email'], 'hiker@example.com');
    expect(body['userId'], isNull);
    expect(body['name'], isNull);
  });

  testWidgets('dragging the sheet down closes it', (tester) async {
    await tester.pumpWidget(app());
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Send feedback'), findsOneWidget);

    // A short drag springs back.
    await tester.drag(find.text('Send feedback'), const Offset(0, 40));
    await tester.pumpAndSettle();
    expect(find.text('Send feedback'), findsOneWidget);

    await tester.drag(find.text('Send feedback'), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(find.text('Send feedback'), findsNothing);
  });

  testWidgets('shows new release notes once, with a badge until then',
      (tester) async {
    final releasedAt = DateTime.now().subtract(const Duration(days: 2));
    mock = MockClient((request) async => http.Response(
          jsonEncode({
            'project': 'App',
            'releases': [
              {
                'version': '0.9.0',
                'name': 'Beta start',
                'releasedAt': releasedAt.toUtc().toIso8601String(),
                'notes': 'Hello **hikers**.\n\n### Fixes\n- GPS gap',
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ));
    await tester.pumpWidget(IteralFeedback(
      apiKey: 'itk_test',
      url: 'https://iteral.example.com',
      screenshots: false,
      httpClient: mock,
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => IconButton(
              icon: const IteralNewsBadge(child: Icon(Icons.campaign)),
              onPressed: () => IteralFeedback.show(context),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    Badge badge() => tester.widget<Badge>(find.byType(Badge).first);
    expect(badge().isLabelVisible, isTrue);
    expect(find.byKey(const Key('iteral-launcher-dot')), findsOneWidget);

    await tester.tap(find.byIcon(Icons.campaign));
    await tester.pumpAndSettle();
    await tester.tap(find.text('What’s new'));
    await tester.pumpAndSettle();

    expect(find.text('0.9.0 · Beta start'), findsOneWidget);
    expect(find.text('New'), findsOneWidget);
    expect(find.text('Fixes'), findsOneWidget);
    expect(find.textContaining('GPS gap', findRichText: true), findsOneWidget);
    expect(badge().isLabelVisible, isFalse);
    expect(find.byKey(const Key('iteral-launcher-dot')), findsNothing);

    // Back to the form, then the system back button closes the window.
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Send feedback'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Send feedback'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('iteral.news.itk_test'), isNotNull);
  });

  testWidgets('back closes the window before the app pops a route',
      (tester) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(IteralFeedback(
      apiKey: 'itk_test',
      url: 'https://iteral.example.com',
      screenshots: false,
      httpClient: mock,
      child: MaterialApp(
        navigatorKey: key,
        routes: {
          '/': (_) => const Scaffold(body: Text('Home')),
          '/map': (_) => const Scaffold(body: Text('Map')),
        },
      ),
    ));
    key.currentState!.pushNamed('/map');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('iteral-launcher')));
    await tester.pumpAndSettle();
    expect(find.text('Send feedback'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Send feedback'), findsNothing);
    expect(find.text('Map'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('without the button, only show() opens the window',
      (tester) async {
    await tester.pumpWidget(app(launcher: false));
    expect(find.byKey(const Key('iteral-launcher')), findsNothing);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Send feedback'), findsOneWidget);
  });

  testWidgets('ignores the theme of the app', (tester) async {
    await tester.pumpWidget(IteralFeedback(
      apiKey: 'itk_test',
      url: 'https://iteral.example.com',
      screenshots: false,
      httpClient: mock,
      child: MaterialApp(
        theme: ThemeData(colorSchemeSeed: Colors.green),
        home: const Scaffold(body: Text('Wanderer')),
      ),
    ));
    await tester.tap(find.byKey(const Key('iteral-launcher')));
    await tester.pumpAndSettle();
    final title = tester.widget<Text>(find.text('Send feedback'));
    final style =
        DefaultTextStyle.of(tester.element(find.text('Send feedback')))
            .style
            .merge(title.style);
    expect(style.color, const Color(0xFF18181B));
  });
}
