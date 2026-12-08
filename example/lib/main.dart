import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:iteral_feedback/iteral_feedback.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where Iteral runs. Default: the local web dev server, which forwards /api to the
/// Functions emulator.
const iteralUrl =
    String.fromEnvironment('ITERAL_URL', defaultValue: 'http://localhost:5173');

/// The project's intake key. Default: the key `scripts/seed.mjs` creates for "Wanderer App".
const iteralKey = String.fromEnvironment('ITERAL_KEY',
    defaultValue: 'itk_demoWandererApp000000000000');

void main() => runApp(const DemoApp());

class DemoApp extends StatefulWidget {
  const DemoApp({super.key});

  @override
  State<DemoApp> createState() => _DemoAppState();
}

class _DemoAppState extends State<DemoApp> {
  Locale _locale = const Locale('de');

  @override
  Widget build(BuildContext context) {
    return IteralFeedback(
      apiKey: iteralKey,
      url: iteralUrl,
      appVersion: '1.0.0',
      child: MaterialApp(
        title: 'Wanderer',
        locale: _locale,
        supportedLocales: const [Locale('de'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(colorSchemeSeed: const Color(0xFF2E7D32)),
        darkTheme: ThemeData(
          colorSchemeSeed: const Color(0xFF2E7D32),
          brightness: Brightness.dark,
        ),
        initialRoute: '/',
        routes: {
          '/': (_) => const HomePage(),
          '/map': (_) => const MapPage(),
          '/settings': (_) => SettingsPage(
                locale: _locale,
                onLocale: (locale) => setState(() => _locale = locale),
              ),
        },
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _surveyId = TextEditingController();
  bool _signedIn = false;

  @override
  void dispose() {
    _surveyId.dispose();
    super.dispose();
  }

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _showSurvey() async {
    final id = _surveyId.text.trim();
    if (id.isEmpty) return;
    final shown = await IteralFeedback.showSurvey(context, id);
    if (!shown && mounted) {
      _snack('Nicht gezeigt: schon beantwortet, pausiert oder unbekannte ID.');
    }
  }

  Future<void> _resetSurveys() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('iteral.surveys.$iteralKey');
    if (!mounted) return;
    IteralFeedback.of(context).refreshSurveys();
    _snack('Zurückgesetzt. Automatische Umfragen erscheinen nach ihrer '
        'Verzögerung wieder.');
  }

  void _toggleSignIn(bool value) {
    final controller = IteralFeedback.of(context);
    if (value) {
      controller
        ..identify(
            id: 'user_4711', name: 'Anna Berger', email: 'anna@iteral.test')
        ..setContext({'plan': 'pro'});
    } else {
      controller
        ..identify()
        ..setContext({'plan': null});
    }
    setState(() => _signedIn = value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Wanderer')),
      body: ListView(
        // Room at the bottom, so the Iteral button does not cover the last entry.
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          const _Tour(
            name: 'Hohe Dirn',
            details: '12,4 km · 780 Hm · 4 h 30 min',
            color: Color(0xFF81C784),
          ),
          const _Tour(
            name: 'Rund um den Gleinkersee',
            details: '3,1 km · 40 Hm · 1 h',
            color: Color(0xFF64B5F6),
          ),
          const SizedBox(height: 16),
          _Section(
            title: 'Feedback',
            children: [
              Text(
                'Der Iteral-Button unten rechts ist auf jeder Seite da. '
                'Aus eigenem Code lässt sich das Iteral-Sheet ebenso öffnen:',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonal(
                    onPressed: () => IteralFeedback.show(context),
                    child: const Text('Problem melden'),
                  ),
                  FilledButton.tonal(
                    onPressed: () =>
                        IteralFeedback.show(context, kind: IteralKind.idea),
                    child: const Text('Idee vorschlagen'),
                  ),
                  OutlinedButton(
                    onPressed: () => IteralFeedback.showNews(context),
                    child: const Text('Neuigkeiten'),
                  ),
                  OutlinedButton(
                    onPressed: () => IteralFeedback.showReports(context),
                    child: const Text('Meine Meldungen'),
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Als Anna angemeldet'),
                subtitle: const Text(
                    'Sendet Konto-ID, Name, E-Mail und „plan: pro“ mit'),
                value: _signedIn,
                onChanged: _toggleSignIn,
              ),
            ],
          ),
          _Section(
            title: 'Umfragen',
            children: [
              Text(
                'Automatische Umfragen erscheinen nach ihrer Verzögerung von selbst. '
                'Umfragen „aus deinem Code“ zeigst du hier mit ihrer ID.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _surveyId,
                      decoration: const InputDecoration(
                        labelText: 'Umfrage-ID',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onSubmitted: (_) => _showSurvey(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                      onPressed: _showSurvey, child: const Text('Zeigen')),
                ],
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _resetSurveys,
                  child: const Text('Umfragen zurücksetzen'),
                ),
              ),
            ],
          ),
          _Section(
            title: 'Seiten (für Seitenfilter)',
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.map_outlined),
                title: const Text('Karte'),
                subtitle: const Text('/map'),
                onTap: () => Navigator.of(context).pushNamed('/map'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.settings_outlined),
                title: const Text('Einstellungen'),
                subtitle: const Text('/settings'),
                onTap: () => Navigator.of(context).pushNamed('/settings'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Tour extends StatelessWidget {
  const _Tour({required this.name, required this.details, required this.color});

  final String name;
  final String details;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 96,
            color: color,
            child: const Icon(Icons.landscape_outlined,
                size: 40, color: Colors.white),
          ),
          ListTile(title: Text(name), subtitle: Text(details)),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

class MapPage extends StatelessWidget {
  const MapPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Karte')),
      body: Container(
        color: const Color(0xFFE8F0E3),
        alignment: Alignment.center,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.place, size: 48, color: Color(0xFFD84315)),
            SizedBox(height: 8),
            Text('Hohe Dirn, 1.134 m'),
          ],
        ),
      ),
    );
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.locale, required this.onLocale});

  final Locale locale;
  final ValueChanged<Locale> onLocale;

  @override
  Widget build(BuildContext context) {
    final client = IteralFeedback.of(context).client;
    return Scaffold(
      appBar: AppBar(title: const Text('Einstellungen')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Sprache des SDK',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'de', label: Text('Deutsch')),
              ButtonSegment(value: 'en', label: Text('English')),
            ],
            selected: {locale.languageCode},
            onSelectionChanged: (s) => onLocale(Locale(s.first)),
          ),
          const SizedBox(height: 24),
          Text('Verbindung', style: Theme.of(context).textTheme.titleMedium),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Iteral'),
            subtitle: Text(iteralUrl),
          ),
          FutureBuilder(
            future: client.config(),
            builder: (context, snapshot) => ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Projekt'),
              subtitle: Text(snapshot.hasError
                  ? 'Nicht erreichbar: ${snapshot.error}'
                  : snapshot.data?.project ?? '…'),
            ),
          ),
        ],
      ),
    );
  }
}
