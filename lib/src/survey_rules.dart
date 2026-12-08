// Internal: not exported by the package, so its members need no API docs.
// ignore_for_file: public_member_api_docs

import 'client.dart';

// When a survey shows, decided on the device: the same rules as `surveyDue` in
// @iteral/core (packages/core/src/surveys.ts), which the web widget uses.

const _day = Duration(days: 1);

/// What the device remembers about one survey.
class SurveySeen {
  const SurveySeen({required this.at, this.answered = false, this.skips = 0});

  /// When it was last shown.
  final DateTime at;

  /// Answered that time (otherwise closed without an answer).
  final bool answered;

  /// Times in a row it was closed without an answer.
  final int skips;
}

/// What the SDK keeps per app and device, as JSON under `iteral.surveys.<intake key>`;
/// the same shape as SurveyMemory in @iteral/core.
class SurveyMemory {
  SurveyMemory();

  /// Reads a stored memory; also takes the older shape (`{done: [ids], rolls}`).
  factory SurveyMemory.read(Object? stored, DateTime now) {
    final m = SurveyMemory();
    if (stored is! Map) return m;
    final rolls = stored['rolls'];
    if (rolls is Map) {
      for (final MapEntry(:key, :value) in rolls.entries) {
        if (key is String && value is num) m.rolls[key] = value.toDouble();
      }
    }
    final seen = stored['seen'];
    if (seen is Map) {
      for (final MapEntry(:key, :value) in seen.entries) {
        if (key is! String || value is! Map || value['at'] is! num) continue;
        m.seen[key] = SurveySeen(
          at: DateTime.fromMillisecondsSinceEpoch((value['at'] as num).toInt()),
          answered: value['answered'] == true,
          skips: (value['skips'] as num?)?.toInt() ?? 0,
        );
      }
    }
    // Before: a list of surveys answered or closed, never to come back.
    final done = stored['done'];
    if (done is List) {
      for (final id in done.whereType<String>()) {
        m.seen.putIfAbsent(id, () => SurveySeen(at: now, answered: true));
      }
    }
    final usageDays = stored['usageDays'];
    if (usageDays is num) m.usageDays = usageDays.toInt();
    final lastDay = stored['lastDay'];
    if (lastDay is String) m.lastDay = lastDay;
    final lastShownAt = stored['lastShownAt'];
    if (lastShownAt is num && lastShownAt > 0) {
      m.lastShownAt = DateTime.fromMillisecondsSinceEpoch(lastShownAt.toInt());
    }
    return m;
  }

  final Map<String, SurveySeen> seen = {};

  /// Sample rolls in [0, 100), drawn once per survey.
  final Map<String, double> rolls = {};

  /// Days the app was opened, counted once per calendar day.
  int usageDays = 0;

  /// The last of those days, `2026-12-06`.
  String lastDay = '';

  /// When an automatic survey last showed, for the project's cool-down.
  DateTime? lastShownAt;

  Map<String, Object?> toJson() => {
        'seen': {
          for (final MapEntry(:key, :value) in seen.entries)
            key: {
              'at': value.at.millisecondsSinceEpoch,
              'answered': value.answered,
              'skips': value.skips,
            },
        },
        'rolls': rolls,
        'usageDays': usageDays,
        'lastDay': lastDay,
        'lastShownAt': lastShownAt?.millisecondsSinceEpoch ?? 0,
      };

  /// Counts [today] as a day of use (once per calendar day).
  bool countUsageDay(String today) {
    if (lastDay == today) return false;
    usageDays += 1;
    lastDay = today;
    return true;
  }

  /// Notes that a survey was shown; automatic ones start the cool-down.
  void shown(String id, DateTime now, {required bool automatic}) {
    seen[id] = SurveySeen(at: now, skips: seen[id]?.skips ?? 0);
    if (automatic) lastShownAt = now;
  }

  /// Notes how a shown survey ended: answered (even partly) or closed without an answer.
  void outcome(String id, {required bool answered}) {
    final before = seen[id];
    if (before == null) return;
    seen[id] = SurveySeen(
      at: before.at,
      answered: answered,
      skips: answered ? 0 : before.skips + 1,
    );
  }
}

/// The device's calendar day, `2026-12-06`.
String localDay(DateTime at) =>
    '${at.year.toString().padLeft(4, '0')}-${at.month.toString().padLeft(2, '0')}-'
    '${at.day.toString().padLeft(2, '0')}';

/// Whether [s] may show now. Shown by itself ([requested] false): its trigger must be met,
/// the route must match (unless [path] is null) and no other automatic survey may have
/// shown within [cooldownDays]. Asked for by the app: any trigger. Both: end date,
/// audience, sample, and whether it was answered (repeat) or closed (one retry).
bool surveyDue(
  IteralSurvey s,
  SurveyMemory m, {
  required DateTime now,
  required String? path,
  required bool identified,
  required double roll,
  required int cooldownDays,
  required bool requested,
}) {
  final today = localDay(now);
  if (!requested) {
    switch (s.trigger) {
      case IteralSurveyTrigger.manual:
        return false;
      case IteralSurveyTrigger.usage:
        if (m.usageDays < s.usageDays) return false;
      case IteralSurveyTrigger.date:
        if (s.startDate.isEmpty || today.compareTo(s.startDate) < 0) {
          return false;
        }
      case IteralSurveyTrigger.onOpen:
        break;
    }
    if (path != null && s.pagePath.isNotEmpty && !path.contains(s.pagePath)) {
      return false;
    }
    final last = m.lastShownAt;
    if (cooldownDays > 0 &&
        last != null &&
        now.difference(last) < _day * cooldownDays) {
      return false;
    }
  }
  if (s.endDate.isNotEmpty && today.compareTo(s.endDate) > 0) return false;
  if (s.audience == IteralSurveyAudience.identified && !identified) {
    return false;
  }
  if (s.audience == IteralSurveyAudience.anonymous && identified) return false;
  if (roll >= s.sample) return false;
  final seen = m.seen[s.id];
  if (seen == null) return true;
  final since = now.difference(seen.at);
  if (seen.answered) return s.repeatDays > 0 && since >= _day * s.repeatDays;
  // Closed without an answer: once more after retryDays, then no more.
  return s.retryDays > 0 && seen.skips < 2 && since >= _day * s.retryDays;
}
