// Internal: not exported by the package, so its members need no API docs.
// ignore_for_file: public_member_api_docs

import 'package:flutter/material.dart';

import 'client.dart';
import 'panel.dart' show SheetTitle;
import 'strings.dart';
import 'style.dart';

/// Header of a page in the sheet: an optional back button and a title.
class _Header extends StatelessWidget {
  const _Header(
      {required this.title, required this.back, required this.backLabel});

  final String title;
  final VoidCallback? back;
  final String backLabel;

  @override
  Widget build(BuildContext context) {
    final back = this.back;
    return SizedBox(
      height: 36,
      child: Row(
        children: [
          if (back != null)
            Transform.translate(
              offset: const Offset(-8, 0),
              child: GlyphButton(
                  glyph: IteralGlyph.back, label: backLabel, onPressed: back),
            ),
          Expanded(
            child: Transform.translate(
              offset: Offset(back != null ? -6 : 0, 0),
              child: SheetTitle(title),
            ),
          ),
        ],
      ),
    );
  }
}

/// "My reports": the reports sent from this device, newest activity first.
class MineView extends StatelessWidget {
  const MineView({
    super.key,
    required this.strings,
    required this.threads,
    required this.loading,
    required this.failed,
    required this.onBack,
    required this.onOpen,
  });

  final IteralStrings strings;
  final List<IteralThreadSummary> threads;
  final bool loading;
  final bool failed;

  /// Null when the sheet was opened for "My reports" alone.
  final VoidCallback? onBack;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final p = IteralPalette.of(context);
    final s = strings;
    final note = threads.isNotEmpty
        ? null
        : loading
            ? null
            : failed
                ? s.loadError
                : s.mineEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(title: s.mine, back: onBack, backLabel: s.back),
        const SizedBox(height: 6),
        if (threads.isEmpty && loading)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 22),
            child: Center(
              child: SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: p.lead),
              ),
            ),
          ),
        if (note != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 22, 0, 10),
            child: Text(note,
                textAlign: TextAlign.center,
                style: iteralText(size: 14, color: p.lead)),
          ),
        for (final thread in threads)
          _Row(
            key: Key('iteral-thread-${thread.token}'),
            thread: thread,
            strings: s,
            onTap: () => onOpen(thread.token),
          ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(
      {super.key,
      required this.thread,
      required this.strings,
      required this.onTap});

  final IteralThreadSummary thread;
  final IteralStrings strings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = IteralPalette.of(context);
    final last = thread.last;
    final who =
        last.from == IteralSender.reporter ? strings.you : last.author ?? '';
    final excerpt = last.body.replaceAll(RegExp(r'\s+'), ' ').trim();
    return Pressable(
      onTap: onTap,
      label: thread.unread
          ? '${thread.title} · ${strings.newReply}'
          : thread.title,
      builder: (context, hovered, pressed) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: hovered || pressed ? p.carton : null,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              thread.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: iteralText(size: 14.5, weight: bold),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                if (thread.unread) ...[
                  Container(
                    key: const Key('iteral-thread-dot'),
                    width: 7,
                    height: 7,
                    decoration:
                        BoxDecoration(color: p.accent, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    who.isEmpty ? excerpt : '$who: $excerpt',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: iteralText(size: 13, color: p.lead),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One conversation: the report and the team's questions, with a field to answer.
class ThreadView extends StatefulWidget {
  const ThreadView({
    super.key,
    required this.strings,
    required this.token,
    required this.title,
    required this.thread,
    required this.failed,
    required this.onBack,
    required this.onReply,
  });

  final IteralStrings strings;
  final String token;

  /// Known from the list before the conversation is loaded.
  final String title;

  /// Null while loading.
  final IteralThread? thread;
  final bool failed;
  final VoidCallback onBack;

  /// Sends an answer; throws if it failed (the text stays).
  final Future<void> Function(String token, String body) onReply;

  @override
  State<ThreadView> createState() => _ThreadViewState();
}

class _ThreadViewState extends State<ThreadView> {
  final _text = TextEditingController();
  bool _busy = false;
  bool _sendFailed = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _sendFailed = false;
    });
    try {
      await widget.onReply(widget.token, body);
      _text.clear();
    } catch (_) {
      if (mounted) setState(() => _sendFailed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = IteralPalette.of(context);
    final s = widget.strings;
    final thread = widget.thread;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(title: widget.title, back: widget.onBack, backLabel: s.back),
        const SizedBox(height: 10),
        if (thread == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 22),
            child: widget.failed
                ? Text(s.loadError,
                    textAlign: TextAlign.center,
                    style: iteralText(size: 14, color: p.lead))
                : Center(
                    child: SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: p.lead),
                    ),
                  ),
          )
        else ...[
          for (final message in thread.messages) ...[
            _Bubble(message: message, project: thread.project, strings: s),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 4),
          if (thread.open)
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: IteralField(
                    fieldKey: const Key('iteral-reply'),
                    controller: _text,
                    hint: s.replyHint,
                    minLines: 1,
                    maxLines: 5,
                    maxLength: 5000,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 96,
                  child: PrimaryButton(
                    key: const Key('iteral-reply-send'),
                    label: s.send,
                    busy: _busy,
                    onPressed: _text.text.trim().isEmpty ? null : _send,
                  ),
                ),
              ],
            )
          else
            Text(s.threadClosed,
                textAlign: TextAlign.center,
                style: iteralText(size: 13.5, color: p.lead)),
          if (_sendFailed) ...[
            const SizedBox(height: 10),
            Text(s.error, style: iteralText(size: 13.5, color: p.danger)),
          ],
        ],
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(
      {required this.message, required this.project, required this.strings});

  final IteralThreadMessage message;
  final String project;
  final IteralStrings strings;

  @override
  Widget build(BuildContext context) {
    final p = IteralPalette.of(context);
    final mine = message.from == IteralSender.reporter;
    final color = mine ? const Color(0xFFFFFFFF) : p.ink;
    final who = mine ? strings.you : message.author ?? project;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: 0.86,
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Align(
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.fromLTRB(13, 8, 13, 9),
            decoration: BoxDecoration(
              color: mine ? p.accent : p.carton,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$who · ${_when(message.at, strings)}',
                  style: iteralText(
                      size: 11.5, color: color.withValues(alpha: 0.75)),
                ),
                const SizedBox(height: 2),
                Text(message.body,
                    style: iteralText(size: 14.5, color: color, height: 1.45)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Today: the time ("14:05"); otherwise the date in the sheet's language.
String _when(DateTime at, IteralStrings strings) {
  final local = at.toLocal();
  final now = DateTime.now();
  if (local.year == now.year &&
      local.month == now.month &&
      local.day == now.day) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.hour)}:${two(local.minute)}';
  }
  return strings.formatDate(local);
}
