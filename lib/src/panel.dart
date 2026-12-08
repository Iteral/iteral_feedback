// Internal: not exported by the package, so its members need no API docs.
// ignore_for_file: public_member_api_docs

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'client.dart';
import 'news.dart';
import 'strings.dart';
import 'style.dart';

/// What the form hands over when the person presses "Send".
typedef FeedbackDraft = ({
  IteralKind kind,
  String message,
  String? email,
  bool withScreenshot,
});

/// The report form of the Iteral sheet.
class FeedbackForm extends StatefulWidget {
  const FeedbackForm({
    super.key,
    required this.strings,
    required this.initialKind,
    required this.screenshot,
    required this.name,
    required this.email,
    required this.hasReleases,
    required this.hasNews,
    required this.onSend,
    required this.onNews,
    this.hasThreads = false,
    this.hasReplies = false,
    this.onMine,
  });

  final IteralStrings strings;
  final IteralKind initialKind;
  final Uint8List? screenshot;

  /// The person signed in to the app, if the app said so.
  final String? name;
  final String? email;
  final bool hasReleases;
  final ValueListenable<bool> hasNews;

  /// Sends; throws if it failed (the form stays and says so).
  final Future<void> Function(FeedbackDraft draft) onSend;
  final VoidCallback onNews;

  /// Reports sent from this device can be read again under "My reports" …
  final bool hasThreads;

  /// … and the team wrote something new about one of them.
  final bool hasReplies;
  final VoidCallback? onMine;

  @override
  State<FeedbackForm> createState() => _FeedbackFormState();
}

class _FeedbackFormState extends State<FeedbackForm> {
  late IteralKind _kind = widget.initialKind;
  late final _message = TextEditingController();
  late final _email = TextEditingController(text: widget.email);
  late bool _withScreenshot =
      widget.screenshot != null && widget.initialKind == IteralKind.bug;
  bool _busy = false;
  bool _failed = false;

  /// Who sends, when the app told us: then the reply address is known and no field
  /// is needed. Without a signed-in person, the optional email field shows instead.
  String? get _sender {
    final name = widget.name?.trim() ?? '';
    final email = widget.email?.trim() ?? '';
    if (name.isNotEmpty) return name;
    if (email.isNotEmpty) return email;
    return null;
  }

  @override
  void dispose() {
    _message.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final message = _message.text.trim();
    if (message.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final email = (_sender != null ? widget.email ?? '' : _email.text).trim();
      await widget.onSend((
        kind: _kind,
        message: message,
        email: email.isEmpty ? null : email,
        withScreenshot: _withScreenshot,
      ));
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = IteralPalette.of(context);
    final s = widget.strings;
    final screenshot = widget.screenshot;
    final sender = _sender;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 36,
          child: Row(
            children: [
              IteralMark(
                  size: 24,
                  tile: p.ink,
                  ring: p.paper,
                  dot: IteralPalette.dark.accent),
              const SizedBox(width: 10),
              Expanded(child: SheetTitle(s.title)),
              if (widget.hasReleases)
                ValueListenableBuilder<bool>(
                  valueListenable: widget.hasNews,
                  builder: (context, hasNews, _) => _NewsChip(
                      label: s.news, dot: hasNews, onTap: widget.onNews),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SegmentSwitch<IteralKind>(
          segments: [(IteralKind.bug, s.bug), (IteralKind.idea, s.idea)],
          selected: _kind,
          onChanged: (kind) => setState(() => _kind = kind),
        ),
        const SizedBox(height: 12),
        IteralField(
          fieldKey: const Key('iteral-message'),
          controller: _message,
          hint: _kind == IteralKind.bug ? s.messageBug : s.messageIdea,
          autofocus: true,
          minLines: 4,
          maxLines: 8,
          maxLength: 5000,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
        ),
        if (sender == null) ...[
          const SizedBox(height: 10),
          IteralField(
            fieldKey: const Key('iteral-email'),
            controller: _email,
            hint: s.email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
          ),
        ],
        if (screenshot != null) ...[
          const SizedBox(height: 6),
          // The whole row switches it: no preview, people know what is on screen.
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _withScreenshot = !_withScreenshot),
            child: SizedBox(
              height: 44,
              child: Row(
                children: [
                  IteralIcon(IteralGlyph.image, size: 18, color: p.lead),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(s.screenshot,
                        style: iteralText(size: 15, color: p.graphite)),
                  ),
                  Toggle(
                    key: const Key('iteral-screenshot'),
                    value: _withScreenshot,
                    label: s.screenshot,
                    onChanged: (value) =>
                        setState(() => _withScreenshot = value),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (sender != null) ...[
          const SizedBox(height: 12),
          Row(
            key: const Key('iteral-sender'),
            children: [
              Initials(sender, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${s.sentAs} $sender',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: iteralText(size: 13, color: p.lead),
                ),
              ),
            ],
          ),
        ],
        if (_failed) ...[
          const SizedBox(height: 10),
          Text(s.error, style: iteralText(size: 13.5, color: p.danger)),
        ],
        const SizedBox(height: 14),
        PrimaryButton(
          key: const Key('iteral-send'),
          label: s.send,
          busy: _busy,
          onPressed: _message.text.trim().isEmpty ? null : _send,
        ),
        if (widget.hasThreads && widget.onMine != null) ...[
          const SizedBox(height: 4),
          MineLink(strings: s, dot: widget.hasReplies, onTap: widget.onMine!),
        ],
      ],
    );
  }
}

/// "My reports" under the send button, with a dot while the team wrote something new.
class MineLink extends StatelessWidget {
  const MineLink(
      {super.key,
      required this.strings,
      required this.dot,
      required this.onTap});

  final IteralStrings strings;
  final bool dot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = IteralPalette.of(context);
    return Pressable(
      key: const Key('iteral-mine'),
      onTap: onTap,
      label: dot ? '${strings.mine} · ${strings.newReply}' : strings.mine,
      builder: (context, hovered, pressed) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              strings.mine,
              style: iteralText(
                  size: 14,
                  weight: medium,
                  color: hovered || pressed ? p.ink : p.lead),
            ),
            if (dot) ...[
              const SizedBox(width: 6),
              Container(
                width: 7,
                height: 7,
                decoration:
                    BoxDecoration(color: p.accent, shape: BoxShape.circle),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Bold sheet title.
class SheetTitle extends StatelessWidget {
  const SheetTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: iteralText(
            size: 17, weight: bold, letterSpacing: -0.25, height: 1.2),
      );
}

class _NewsChip extends StatelessWidget {
  const _NewsChip(
      {required this.label, required this.dot, required this.onTap});

  final String label;
  final bool dot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = IteralPalette.of(context);
    return Pressable(
      onTap: onTap,
      label: label,
      builder: (context, hovered, pressed) => AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: hovered || pressed ? p.line : p.carton,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label,
                style: iteralText(size: 13, weight: medium, color: p.graphite)),
            if (dot) ...[
              const SizedBox(width: 6),
              Container(
                width: 7,
                height: 7,
                decoration:
                    BoxDecoration(color: p.accent, shape: BoxShape.circle),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shown after sending.
class DoneView extends StatelessWidget {
  const DoneView(
      {super.key, required this.strings, required this.onClose, this.onMine});

  final IteralStrings strings;
  final VoidCallback onClose;

  /// Set when the team's replies will show under "My reports".
  final VoidCallback? onMine;

  @override
  Widget build(BuildContext context) {
    final p = IteralPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration:
                  BoxDecoration(color: p.accentSoft, shape: BoxShape.circle),
              child: IteralIcon(IteralGlyph.check,
                  size: 26, stroke: 2.2, color: p.accent),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            strings.thanks,
            textAlign: TextAlign.center,
            style: iteralText(size: 16, weight: bold, height: 1.4),
          ),
          if (onMine != null) ...[
            const SizedBox(height: 6),
            Text(
              strings.thanksReplies,
              textAlign: TextAlign.center,
              style: iteralText(size: 14, color: p.graphite, height: 1.45),
            ),
          ],
          const SizedBox(height: 22),
          SecondaryButton(label: strings.close, onPressed: onClose),
          if (onMine != null) ...[
            const SizedBox(height: 4),
            MineLink(strings: strings, dot: false, onTap: onMine!),
          ],
        ],
      ),
    );
  }
}

/// "What's new" inside the sheet.
class NewsView extends StatelessWidget {
  const NewsView({
    super.key,
    required this.strings,
    required this.releases,
    required this.seenUntil,
    required this.onBack,
  });

  final IteralStrings strings;
  final List<IteralRelease> releases;
  final DateTime? seenUntil;

  /// Null when the sheet was opened for the news alone.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final back = onBack;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 36,
          child: Row(
            children: [
              if (back != null) ...[
                Transform.translate(
                  offset: const Offset(-8, 0),
                  child: GlyphButton(
                      glyph: IteralGlyph.back,
                      label: strings.back,
                      onPressed: back),
                ),
              ],
              Expanded(
                child: Transform.translate(
                  offset: Offset(back != null ? -6 : 0, 0),
                  child: SheetTitle(strings.news),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        NewsList(releases: releases, strings: strings, seenUntil: seenUntil),
      ],
    );
  }
}
