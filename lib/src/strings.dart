import 'package:flutter/widgets.dart';

/// Texts of the feedback sheet. English and German are built in; pass your own to
/// [IteralFeedback] for other languages.
class IteralStrings {
  /// Creates a set of texts.
  const IteralStrings({
    required this.title,
    required this.bug,
    required this.idea,
    required this.messageBug,
    required this.messageIdea,
    required this.email,
    required this.screenshot,
    required this.send,
    required this.thanks,
    required this.error,
    this.news = 'What’s new',
    this.newBadge = 'New',
    this.surveyLow = 'Not likely',
    this.surveyHigh = 'Very likely',
    this.surveyAnswer = 'Your answer',
    this.surveySkip = 'Skip',
    this.surveyThanks = 'Thank you for your answer!',
    this.surveyLabel = 'Quick question',
    this.sentAs = 'Sent as',
    this.button = 'Feedback',
    this.close = 'Close',
    this.back = 'Back',
    this.mine = 'My reports',
    this.mineEmpty = 'Nothing here yet.',
    this.thanksReplies = 'Replies show up here under “My reports”.',
    this.replyHint = 'Reply …',
    this.you = 'You',
    this.newReply = 'New reply',
    this.threadClosed = 'This conversation is closed.',
    this.loadError = 'Could not load. Please try again.',
    this.formatDate = formatDateEnglish,
  });

  /// Sheet title.
  final String title;

  /// Label of the "bug" choice.
  final String bug;

  /// Label of the "idea" choice.
  final String idea;

  /// Hint of the message field for bugs.
  final String messageBug;

  /// Hint of the message field for ideas.
  final String messageIdea;

  /// Hint of the optional email field (shown while no one is signed in).
  final String email;

  /// Label of the "attach screenshot" switch.
  final String screenshot;

  /// Send button.
  final String send;

  /// Shown after sending.
  final String thanks;

  /// Shown when sending failed.
  final String error;

  /// Title of the release notes ("What's new").
  final String news;

  /// Marks releases the person has not seen yet.
  final String newBadge;

  /// Survey: label under 0 on the NPS scale.
  final String surveyLow;

  /// Survey: label under 10 on the NPS scale.
  final String surveyHigh;

  /// Survey: hint of the text field.
  final String surveyAnswer;

  /// Survey: skips the follow-up question.
  final String surveySkip;

  /// Survey: shown after answering.
  final String surveyThanks;

  /// Survey: small label above the question.
  final String surveyLabel;

  /// Before the name of the person signed in to the app ("Sent as Anna Berger").
  final String sentAs;

  /// Label of the floating button.
  final String button;

  /// Closes the window.
  final String close;

  /// From "What's new" back to the form.
  final String back;

  /// The person's reports with the team's follow-up questions, and the way there.
  final String mine;

  /// "My reports" without any.
  final String mineEmpty;

  /// After sending: where the team's questions will show.
  final String thanksReplies;

  /// Hint of the answer field in a conversation.
  final String replyHint;

  /// Signs the person's own messages.
  final String you;

  /// Marks a report the team wrote about since it was last read.
  final String newReply;

  /// Under a conversation that takes no answers any more.
  final String threadClosed;

  /// When "My reports" or a conversation could not be loaded.
  final String loadError;

  /// Dates in "What's new".
  final String Function(DateTime date) formatDate;

  /// English.
  static const en = IteralStrings(
    title: 'Send feedback',
    bug: 'Report a problem',
    idea: 'Suggest an idea',
    messageBug: 'What happened? What did you expect?',
    messageIdea: 'What would make it better?',
    email: 'Email (optional, for replies)',
    screenshot: 'Attach screenshot',
    send: 'Send',
    thanks: 'Thank you! Your feedback has been sent.',
    error: 'Could not send. Please try again.',
  );

  /// German.
  static const de = IteralStrings(
    title: 'Feedback senden',
    bug: 'Problem melden',
    idea: 'Idee vorschlagen',
    messageBug: 'Was ist passiert? Was hast du erwartet?',
    messageIdea: 'Was würde es besser machen?',
    email: 'E-Mail (optional, für Rückfragen)',
    screenshot: 'Screenshot anhängen',
    send: 'Senden',
    thanks: 'Danke! Dein Feedback wurde gesendet.',
    error: 'Senden fehlgeschlagen. Bitte versuch es noch einmal.',
    news: 'Neuigkeiten',
    newBadge: 'Neu',
    surveyLow: 'Unwahrscheinlich',
    surveyHigh: 'Sehr wahrscheinlich',
    surveyAnswer: 'Deine Antwort',
    surveySkip: 'Überspringen',
    surveyThanks: 'Danke für deine Antwort!',
    surveyLabel: 'Kurze Frage',
    sentAs: 'Gesendet als',
    close: 'Schließen',
    back: 'Zurück',
    mine: 'Meine Meldungen',
    mineEmpty: 'Noch nichts hier.',
    thanksReplies: 'Antworten siehst du hier unter „Meine Meldungen“.',
    replyHint: 'Antworten …',
    you: 'Du',
    newReply: 'Neue Antwort',
    threadClosed: 'Dieses Gespräch ist abgeschlossen.',
    loadError: 'Laden fehlgeschlagen. Bitte versuch es noch einmal.',
    formatDate: formatDateGerman,
  );

  /// The built-in texts for the app's current locale.
  static IteralStrings of(BuildContext context) =>
      forLocale(Localizations.maybeLocaleOf(context) ??
          WidgetsBinding.instance.platformDispatcher.locale);

  /// The built-in texts for [locale]: German for `de`, otherwise English.
  static IteralStrings forLocale(Locale locale) =>
      locale.languageCode == 'de' ? de : en;
}

const _monthsEn = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];

const _monthsDe = [
  'Jänner', 'Februar', 'März', 'April', 'Mai', 'Juni', //
  'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember',
];

/// "December 6, 2026".
String formatDateEnglish(DateTime date) =>
    '${_monthsEn[date.month - 1]} ${date.day}, ${date.year}';

/// "6. Dezember 2026" (Austrian: "Jänner").
String formatDateGerman(DateTime date) =>
    '${date.day}. ${_monthsDe[date.month - 1]} ${date.year}';
