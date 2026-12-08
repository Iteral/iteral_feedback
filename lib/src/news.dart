import 'package:flutter/material.dart';

import 'client.dart';
import 'feedback.dart';
import 'strings.dart';
import 'style.dart';

/// A release counts as news for this long after it came out.
const newsWindow = Duration(days: 30);

/// Whether [release] is new to someone who has seen everything up to [seenUntil].
bool isNewRelease(IteralRelease release, DateTime? seenUntil, DateTime now) =>
    (seenUntil == null || release.releasedAt.isAfter(seenUntil)) &&
    now.difference(release.releasedAt) < newsWindow;

/// Puts a dot on [child] (e.g. your menu's feedback entry) while a release is new to
/// this person. Needs an [IteralFeedback] above it.
///
/// ```dart
/// IconButton(
///   icon: const IteralNewsBadge(child: Icon(Icons.campaign_outlined)),
///   onPressed: () => IteralFeedback.showNews(context),
/// )
/// ```
class IteralNewsBadge extends StatelessWidget {
  /// Creates the badge.
  const IteralNewsBadge({super.key, required this.child});

  /// What the dot sits on.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: IteralFeedback.of(context).hasNews,
      builder: (context, hasNews, child) =>
          Badge(isLabelVisible: hasNews, smallSize: 8, child: child),
      child: child,
    );
  }
}

/// The release notes, newest first, as entries of the Iteral sheet.
class NewsList extends StatelessWidget {
  /// Creates the list.
  const NewsList({
    super.key,
    required this.releases,
    required this.strings,
    required this.seenUntil,
  });

  /// Newest first.
  final List<IteralRelease> releases;

  /// Texts.
  final IteralStrings strings;

  /// What the person had seen before opening it, for the "New" marks.
  final DateTime? seenUntil;

  @override
  Widget build(BuildContext context) {
    final p = IteralPalette.of(context);
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, release) in releases.indexed)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              border: index == releases.length - 1
                  ? null
                  : Border(bottom: BorderSide(color: p.line)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        [release.version, release.name]
                            .where((s) => s.isNotEmpty)
                            .join(' · '),
                        style: iteralText(size: 15, weight: bold),
                      ),
                    ),
                    if (isNewRelease(release, seenUntil, now)) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 1),
                        decoration: BoxDecoration(
                          color: p.accentSoft,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          strings.newBadge,
                          style: iteralText(
                              size: 11.5, weight: bold, color: p.onAccentSoft),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  strings.formatDate(release.releasedAt.toLocal()),
                  style: iteralText(size: 12.5, color: p.lead),
                ),
                const SizedBox(height: 8),
                ReleaseNotes(release.notes),
              ],
            ),
          ),
      ],
    );
  }
}

/// The little Markdown release notes use: headings, `-` lists, paragraphs, `**bold**`,
/// `` `code` `` and `[links](https://…)` (shown as their text).
class ReleaseNotes extends StatelessWidget {
  /// Renders [markdown].
  const ReleaseNotes(this.markdown, {super.key});

  /// The notes.
  final String markdown;

  static final _heading = RegExp(r'^#{1,6}\s+(.*)$');
  static final _item = RegExp(r'^[-*+]\s+(.*)$');
  static final _inline =
      RegExp(r'\*\*(.+?)\*\*|`([^`]+)`|\[([^\]]+)\]\((https?://[^)\s]+)\)');

  @override
  Widget build(BuildContext context) {
    final p = IteralPalette.of(context);
    final body = iteralText(size: 14.5, color: p.graphite, height: 1.5);
    final heading = iteralText(size: 14, weight: bold, color: p.ink);
    final blocks = <Widget>[];
    final paragraph = <String>[];

    void flush() {
      if (paragraph.isEmpty) return;
      blocks.add(Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text.rich(_spans(paragraph.join(' '), p), style: body),
      ));
      paragraph.clear();
    }

    for (final raw in markdown.split('\n')) {
      final line = raw.trim();
      final match = _heading.firstMatch(line);
      final item = _item.firstMatch(line);
      if (line.isEmpty) {
        flush();
      } else if (match != null) {
        flush();
        blocks.add(Padding(
          padding: EdgeInsets.only(top: blocks.isEmpty ? 0 : 8, bottom: 4),
          child: Text.rich(_spans(match.group(1)!, p), style: heading),
        ));
      } else if (item != null) {
        flush();
        blocks.add(Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('•  ', style: body),
              Expanded(
                  child: Text.rich(_spans(item.group(1)!, p), style: body)),
            ],
          ),
        ));
      } else {
        paragraph.add(line);
      }
    }
    flush();
    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: blocks);
  }

  TextSpan _spans(String text, IteralPalette p) {
    final children = <InlineSpan>[];
    var last = 0;
    for (final match in _inline.allMatches(text)) {
      if (match.start > last) {
        children.add(TextSpan(text: text.substring(last, match.start)));
      }
      if (match.group(1) != null) {
        children.add(TextSpan(
            text: match.group(1),
            style: iteralText(size: 14.5, weight: bold, color: p.ink)));
      } else if (match.group(2) != null) {
        children.add(TextSpan(
            text: match.group(2),
            style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 13,
                backgroundColor: p.carton)));
      } else {
        children.add(
            TextSpan(text: match.group(3), style: TextStyle(color: p.accent)));
      }
      last = match.end;
    }
    if (last < text.length) children.add(TextSpan(text: text.substring(last)));
    return TextSpan(children: children);
  }
}
