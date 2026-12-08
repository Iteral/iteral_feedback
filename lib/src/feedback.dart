import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show PredictiveBackEvent;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'client.dart';
import 'layer.dart';
import 'news.dart';
import 'panel.dart';
import 'strings.dart';
import 'survey_rules.dart';

/// Wraps your app so people can send feedback from anywhere in it:
///
/// ```dart
/// runApp(
///   IteralFeedback(
///     apiKey: 'itk_…',
///     url: 'https://your-iteral.web.app',
///     appVersion: '1.4.0',
///     child: const MyApp(),
///   ),
/// );
/// ```
///
/// A small "Feedback" button then sits bottom right on every screen. It opens Iteral's
/// own bottom sheet: in Iteral's colours and type (Inter, light or dark after the
/// device), never in your app's theme, so people can tell it apart from the app. The
/// sheet has the report form, a screenshot of the screen, and "What's new" with your
/// release notes; it closes when dragged down, on the back button or a tap beside it.
///
/// Rather use your own menu entry? Set [launcher] to false and call
/// [IteralFeedback.show] (or [IteralFeedback.showNews]) from it.
///
/// When your team asks something about a report, the person reads and answers it in
/// the sheet under "My reports" (the launcher shows a dot); with an email address they
/// also get an email. [showReports] opens the list from your own menu.
///
/// Surveys your team sets up in Iteral show as a small sheet: automatic ones by
/// themselves once due (on opening, from a day of use or from a date), the others
/// through [showSurvey]. How often a person is asked is set in Iteral too.
///
/// Put it above `MaterialApp`, so the button floats above every route and screenshots
/// show the whole screen (without Iteral's own button).
class IteralFeedback extends StatefulWidget {
  /// Creates the feedback scope.
  const IteralFeedback({
    super.key,
    required this.apiKey,
    required this.url,
    required this.child,
    this.appVersion,
    this.strings,
    this.screenshots = true,
    this.news = true,
    this.surveys = true,
    this.replies = true,
    this.launcher = true,
    this.launcherPadding = const EdgeInsets.all(16),
    this.navigatorKey,
    this.httpClient,
  });

  /// The project's public intake key (`itk_…`), from Iteral: project menu → In-app feedback.
  final String apiKey;

  /// Your Iteral instance, e.g. `https://your-iteral.web.app`.
  final String url;

  /// Your app's version; "Found in" on the issue, matched to the release with the
  /// same version. For betas, version and build: `1.4.0+43` (see the README).
  final String? appVersion;

  /// Custom texts. By default English or German, following the app's locale.
  final IteralStrings? strings;

  /// Whether a screenshot of the current screen is offered with each report.
  final bool screenshots;

  /// Whether "What's new" (your release notes from Iteral) is loaded and offered.
  final bool news;

  /// Whether surveys set to show automatically are loaded and shown.
  final bool surveys;

  /// Whether people read and answer your team's follow-up questions in the sheet
  /// ("My reports"). The reports they send are remembered on the device for that.
  /// Without it, questions reach them only by email, if they gave an address.
  final bool replies;

  /// Whether the floating "Feedback" button is shown. Without it, open the window with
  /// [IteralFeedback.show] from your own button or menu.
  final bool launcher;

  /// Distance of the button from the screen's bottom right corner, on top of the safe
  /// area. Raise `bottom` if it would cover a bottom bar or a floating action button.
  final EdgeInsets launcherPadding;

  /// Optional: the key you pass to `MaterialApp.navigatorKey`. Iteral finds your app's
  /// navigator by itself (for the route name and for surveys limited to a page); pass
  /// it only if you have several and the first is not the one that matters.
  final GlobalKey<NavigatorState>? navigatorKey;

  /// For tests.
  final http.Client? httpClient;

  /// Your app.
  final Widget child;

  /// The controller of the nearest [IteralFeedback].
  static IteralFeedbackController of(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<_Scope>();
    assert(scope != null,
        'No IteralFeedback above this context. Wrap your app in IteralFeedback.');
    return scope!.controller;
  }

  /// Opens Iteral's feedback window. The future completes when it closes.
  static Future<void> show(BuildContext context,
          {IteralKind kind = IteralKind.bug}) =>
      of(context).show(context, kind: kind);

  /// Opens "What's new" in Iteral's window: the release notes your team published.
  static Future<void> showNews(BuildContext context) =>
      of(context).showNews(context);

  /// Opens "My reports": the reports sent from this device, with your team's
  /// follow-up questions and the person's answers.
  static Future<void> showReports(BuildContext context) =>
      of(context).showReports(context);

  /// Asks the survey [id] (Iteral: Feedback → Surveys), e.g. after a purchase. Only once
  /// per person; returns whether it was shown.
  static Future<bool> showSurvey(BuildContext context, String id) =>
      of(context).showSurvey(context, id);

  @override
  State<IteralFeedback> createState() => _IteralFeedbackState();
}

class _IteralFeedbackState extends State<IteralFeedback>
    with WidgetsBindingObserver {
  final _boundary = GlobalKey();
  late IteralFeedbackController _controller = _create();

  @override
  void initState() {
    super.initState();
    // Registered before the app's own observer (we sit above MaterialApp), so the
    // back button closes Iteral's window before it pops a route of the app.
    WidgetsBinding.instance.addObserver(this);
    _controller.refreshNews();
    _controller.refreshReplies();
    _controller._scheduleSurveys();
    _controller._startSurveyRefresh();
    _controller._syncLocaleSoon();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller._dispose();
    super.dispose();
  }

  @override
  Future<bool> didPopRoute() async => _controller._back();

  /// Back in the foreground: surveys and release notes created meanwhile count too.
  /// In the background nothing is loaded.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller
        .._toForeground()
        ..refreshNews()
        ..refreshReplies()
        ..refreshSurveys()
        .._startSurveyRefresh();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      // Time in the background doesn't count: the delay pauses until the app is back.
      _controller._surveyRefresh?.cancel();
      _controller._surveyTimer?.cancel();
      _controller._toBackground();
    }
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) =>
      _controller._canGoBack;

  @override
  void handleCommitBackGesture() => _controller._back();

  IteralFeedbackController _create() => IteralFeedbackController._(
        client: IteralClient(
            apiKey: widget.apiKey,
            url: widget.url,
            httpClient: widget.httpClient),
        boundary: _boundary,
        widget: widget,
      );

  @override
  void didUpdateWidget(IteralFeedback old) {
    super.didUpdateWidget(old);
    if (old.apiKey != widget.apiKey || old.url != widget.url) {
      final previous = _controller.._dispose();
      _controller = _create()
        .._person = previous._person
        .._context.addAll(previous._context);
      _controller.refreshNews();
      _controller.refreshReplies();
      _controller._scheduleSurveys();
      _controller._startSurveyRefresh();
    } else {
      _controller._widget = widget;
    }
    // The app may have switched language.
    _controller._syncLocaleSoon();
  }

  @override
  Widget build(BuildContext context) {
    return _Scope(
      controller: _controller,
      child: IteralLayer(
        host: _controller._host,
        child: RepaintBoundary(key: _boundary, child: widget.child),
      ),
    );
  }
}

class _Scope extends InheritedWidget {
  const _Scope({required this.controller, required super.child});

  final IteralFeedbackController controller;

  @override
  bool updateShouldNotify(_Scope old) => old.controller != controller;
}

/// Opens Iteral's window and remembers who is using the app.
class IteralFeedbackController {
  IteralFeedbackController._({
    required this.client,
    required GlobalKey boundary,
    required IteralFeedback widget,
  })  : _boundary = boundary,
        _widget = widget {
    final locale = _supported(null);
    _model = LayerModel(
      locale: locale,
      strings: widget.strings ?? IteralStrings.forLocale(locale),
    );
    _host = _Host(this);
    void dot() => _hasDot.value = _hasNews.value || _hasReplies.value;
    _hasNews.addListener(dot);
    _hasReplies.addListener(dot);
  }

  /// The client that sends reports; use it for your own UI.
  final IteralClient client;
  final GlobalKey _boundary;
  IteralFeedback _widget;
  late final LayerModel _model;
  late final _Host _host;
  ({String? id, String? name, String? email}) _person =
      (id: null, name: null, email: null);
  final Map<String, String> _context = {};
  final ValueNotifier<bool> _hasNews = ValueNotifier(false);
  final ValueNotifier<bool> _hasReplies = ValueNotifier(false);
  final ValueNotifier<bool> _hasDot = ValueNotifier(false);
  List<IteralRelease> _releases = const [];
  bool _disposed = false;

  /// True while a release is new to this person (see [IteralNewsBadge]).
  ValueListenable<bool> get hasNews => _hasNews;

  /// True while the team wrote something the person has not read yet ("My reports").
  /// Put a dot on your own menu entry with it.
  ValueListenable<bool> get hasReplies => _hasReplies;

  /// Released versions with notes, newest first. Empty until loaded.
  List<IteralRelease> get releases => _releases;

  /// Whether Iteral's window is open.
  bool get isOpen => _model.view != null;

  void _dispose() {
    _disposed = true;
    _surveyTimer?.cancel();
    _surveyRefresh?.cancel();
  }

  /// Who is using the app, e.g. after sign-in: [id] is their account in your app
  /// (shown on the issue, to look them up). With a [name] or [email] the sheet says
  /// "Sent as …" instead of asking for an email address. Call it without arguments
  /// after sign-out; reports then go out without an account, as before sign-in.
  void identify({String? id, String? name, String? email}) =>
      _person = (id: id, name: name, email: email);

  /// Extra details sent with every report (plan, feature flags …). `null` removes a key.
  void setContext(Map<String, Object?> context) {
    for (final MapEntry(:key, :value) in context.entries) {
      if (value == null) {
        _context.remove(key);
      } else {
        _context[key] = value.toString();
      }
    }
  }

  // ---- The app around us ---------------------------------------------------------------

  NavigatorState? _foundNavigator;

  /// The app's navigator: the one given, else the first one below us.
  NavigatorState? _navigator() {
    final given = _widget.navigatorKey?.currentState;
    if (given != null) return given;
    if (_foundNavigator case final found? when found.mounted) return found;
    NavigatorState? found;
    void visit(Element element) {
      if (found != null) return;
      if (element is StatefulElement && element.state is NavigatorState) {
        found = element.state as NavigatorState;
      } else {
        element.visitChildElements(visit);
      }
    }

    try {
      _boundary.currentContext?.visitChildElements(visit);
    } catch (_) {
      return null; // Called while the tree is being built: try again later.
    }
    return _foundNavigator = found;
  }

  /// The route on top of the app's navigator.
  Route<Object?>? _topRoute() {
    Route<Object?>? top;
    _navigator()?.popUntil((route) {
      top = route;
      return true;
    });
    return top;
  }

  /// [locale] if the window can speak it (texts and text-field menus), else English.
  static Locale _supported(Locale? locale) {
    final language = Locale(
        (locale ?? WidgetsBinding.instance.platformDispatcher.locale)
            .languageCode);
    return GlobalMaterialLocalizations.delegate.isSupported(language) &&
            GlobalCupertinoLocalizations.delegate.isSupported(language)
        ? language
        : const Locale('en');
  }

  /// Follows the app's language: from [context] if given, else from the app's navigator.
  void _syncLocale([BuildContext? context]) {
    if (_disposed) return;
    final source = context ?? _navigator()?.context;
    final locale =
        _supported(source == null ? null : Localizations.maybeLocaleOf(source));
    final strings = _widget.strings ?? IteralStrings.forLocale(locale);
    if (locale != _model.locale || strings != _model.strings) {
      _model.update(() {
        _model
          ..locale = locale
          ..strings = strings;
      });
    }
  }

  void _syncLocaleSoon() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncLocale());

  // ---- The window --------------------------------------------------------------------

  Map<String, String> _details = const {};
  Completer<void>? _windowClosed;

  /// Opens Iteral's feedback window. [context] (below your `MaterialApp`) tells the
  /// window the app's language and the current route.
  Future<void> show(BuildContext context, {IteralKind kind = IteralKind.bug}) =>
      _openForm(kind: kind, context: context);

  Future<void> _openForm(
      {IteralKind kind = IteralKind.bug, BuildContext? context}) {
    if (_model.view != null) {
      _model.update(() {
        _model
          ..view = PanelView.form
          ..alone = false;
      });
      return _windowClosed!.future;
    }
    final closed = _windowClosed = Completer<void>();
    _syncLocale(context);
    _details = _deviceContext(context);
    unawaited(() async {
      final screenshot = _widget.screenshots ? await _capture() : null;
      if (_disposed || closed.isCompleted) return;
      _hideSurvey();
      _model.update(() {
        _model
          ..view = PanelView.form
          ..alone = false
          ..sentWithReplies = false
          ..session += 1
          ..kind = kind
          ..screenshot = screenshot
          ..name = _person.name
          ..email = _person.email;
      });
    }());
    return closed.future;
  }

  /// Closes Iteral's window.
  void close() {
    if (_model.view == null) return;
    _model.update(() {
      _model
        ..view = null
        ..screenshot = null;
    });
    _windowClosed?.complete();
    _windowClosed = null;
  }

  Future<void> _send(FeedbackDraft draft) async {
    final sent = await client.sendReport(
      IteralReport(
        kind: draft.kind,
        message: draft.message,
        email: draft.email,
        userId: _person.id,
        name: _person.name,
        appVersion: _widget.appVersion,
        context: _details,
        screenshotPng: draft.withScreenshot ? _model.screenshot : null,
        replies: _widget.replies,
      ),
    );
    final token = _widget.replies ? sent.token : null;
    if (token != null) {
      await _keepToken(token);
      unawaited(refreshReplies());
    }
    if (_model.view != null) {
      _model.update(() {
        _model
          ..view = PanelView.done
          ..sentWithReplies = token != null;
      });
    }
  }

  bool get _canGoBack => _model.view != null || _model.survey != null;

  /// The system back button: closes what Iteral shows, if anything.
  bool _back() {
    if (_model.view case final view?) {
      if (view == PanelView.thread) {
        _model.update(() {
          _model
            ..view = PanelView.mine
            ..threadToken = null
            ..thread = null;
        });
      } else if ((view == PanelView.news || view == PanelView.mine) &&
          !_model.alone) {
        _model.update(() => _model.view = PanelView.form);
      } else {
        close();
      }
      return true;
    }
    if (_model.survey case final survey?) {
      _surveyClosed(survey);
      return true;
    }
    return false;
  }

  /// A PNG of the app's screen, at most 1280 px on the long side. Null if unavailable.
  Future<Uint8List?> _capture() async {
    try {
      final context = _boundary.currentContext;
      final boundary = context?.findRenderObject();
      if (context == null ||
          boundary is! RenderRepaintBoundary ||
          !boundary.hasSize) {
        return null;
      }
      final longest = math.max(boundary.size.width, boundary.size.height);
      final ratio =
          math.min(MediaQuery.devicePixelRatioOf(context), 1280 / longest);
      final image = await boundary.toImage(pixelRatio: ratio);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return bytes?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  /// Device, language, screen and route, plus whatever [setContext] added.
  Map<String, String> _deviceContext(BuildContext? context) {
    final source = context ?? _navigator()?.context ?? _boundary.currentContext;
    final size = source == null
        ? ui.PlatformDispatcher.instance.implicitView?.physicalSize
        : MediaQuery.maybeSizeOf(source);
    final route =
        (context == null ? null : ModalRoute.of(context))?.settings.name ??
            _topRoute()?.settings.name;
    return {
      'platform': _platform(),
      'locale': (source == null ? null : Localizations.maybeLocaleOf(source))
              ?.toLanguageTag() ??
          ui.PlatformDispatcher.instance.locale.toLanguageTag(),
      if (size != null)
        'screen': '${size.width.round()}×${size.height.round()}',
      if (route != null) 'route': route,
      ..._context,
    };
  }

  /// "iOS 27.2", "macOS 26.1"; elsewhere the name and the OS's own version string.
  static String _platform() {
    if (kIsWeb) return 'Web';
    final raw = Platform.operatingSystemVersion;
    switch (Platform.operatingSystem) {
      case 'ios':
        final version = RegExp(r'(\d+(?:\.\d+)+)').firstMatch(raw)?.group(1);
        return version == null ? 'iOS' : 'iOS $version';
      case 'macos':
        final version = RegExp(r'(\d+(?:\.\d+)+)').firstMatch(raw)?.group(1);
        return version == null ? 'macOS' : 'macOS $version';
      case 'android':
        return 'Android $raw';
      case 'windows':
        return 'Windows $raw';
      case 'linux':
        return 'Linux $raw';
      default:
        return '${Platform.operatingSystem} $raw';
    }
  }

  // ---- What's new --------------------------------------------------------------------

  String get _seenKey => 'iteral.news.${client.apiKey}';

  Future<DateTime?> _seenUntil() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return DateTime.tryParse(prefs.getString(_seenKey) ?? '');
    } catch (_) {
      return null;
    }
  }

  /// Loads the release notes again (done once on start).
  Future<void> refreshNews() async {
    if (!_widget.news) return;
    try {
      _releases = await client.changelog();
      final latest = _releases.firstOrNull;
      _hasNews.value = latest != null &&
          isNewRelease(latest, await _seenUntil(), DateTime.now());
      if (!_disposed) _model.update(() => _model.releases = _releases);
    } catch (_) {
      // "What's new" is a bonus: without it, feedback works as before.
    }
  }

  /// Opens "What's new" in Iteral's window and marks every release as seen.
  Future<void> showNews(BuildContext context) => _openNews(context: context);

  Future<void> _openNews({BuildContext? context}) async {
    if (_releases.isEmpty) await refreshNews();
    if (_releases.isEmpty || _disposed) return;
    final seen = await _seenUntil();
    _hasNews.value = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          _seenKey, _releases.first.releasedAt.toUtc().toIso8601String());
    } catch (_) {
      // Without storage the dot simply comes back next time.
    }
    if (_disposed) return;
    if (context != null && context.mounted) _syncLocale(context);
    final alone = _model.view == null;
    if (alone) {
      _windowClosed = Completer<void>();
      _hideSurvey();
    }
    _model.update(() {
      _model
        ..releases = _releases
        ..seenUntil = seen
        ..view = PanelView.news;
      if (alone) {
        _model
          ..alone = true
          ..session += 1;
      }
    });
  }

  // ---- My reports --------------------------------------------------------------------

  /// Tokens of the reports sent from this device (see [IteralClient.sendReport]).
  String get _threadsKey => 'iteral.threads.${client.apiKey}';

  /// Tokens kept, at most (the newest), as in the web widget.
  static const _maxTokens = 50;

  Future<List<String>> _tokens() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_threadsKey) ?? const [];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _keepToken(String token) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = [
        ...(prefs.getStringList(_threadsKey) ?? const <String>[])
            .where((t) => t != token),
        token,
      ];
      await prefs.setStringList(
          _threadsKey, list.sublist(math.max(0, list.length - _maxTokens)));
    } catch (_) {
      // Without storage, questions still come by email if there is an address.
    }
  }

  /// Loads "My reports" again: done on start, when the app comes back to the
  /// foreground and when the list opens. Updates [hasReplies].
  Future<void> refreshReplies() async {
    if (!_widget.replies || _disposed) return;
    final tokens = await _tokens();
    if (tokens.isEmpty || _disposed) return;
    _model.update(() {
      _model
        ..threadsLoading = true
        ..threadsFailed = false;
    });
    try {
      final threads = await client.threads(tokens);
      if (_disposed) return;
      _hasReplies.value = threads.any((t) => t.unread);
      _model.update(() {
        _model
          ..threads = threads
          ..threadsLoading = false;
      });
    } catch (_) {
      // A bonus as well: the form works without it.
      if (!_disposed) {
        _model.update(() {
          _model
            ..threadsLoading = false
            ..threadsFailed = true;
        });
      }
    }
  }

  /// Opens "My reports" in Iteral's window.
  Future<void> showReports(BuildContext context) {
    if (context.mounted) _syncLocale(context);
    _openMine();
    return _windowClosed?.future ?? Future.value();
  }

  void _openMine() {
    if (_disposed) return;
    final closed = _model.view == null;
    if (closed) {
      _windowClosed = Completer<void>();
      _hideSurvey();
    }
    _model.update(() {
      // Opened by itself or after sending: back closes the window.
      if (closed || _model.view == PanelView.done) _model.alone = true;
      if (closed) _model.session += 1;
      _model
        ..view = PanelView.mine
        ..threadToken = null
        ..thread = null;
    });
    unawaited(refreshReplies());
  }

  Future<void> _openThread(String token) async {
    _model.update(() {
      _model
        ..view = PanelView.thread
        ..threadToken = token
        ..thread = null
        ..threadFailed = false;
    });
    await _loadThread(token);
  }

  /// Loads the open conversation and marks it read: no dot, and no email for it.
  Future<void> _loadThread(String token) async {
    try {
      final thread = await client.thread(token);
      if (_disposed || _model.threadToken != token) return;
      _model.update(() => _model.thread = thread);
    } catch (_) {
      if (!_disposed && _model.threadToken == token) {
        _model.update(() => _model.threadFailed = true);
      }
      return;
    }
    try {
      await client.markThreadRead(token);
    } catch (_) {
      return; // Still unread: the dot stays, the email may come.
    }
    if (_disposed) return;
    final threads = [
      for (final t in _model.threads)
        t.token == token
            ? IteralThreadSummary(
                token: t.token, title: t.title, unread: false, last: t.last)
            : t,
    ];
    _hasReplies.value = threads.any((t) => t.unread);
    _model.update(() => _model.threads = threads);
  }

  Future<void> _reply(String token, String body) async {
    await client.reply(token, body);
    await _loadThread(token);
    unawaited(refreshReplies());
  }

  // ---- Surveys ----------------------------------------------------------------------

  List<IteralSurvey>? _surveys;

  /// Days between two automatic surveys (project setting), from the API.
  int _cooldownDays = 14;
  Timer? _surveyTimer;
  Map<String, String> _surveyDetails = const {};

  /// A session ends after this long in the background; the next one counts from zero.
  static const sessionGap = Duration(minutes: 30);

  // Time in the foreground this session: a survey's delay counts it, so a short trip
  // to another app pauses the delay instead of starting it again.
  Duration _sessionTime = Duration.zero;
  DateTime? _foregroundSince = DateTime.now();
  DateTime? _backgroundSince;

  /// When the app was opened or last came back to the foreground.
  DateTime _shownSince = DateTime.now();

  Duration get _inForeground {
    final since = _foregroundSince;
    return since == null
        ? _sessionTime
        : _sessionTime + DateTime.now().difference(since);
  }

  void _toBackground() {
    if (_foregroundSince == null) return; // hidden, then paused
    _sessionTime = _inForeground;
    _foregroundSince = null;
    _backgroundSince = DateTime.now();
  }

  void _toForeground() {
    if (_foregroundSince != null) return;
    final away = _backgroundSince;
    if (away != null && DateTime.now().difference(away) >= sessionGap) {
      _sessionTime = Duration.zero;
    }
    _foregroundSince = _shownSince = DateTime.now();
    _backgroundSince = null;
  }

  String get _surveysKey => 'iteral.surveys.${client.apiKey}';

  /// What this device remembers about the surveys (see survey_rules.dart).
  Future<SurveyMemory> _surveyMemory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return SurveyMemory.read(
          jsonDecode(prefs.getString(_surveysKey) ?? '{}'), DateTime.now());
    } catch (_) {
      return SurveyMemory(); // Unreadable: start over.
    }
  }

  Future<void> _rememberSurveys(SurveyMemory memory) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_surveysKey, jsonEncode(memory.toJson()));
    } catch (_) {
      // Without storage the survey may come back next time.
    }
  }

  /// Changes the stored memory.
  Future<void> _updateSurveys(void Function(SurveyMemory memory) change) async {
    final memory = await _surveyMemory();
    change(memory);
    await _rememberSurveys(memory);
  }

  Future<List<IteralSurvey>> _loadSurveys() async {
    if (_surveys case final surveys?) return surveys;
    try {
      final list = await client.surveyList();
      _cooldownDays = list.cooldownDays;
      return _surveys = list.surveys;
    } catch (_) {
      return const []; // Surveys are a bonus; try again on the next start.
    }
  }

  /// Whether [survey] may show now; draws this person's sample roll once.
  bool _due(IteralSurvey survey, SurveyMemory memory,
      {required String? path, required bool requested}) {
    final roll = memory.rolls[survey.id] ??= math.Random().nextDouble() * 100;
    return surveyDue(
      survey,
      memory,
      now: DateTime.now(),
      path: path,
      identified: _person.id != null,
      roll: roll,
      cooldownDays: _cooldownDays,
      requested: requested,
    );
  }

  /// How often surveys are looked up again while the app is in the foreground, so a
  /// survey created during a long session still reaches it.
  static const surveyRefreshInterval = Duration(minutes: 5);

  Timer? _surveyRefresh;

  void _startSurveyRefresh() {
    _surveyRefresh?.cancel();
    if (!_widget.surveys || _disposed) return;
    _surveyRefresh =
        Timer.periodic(surveyRefreshInterval, (_) => refreshSurveys());
  }

  /// Loads the surveys again right away (done by itself on start, when the app comes
  /// back to the foreground and every five minutes in between). Automatic surveys due
  /// for this person then show once the session has lasted their delay (time in the
  /// foreground). Does nothing while one is waiting for its delay or showing.
  void refreshSurveys() {
    if (_disposed || _surveyTimer?.isActive == true || _model.survey != null) {
      return;
    }
    _surveys = null;
    _scheduleSurveys();
  }

  /// Counts today as a day of use, picks the automatic surveys due for this person and
  /// waits until the session has lasted the first one's delay. Never right as the app
  /// opens or comes back: at least 5 seconds (or the delay itself, if shorter).
  Future<void> _scheduleSurveys() async {
    if (!_widget.surveys) return;
    final surveys = await _loadSurveys();
    final memory = await _surveyMemory();
    memory.countUsageDay(localDay(DateTime.now()));
    final candidates = [
      // The screen is checked when the delay is over.
      for (final survey in surveys)
        if (_due(survey, memory, path: null, requested: false)) survey,
    ];
    await _rememberSurveys(memory);
    if (candidates.isEmpty || _disposed) return;
    final delay = Duration(seconds: math.max(0, candidates.first.delaySeconds));
    final minimum = delay < _minWait ? delay : _minWait;
    final wait = _maxOf(delay - _inForeground,
        minimum - DateTime.now().difference(_shownSince));
    _surveyTimer?.cancel();
    _surveyTimer = Timer(wait, () => _tryAutoSurvey(candidates));
  }

  static const _minWait = Duration(seconds: 5);

  static Duration _maxOf(Duration a, Duration b) {
    final longer = a > b ? a : b;
    return longer.isNegative ? Duration.zero : longer;
  }

  /// Shows the first candidate still due on the current route, unless Iteral's window or
  /// a dialog of the app is open; otherwise looks again soon.
  Future<void> _tryAutoSurvey(List<IteralSurvey> candidates) async {
    if (_disposed) return;
    final top = _topRoute();
    final name = top?.settings.name ?? '';
    final busy =
        _model.view != null || _model.survey != null || top is PopupRoute;
    final memory = busy ? null : await _surveyMemory();
    if (_disposed) return;
    if (memory != null) {
      // Meanwhile shown elsewhere or no longer due (cool-down, end date): stop looking.
      candidates = [
        for (final s in candidates)
          if (_due(s, memory, path: null, requested: false)) s,
      ];
      if (candidates.isEmpty) return;
    }
    final survey = memory == null
        ? null
        : candidates
            .where((s) => _due(s, memory, path: name, requested: false))
            .firstOrNull;
    if (survey == null) {
      _surveyTimer =
          Timer(const Duration(seconds: 5), () => _tryAutoSurvey(candidates));
      return;
    }
    unawaited(_present(survey));
  }

  /// Asks the survey [id] if it is meant for this person (audience, sample, end date)
  /// and they have not answered it yet, or it is time to ask again. Returns whether it
  /// was shown; the future completes once the card is gone.
  Future<bool> showSurvey(BuildContext context, String id) async {
    if (_canGoBack) return false;
    final survey = (await _loadSurveys()).where((s) => s.id == id).firstOrNull;
    if (survey == null) return false;
    final memory = await _surveyMemory();
    final due = _due(survey, memory, path: null, requested: true);
    await _rememberSurveys(memory);
    if (!due || !context.mounted || _canGoBack) return false;
    await _present(survey, context);
    return true;
  }

  /// Shows [survey]: asked for by the app when [context] is given, by itself otherwise.
  Future<void> _present(IteralSurvey survey, [BuildContext? context]) async {
    _surveyTimer?.cancel();
    _syncLocale(context);
    final details = _deviceContext(context);
    await _updateSurveys(
        (m) => m.shown(survey.id, DateTime.now(), automatic: context == null));
    if (_disposed) return;
    final active = ActiveSurvey(survey, _model.strings);
    _surveyDetails = details;
    // A keyboard the app left open would only push the sheet up.
    FocusManager.instance.primaryFocus?.unfocus();
    _model.update(() => _model.survey = active);
    await active.closed.future;
  }

  void _sendSurvey(ActiveSurvey active) {
    final draft = active.draft;
    if (active.sent || !draft.hasAnswer) return;
    active.sent = true;
    unawaited(client
        .answerSurvey(
          active.survey.id,
          IteralSurveyAnswer(
            score: draft.score,
            choice: draft.choice,
            text: draft.text,
            userId: _person.id,
            name: _person.name,
            email: _person.email,
            appVersion: _widget.appVersion,
            context: _surveyDetails,
          ),
        )
        // A lost answer is not worth bothering the person about.
        .catchError((Object _) {}));
  }

  void _surveyClosed(ActiveSurvey active) {
    _sendSurvey(active);
    if (!active.closed.isCompleted) {
      unawaited(_updateSurveys(
          (m) => m.outcome(active.survey.id, answered: active.sent)));
    }
    if (identical(_model.survey, active)) {
      _model.update(() => _model.survey = null);
    }
    if (!active.closed.isCompleted) active.closed.complete();
  }

  /// The window takes the card's place: what was answered so far still counts.
  void _hideSurvey() {
    if (_model.survey case final survey?) _surveyClosed(survey);
  }
}

/// The controller as the layer sees it.
class _Host implements LayerHost {
  _Host(this._c);

  final IteralFeedbackController _c;

  @override
  LayerModel get model => _c._model;

  @override
  ValueListenable<bool> get hasNews => _c._hasNews;

  @override
  bool get showLauncher => _c._widget.launcher;

  @override
  EdgeInsets get launcherPadding => _c._widget.launcherPadding;

  @override
  void toggle() => _c.isOpen ? _c.close() : _c._openForm();

  @override
  void close() => _c.close();

  @override
  void openNews() => _c._openNews();

  @override
  ValueListenable<bool> get hasDot => _c._hasDot;

  @override
  void openMine() => _c._openMine();

  @override
  void openThread(String token) => _c._openThread(token);

  @override
  void back() => _c._back();

  @override
  Future<void> reply(String token, String body) => _c._reply(token, body);

  @override
  Future<void> send(FeedbackDraft draft) => _c._send(draft);

  @override
  void surveyAnswered(ActiveSurvey survey) => _c._sendSurvey(survey);

  @override
  void surveyClosed(ActiveSurvey survey) => _c._surveyClosed(survey);
}
