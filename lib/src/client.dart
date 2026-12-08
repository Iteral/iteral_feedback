import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// What a report is about.
enum IteralKind {
  /// Something does not work. Listed under Feedback › Bugs; issues made from it are bugs.
  bug,

  /// A suggestion. Listed under Feedback › Ideas; issues made from it are features.
  idea,
}

/// One report, as sent to `POST /api/v1/intake`.
class IteralReport {
  /// Creates a report. Only [message] is required.
  const IteralReport({
    required this.message,
    this.kind = IteralKind.bug,
    this.title,
    this.userId,
    this.name,
    this.email,
    this.appVersion,
    this.context = const {},
    this.screenshotPng,
    this.replies = false,
  });

  /// Bug or idea.
  final IteralKind kind;

  /// What the person wrote. Its first line becomes the title unless [title] is set.
  final String message;

  /// Optional title of the issue.
  final String? title;

  /// The person's account id in your app, so you can look them up.
  final String? userId;

  /// Who is writing, if known.
  final String? name;

  /// Where to reply, if the person wants an answer.
  final String? email;

  /// Your app's version; "Found in" on the issue, matched to the release with the
  /// same version. For betas, version and build: `1.4.0+43` (see the README).
  final String? appVersion;

  /// Extra details shown on the issue (device, screen, plan …).
  final Map<String, String> context;

  /// A PNG screenshot.
  final Uint8List? screenshotPng;

  /// Whether your UI shows the team's follow-up questions (see
  /// [IteralClient.sendReport]): then the answer carries a token for them.
  final bool replies;

  /// The JSON body the API expects.
  Map<String, Object?> toJson() => {
        'kind': kind.name,
        'message': message,
        if (title != null) 'title': title,
        if (userId != null) 'userId': userId,
        if (name != null) 'name': name,
        if (email != null && email!.trim().isNotEmpty) 'email': email!.trim(),
        if (appVersion != null) 'appVersion': appVersion,
        'context': context,
        if (screenshotPng != null)
          'screenshot': {
            'contentType': 'image/png',
            'base64': base64Encode(screenshotPng!),
          },
        if (replies) 'replies': true,
      };
}

/// A stored report, as `POST /api/v1/intake` answers.
class IteralSentReport {
  /// Creates the answer.
  const IteralSentReport({required this.id, this.token});

  /// The report's id.
  final String id;

  /// Opens the conversation about the report ([IteralClient.thread]). Only when the
  /// report was sent with [IteralReport.replies]. Keep it on the device: it is the
  /// only way back to the conversation, and it reads and answers without a key.
  final String? token;
}

/// Who wrote a message in a conversation about a report.
enum IteralSender {
  /// Someone in the team, in Iteral.
  team,

  /// The person who sent the report.
  reporter,
}

/// One message in the conversation about a report.
class IteralThreadMessage {
  /// Creates a message.
  const IteralThreadMessage({
    required this.from,
    required this.body,
    required this.at,
    this.author,
  });

  /// From the API.
  factory IteralThreadMessage.fromJson(Map<String, Object?> json) =>
      IteralThreadMessage(
        from:
            json['from'] == 'team' ? IteralSender.team : IteralSender.reporter,
        author: json['author'] as String?,
        body: json['body'] as String? ?? '',
        at: DateTime.tryParse(json['at'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
      );

  /// Team or reporter.
  final IteralSender from;

  /// The team member's first name; null for the reporter.
  final String? author;

  /// The text, plain (no Markdown).
  final String body;

  /// When it was written.
  final DateTime at;
}

/// A report in "My reports", as `POST /api/v1/threads` lists it.
class IteralThreadSummary {
  /// Creates a summary.
  const IteralThreadSummary({
    required this.token,
    required this.title,
    required this.unread,
    required this.last,
  });

  /// From the API; null if malformed.
  static IteralThreadSummary? fromJson(Map<String, Object?> json) {
    final token = json['token'];
    final last = json['last'];
    if (token is! String || last is! Map<String, Object?>) return null;
    return IteralThreadSummary(
      token: token,
      title: json['title'] as String? ?? '',
      unread: json['unread'] == true,
      last: IteralThreadMessage.fromJson(last),
    );
  }

  /// The token it was listed for.
  final String token;

  /// The report's title.
  final String title;

  /// The team wrote something the person has not read yet.
  final bool unread;

  /// The newest message.
  final IteralThreadMessage last;
}

/// The conversation about a report, as `GET /api/v1/threads/{token}` returns it.
class IteralThread {
  /// Creates a conversation.
  const IteralThread({
    required this.project,
    required this.title,
    required this.open,
    required this.messages,
  });

  /// From the API.
  factory IteralThread.fromJson(Map<String, Object?> json) {
    final messages = json['messages'];
    return IteralThread(
      project: json['project'] as String? ?? '',
      title: json['title'] as String? ?? '',
      open: json['open'] != false,
      messages: [
        if (messages is List)
          for (final m in messages)
            if (m is Map<String, Object?>) IteralThreadMessage.fromJson(m),
      ],
    );
  }

  /// The project's name: signs the team's messages when no first name is known.
  final String project;

  /// The report's title.
  final String title;

  /// Takes answers: until 90 days after the last message.
  final bool open;

  /// Oldest first; the first is the report itself.
  final List<IteralThreadMessage> messages;
}

/// A released version with the notes the team wrote for the people using the app.
class IteralRelease {
  /// Creates a release.
  const IteralRelease({
    required this.version,
    required this.name,
    required this.releasedAt,
    required this.notes,
  });

  /// From one entry of `GET /api/v1/intake/changelog`.
  factory IteralRelease.fromJson(Map<String, Object?> json) => IteralRelease(
        version: json['version'] as String? ?? '',
        name: json['name'] as String? ?? '',
        releasedAt: DateTime.tryParse(json['releasedAt'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        notes: json['notes'] as String? ?? '',
      );

  /// e.g. `0.9.0`.
  final String version;

  /// Optional name, e.g. `Beta start`.
  final String name;

  /// When it came out.
  final DateTime releasedAt;

  /// Markdown: headings, `-` lists, paragraphs, `**bold**`, `` `code` `` and links.
  final String notes;
}

/// What a survey asks for.
enum IteralSurveyKind {
  /// "How likely are you to recommend …?" on a scale from 0 to 10.
  nps,

  /// One of a few answers.
  choice,

  /// A free text.
  text,
}

/// When a survey shows (Iteral: Feedback → Surveys → "When it shows").
enum IteralSurveyTrigger {
  /// Soon after the app starts, after [IteralSurvey.delaySeconds].
  onOpen,

  /// From the person's [IteralSurvey.usageDays]-th day of use (days the app was opened).
  usage,

  /// From [IteralSurvey.startDate] on.
  date,

  /// Only through [IteralFeedbackController.showSurvey].
  manual,
}

/// Who may get a survey.
enum IteralSurveyAudience {
  /// Everyone.
  all,

  /// Only people the app identified ([IteralFeedbackController.identify] with an id).
  identified,

  /// Only people it did not.
  anonymous,
}

/// A short question your team set up in Iteral (Feedback → Surveys).
class IteralSurvey {
  /// Creates a survey.
  const IteralSurvey({
    required this.id,
    required this.kind,
    required this.question,
    this.followUp = '',
    this.choices = const [],
    this.trigger = IteralSurveyTrigger.onOpen,
    this.delaySeconds = 0,
    this.usageDays = 1,
    this.startDate = '',
    this.endDate = '',
    this.audience = IteralSurveyAudience.all,
    this.sample = 100,
    this.pagePath = '',
    this.repeatDays = 0,
    this.retryDays = 0,
  });

  /// From one entry of `GET /api/v1/intake/surveys`. Null for kinds this version of the
  /// SDK does not know.
  static IteralSurvey? fromJson(Map<String, Object?> json) {
    final kind = IteralSurveyKind.values
        .where((k) => k.name == json['kind'])
        .firstOrNull;
    final id = json['id'];
    if (kind == null || id is! String || id.isEmpty) return null;
    final choices = json['choices'];
    // showWhen came with usage / date; before, trigger was auto or manual.
    final trigger = switch (json['showWhen'] ?? json['trigger']) {
      'usage' => IteralSurveyTrigger.usage,
      'date' => IteralSurveyTrigger.date,
      'manual' => IteralSurveyTrigger.manual,
      _ => IteralSurveyTrigger.onOpen,
    };
    return IteralSurvey(
      id: id,
      kind: kind,
      question: json['question'] as String? ?? '',
      followUp: json['followUp'] as String? ?? '',
      choices:
          choices is List ? choices.whereType<String>().toList() : const [],
      trigger: trigger,
      delaySeconds: (json['delaySeconds'] as num?)?.toInt() ?? 0,
      usageDays: (json['usageDays'] as num?)?.toInt() ?? 1,
      startDate: json['startDate'] as String? ?? '',
      endDate: json['endDate'] as String? ?? '',
      audience: switch (json['audience']) {
        'identified' => IteralSurveyAudience.identified,
        'anonymous' => IteralSurveyAudience.anonymous,
        _ => IteralSurveyAudience.all,
      },
      sample: (json['sample'] as num?)?.toInt() ?? 100,
      pagePath: json['pagePath'] as String? ?? '',
      repeatDays: (json['repeatDays'] as num?)?.toInt() ?? 0,
      retryDays: (json['retryDays'] as num?)?.toInt() ?? 0,
    );
  }

  /// Its id in Iteral, for [IteralFeedbackController.showSurvey].
  final String id;

  /// NPS, choice or text.
  final IteralSurveyKind kind;

  /// The question.
  final String question;

  /// NPS and choice: a second question answered with a text. Empty: none.
  final String followUp;

  /// Choice: the answers to pick from.
  final List<String> choices;

  /// When it shows.
  final IteralSurveyTrigger trigger;

  /// True: shown by itself once due. False: only through
  /// [IteralFeedbackController.showSurvey].
  bool get automatic => trigger != IteralSurveyTrigger.manual;

  /// Seconds after the app starts (or comes back to the foreground) before it shows.
  final int delaySeconds;

  /// [IteralSurveyTrigger.usage]: from this day of use on (1 = the first).
  final int usageDays;

  /// [IteralSurveyTrigger.date]: from this calendar day on, `2027-02-01`.
  final String startDate;

  /// Last calendar day it may show, `2027-03-01`. Empty: no end.
  final String endDate;

  /// Who may get it.
  final IteralSurveyAudience audience;

  /// Share of people who get it, 1–100.
  final int sample;

  /// Only while the current route's name contains this. Empty: on any screen.
  final String pagePath;

  /// Answered: asked again after this many days. 0: once per person.
  final int repeatDays;

  /// Closed without an answer: asked once more after this many days. 0: never again.
  final int retryDays;
}

/// The project's active surveys and its survey settings.
class IteralSurveys {
  /// Creates the list.
  const IteralSurveys({this.surveys = const [], this.cooldownDays = 14});

  /// Newest first.
  final List<IteralSurvey> surveys;

  /// Days between two automatic surveys for one person. 0: none.
  final int cooldownDays;
}

/// An answer to an [IteralSurvey], as sent to
/// `POST /api/v1/intake/surveys/{id}/responses`.
class IteralSurveyAnswer {
  /// Creates an answer. Set [score] for NPS, [choice] for choice and [text] for text
  /// surveys or the follow-up question.
  const IteralSurveyAnswer({
    this.score,
    this.choice,
    this.text,
    this.userId,
    this.name,
    this.email,
    this.appVersion,
    this.context = const {},
  });

  /// NPS: 0–10.
  final int? score;

  /// Choice: one of [IteralSurvey.choices].
  final String? choice;

  /// Text survey, or the answer to the follow-up question.
  final String? text;

  /// The person's account id in your app.
  final String? userId;

  /// Who is answering, if known.
  final String? name;

  /// Their email, if known.
  final String? email;

  /// Your app's version.
  final String? appVersion;

  /// Extra details (device, screen, plan …).
  final Map<String, String> context;

  /// The JSON body the API expects.
  Map<String, Object?> toJson() => {
        if (score != null) 'score': score,
        if (choice != null) 'choice': choice,
        if (text != null && text!.trim().isNotEmpty) 'text': text!.trim(),
        if (userId != null) 'userId': userId,
        if (name != null) 'name': name,
        if (email != null && email!.trim().isNotEmpty) 'email': email!.trim(),
        if (appVersion != null) 'appVersion': appVersion,
        'context': context,
      };
}

/// Error from the Iteral API.
class IteralException implements Exception {
  /// Creates an error with the HTTP [status] and the API's [code] and [message].
  const IteralException(this.status, this.code, this.message);

  /// HTTP status, e.g. 401 for an unknown key or 429 when rate limited.
  final int status;

  /// Machine-readable code, e.g. `unauthorized`, `rate_limited`, `invalid_request`.
  final String code;

  /// Human-readable explanation.
  final String message;

  @override
  String toString() => 'IteralException($status $code): $message';
}

/// Sends reports to Iteral. Usable without any UI, e.g. from your own form.
class IteralClient {
  /// Creates a client for the intake key [apiKey] of the Iteral instance at [url]
  /// (e.g. `https://your-iteral.web.app`).
  IteralClient(
      {required this.apiKey, required String url, http.Client? httpClient})
      : baseUrl =
            Uri.parse(url.endsWith('/') ? url : '$url/').resolve('api/v1/'),
        _http = httpClient ?? http.Client();

  /// The public intake key (`itk_…`).
  final String apiKey;

  /// `…/api/v1/` of the Iteral instance.
  final Uri baseUrl;

  final http.Client _http;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'X-Iteral-Key': apiKey,
      };

  /// Sends [report]. Returns the id of the stored report. The report shows up
  /// under Feedback in Iteral, where the team adds it to an issue or dismisses it.
  Future<String> send(IteralReport report) async =>
      (await sendReport(report)).id;

  /// Sends [report], like [send], and returns its id with the token for the
  /// conversation about it (with [IteralReport.replies]).
  Future<IteralSentReport> sendReport(IteralReport report) async {
    final response = await _http.post(
      baseUrl.resolve('intake'),
      headers: _headers,
      body: jsonEncode(report.toJson()),
    );
    final body = _decode(response);
    final token = body['token'];
    return IteralSentReport(
      id: body['id'] as String? ?? '',
      token: token is String && token.isNotEmpty ? token : null,
    );
  }

  // Conversations need no key: the token stands for the one report.
  static const _jsonOnly = {'Content-Type': 'application/json'};

  Uri _thread(String token, [String action = '']) => baseUrl.resolve(
      'threads/${Uri.encodeComponent(token)}${action.isEmpty ? '' : '/$action'}');

  /// The reports of [tokens] the team can still be reached about, newest activity
  /// first. Unknown or expired tokens are left out.
  Future<List<IteralThreadSummary>> threads(List<String> tokens) async {
    if (tokens.isEmpty) return const [];
    final response = await _http.post(
      baseUrl.resolve('threads'),
      headers: _jsonOnly,
      body: jsonEncode({'tokens': tokens}),
    );
    final list = _decode(response)['threads'];
    return [
      if (list is List)
        for (final entry in list)
          if (entry is Map<String, Object?>)
            if (IteralThreadSummary.fromJson(entry) case final summary?)
              summary,
    ];
  }

  /// The conversation about the report of [token].
  Future<IteralThread> thread(String token) async =>
      IteralThread.fromJson(_decode(await _http.get(_thread(token))));

  /// Answers in the conversation of [token]; the team sees it in Iteral.
  Future<IteralThreadMessage> reply(String token, String body) async {
    final response = await _http.post(
      _thread(token, 'messages'),
      headers: _jsonOnly,
      body: jsonEncode({'body': body}),
    );
    return IteralThreadMessage.fromJson(_decode(response));
  }

  /// Marks the conversation of [token] as read: no email for what was seen here.
  Future<void> markThreadRead(String token) async =>
      _decode(await _http.post(_thread(token, 'read'), headers: _jsonOnly));

  /// The project's name, e.g. to check that the key works.
  Future<({String project})> config() async {
    final response =
        await _http.get(baseUrl.resolve('intake/config'), headers: _headers);
    final body = _decode(response);
    return (project: body['project'] as String? ?? '');
  }

  /// Released versions with notes, newest first ("What's new").
  Future<List<IteralRelease>> changelog() async {
    final response =
        await _http.get(baseUrl.resolve('intake/changelog'), headers: _headers);
    final releases = _decode(response)['releases'];
    if (releases is! List) return const [];
    return [
      for (final entry in releases)
        if (entry is Map<String, Object?>) IteralRelease.fromJson(entry),
    ];
  }

  /// The project's active surveys, newest first.
  Future<List<IteralSurvey>> surveys() async => (await surveyList()).surveys;

  /// The project's active surveys with its survey settings.
  Future<IteralSurveys> surveyList() async {
    final response =
        await _http.get(baseUrl.resolve('intake/surveys'), headers: _headers);
    final body = _decode(response);
    final surveys = body['surveys'];
    final cooldown = body['cooldownDays'];
    return IteralSurveys(
      surveys: [
        if (surveys is List)
          for (final entry in surveys)
            if (entry is Map<String, Object?>)
              if (IteralSurvey.fromJson(entry) case final survey?) survey,
      ],
      cooldownDays: cooldown is num ? cooldown.toInt() : 14,
    );
  }

  /// Sends an [answer] to the survey [surveyId].
  Future<void> answerSurvey(String surveyId, IteralSurveyAnswer answer) async {
    final response = await _http.post(
      baseUrl
          .resolve('intake/surveys/${Uri.encodeComponent(surveyId)}/responses'),
      headers: _headers,
      body: jsonEncode(answer.toJson()),
    );
    _decode(response);
  }

  Map<String, Object?> _decode(http.Response response) {
    Object? json;
    try {
      json = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      json = null;
    }
    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        json is Map<String, Object?>) {
      return json;
    }
    final error = json is Map<String, Object?> ? json['error'] : null;
    if (error is Map<String, Object?>) {
      throw IteralException(
        response.statusCode,
        error['code'] as String? ?? 'error',
        error['message'] as String? ?? '',
      );
    }
    throw IteralException(
        response.statusCode, 'error', 'Unexpected response from Iteral.');
  }

  /// Closes the underlying HTTP client.
  void close() => _http.close();
}
