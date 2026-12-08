// Internal: not exported by the package, so its members need no API docs.
// ignore_for_file: public_member_api_docs

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'client.dart';
import 'panel.dart';
import 'sheet.dart';
import 'strings.dart';
import 'style.dart';
import 'survey.dart';
import 'threads.dart';

/// Which page of the sheet is showing.
enum PanelView { form, news, done, mine, thread }

/// A survey being asked right now.
class ActiveSurvey {
  ActiveSurvey(this.survey, this.strings);

  final IteralSurvey survey;
  final IteralStrings strings;
  final draft = SurveyDraft();
  final closed = Completer<void>();

  /// The answer went out (it is sent once).
  bool sent = false;
}

/// What the Iteral layer shows. The controller changes it; the layer draws it.
class LayerModel extends ChangeNotifier {
  LayerModel({required this.locale, required this.strings});

  /// Null while the sheet is closed.
  PanelView? view;

  /// Opened for "What's new" or "My reports" alone: no way back to the form.
  bool alone = false;

  /// Counts openings, so each one starts with a fresh form.
  int session = 0;

  IteralKind kind = IteralKind.bug;
  Uint8List? screenshot;

  /// The person signed in to the app, as far as [IteralFeedbackController.identify]
  /// told us.
  String? name;
  String? email;

  /// Language of the sheet and of its text-field menus.
  Locale locale;
  IteralStrings strings;

  /// "What's new": what to list and what was seen before.
  List<IteralRelease> releases = const [];
  DateTime? seenUntil;

  ActiveSurvey? survey;

  /// "My reports": the reports this device sent, as far as they are loaded.
  List<IteralThreadSummary> threads = const [];
  bool threadsLoading = false;
  bool threadsFailed = false;

  /// The report just sent carries a token: its replies show under "My reports".
  bool sentWithReplies = false;

  /// The conversation open in the sheet: its token, and the conversation once loaded.
  String? threadToken;
  IteralThread? thread;
  bool threadFailed = false;

  /// Changes something and redraws.
  void update(VoidCallback change) {
    change();
    notifyListeners();
  }
}

/// What the layer asks the controller to do.
abstract class LayerHost {
  LayerModel get model;
  ValueListenable<bool> get hasNews;

  /// News or an unread reply: the launcher's dot.
  ValueListenable<bool> get hasDot;
  bool get showLauncher;
  EdgeInsets get launcherPadding;

  /// The floating button: opens the form.
  void toggle();
  void close();
  void openNews();
  void openMine();
  void openThread(String token);

  /// One step back: from a conversation to the list, from a page to the form.
  void back();
  Future<void> send(FeedbackDraft draft);

  /// Answers in the open conversation; throws if it failed.
  Future<void> reply(String token, String body);
  void surveyAnswered(ActiveSurvey survey);
  void surveyClosed(ActiveSurvey survey);
}

/// Draws Iteral's button and sheets above [child], in Iteral's own style and language.
/// It sits outside the app's `MaterialApp`, so it brings its own localizations,
/// overlay and theme; taps that miss it reach the app.
class IteralLayer extends StatefulWidget {
  const IteralLayer({super.key, required this.host, required this.child});

  final LayerHost host;
  final Widget child;

  @override
  State<IteralLayer> createState() => _IteralLayerState();
}

class _IteralLayerState extends State<IteralLayer> {
  late final _entry = OverlayEntry(builder: _buildContent);

  @override
  void didUpdateWidget(IteralLayer old) {
    super.didUpdateWidget(old);
    if (old.host != widget.host) _entry.markNeedsBuild();
  }

  @override
  void dispose() {
    _entry
      ..remove()
      ..dispose();
    super.dispose();
  }

  Widget _buildContent(BuildContext context) =>
      _LayerContent(host: widget.host);

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.passthrough,
      alignment: Alignment.topLeft,
      textDirection: TextDirection.ltr,
      children: [
        widget.child,
        Positioned.fill(
          child: ListenableBuilder(
            listenable: widget.host.model,
            builder: (context, child) => Localizations(
              locale: widget.host.model.locale,
              delegates: GlobalMaterialLocalizations.delegates,
              child: child!,
            ),
            child: Builder(
              builder: (context) => IteralStyle(
                palette:
                    MediaQuery.platformBrightnessOf(context) == Brightness.dark
                        ? IteralPalette.dark
                        : IteralPalette.light,
                child: Overlay(initialEntries: [_entry]),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LayerContent extends StatelessWidget {
  const _LayerContent({required this.host});

  final LayerHost host;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: host.model,
      builder: (context, _) {
        final model = host.model;
        final media = MediaQuery.of(context);
        final open = model.view != null;
        final survey = open ? null : model.survey;
        final s = model.strings;

        return Stack(
          children: [
            if (host.showLauncher)
              Positioned(
                right: media.viewPadding.right + host.launcherPadding.right,
                bottom: media.viewPadding.bottom + host.launcherPadding.bottom,
                child: IgnorePointer(
                  ignoring: open || survey != null,
                  child: AnimatedScale(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    scale: open || survey != null ? 0.8 : 1,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 160),
                      opacity: open || survey != null ? 0 : 1,
                      child: _Launcher(
                        label: s.button,
                        hasNews: host.hasDot,
                        onTap: host.toggle,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              child: SheetSlot(
                scrimKey: const Key('iteral-scrim'),
                dismissLabel: s.close,
                label: switch (model.view) {
                  PanelView.news => s.news,
                  PanelView.mine || PanelView.thread => s.mine,
                  _ => s.title,
                },
                onDismiss: host.close,
                child: open ? _Panel(host: host) : null,
              ),
            ),
            Positioned.fill(
              child: SheetSlot(
                key: const Key('iteral-survey-sheet'),
                scrimKey: const Key('iteral-survey-scrim'),
                dismissLabel: (survey?.strings ?? s).close,
                scrim: 0.55,
                onDismiss: () {
                  if (model.survey case final active?) {
                    host.surveyClosed(active);
                  }
                },
                child: survey == null
                    ? null
                    : SurveyCard(
                        key: ObjectKey(survey),
                        survey: survey.survey,
                        strings: survey.strings,
                        draft: survey.draft,
                        onAnswered: () => host.surveyAnswered(survey),
                        onClose: () => host.surveyClosed(survey),
                      ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.host});

  final LayerHost host;

  @override
  Widget build(BuildContext context) {
    final model = host.model;
    final view = model.view!;
    final s = model.strings;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Kept while another page is open, so nothing typed is lost.
        if (!model.alone && view != PanelView.done)
          Visibility(
            visible: view == PanelView.form,
            maintainState: true,
            child: FeedbackForm(
              key: ValueKey(model.session),
              strings: s,
              initialKind: model.kind,
              screenshot: model.screenshot,
              name: model.name,
              email: model.email,
              hasReleases: model.releases.isNotEmpty,
              hasNews: host.hasNews,
              hasThreads: model.threads.isNotEmpty,
              hasReplies: model.threads.any((t) => t.unread),
              onSend: host.send,
              onNews: host.openNews,
              onMine: host.openMine,
            ),
          ),
        if (view == PanelView.news)
          NewsView(
            strings: s,
            releases: model.releases,
            seenUntil: model.seenUntil,
            onBack: model.alone ? null : host.back,
          ),
        if (view == PanelView.done)
          DoneView(
            strings: s,
            onClose: host.close,
            onMine: model.sentWithReplies ? host.openMine : null,
          ),
        if (view == PanelView.mine)
          MineView(
            strings: s,
            threads: model.threads,
            loading: model.threadsLoading,
            failed: model.threadsFailed,
            onBack: model.alone ? null : host.back,
            onOpen: host.openThread,
          ),
        if (view == PanelView.thread && model.threadToken != null)
          ThreadView(
            key: ValueKey(model.threadToken),
            strings: s,
            token: model.threadToken!,
            title: model.thread?.title ??
                model.threads
                    .where((t) => t.token == model.threadToken)
                    .firstOrNull
                    ?.title ??
                '',
            thread: model.thread,
            failed: model.threadFailed,
            onBack: host.back,
            onReply: host.reply,
          ),
      ],
    );
  }
}

/// The dark pill bottom right: Iteral's mark and "Feedback", with a dot while there
/// is news.
class _Launcher extends StatelessWidget {
  const _Launcher({
    required this.label,
    required this.hasNews,
    required this.onTap,
  });

  final String label;
  final ValueListenable<bool> hasNews;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = IteralPalette.of(context);
    return Pressable(
      key: const Key('iteral-launcher'),
      onTap: onTap,
      label: label,
      builder: (context, hovered, pressed) => AnimatedScale(
        duration: const Duration(milliseconds: 120),
        scale: pressed ? 0.96 : 1,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              height: 44,
              padding: const EdgeInsets.fromLTRB(11, 0, 17, 0),
              decoration: BoxDecoration(
                color: p.ink,
                borderRadius: BorderRadius.circular(99),
                boxShadow: const [
                  BoxShadow(
                      color: Color(0x33000000),
                      offset: Offset(0, 8),
                      blurRadius: 24,
                      spreadRadius: -6),
                  BoxShadow(
                      color: Color(0x1A000000),
                      offset: Offset(0, 2),
                      blurRadius: 6),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IteralMark(
                    size: 24,
                    ring: p.paper,
                    dot: IteralPalette.dark.accent,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    label,
                    style: iteralText(
                        size: 14.5, weight: medium, color: p.paper, height: 1),
                  ),
                ],
              ),
            ),
            Positioned(
              top: -2,
              right: -2,
              child: ValueListenableBuilder<bool>(
                valueListenable: hasNews,
                builder: (context, news, _) => news
                    ? Container(
                        key: const Key('iteral-launcher-dot'),
                        width: 13,
                        height: 13,
                        decoration: BoxDecoration(
                          color: p.accent,
                          shape: BoxShape.circle,
                          border: Border.all(color: p.paper, width: 2),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
