import 'dart:async';

import 'package:flutter/material.dart';

import 'client.dart';
import 'strings.dart';
import 'style.dart';

/// What the person answered so far. The card fills it in; the controller sends it once,
/// when the last step is done or the card is closed, so a score without the "why" still
/// counts.
class SurveyDraft {
  /// NPS: 0–10.
  int? score;

  /// Choice: the answer picked.
  String? choice;

  /// Text survey, or the answer to the follow-up question.
  String? text;

  /// True once the person went through every step (to say thanks).
  bool finished = false;

  /// Whether there is anything worth sending.
  bool get hasAnswer => score != null || choice != null || text != null;
}

/// The content of the small survey sheet: the question, then the follow-up if there is
/// one, then a short thank-you. Dragging the sheet down closes it.
class SurveyCard extends StatefulWidget {
  /// Creates the card for [survey]; answers go into [draft].
  const SurveyCard({
    super.key,
    required this.survey,
    required this.strings,
    required this.draft,
    required this.onAnswered,
    required this.onClose,
  });

  /// The survey to ask.
  final IteralSurvey survey;

  /// Texts.
  final IteralStrings strings;

  /// Receives the answers.
  final SurveyDraft draft;

  /// Every step is done ([draft] is complete).
  final VoidCallback onAnswered;

  /// The sheet should go: the thank-you was shown.
  final VoidCallback onClose;

  @override
  State<SurveyCard> createState() => _SurveyCardState();
}

class _SurveyCardState extends State<SurveyCard> {
  /// False: the first question; true: the text step (text survey or follow-up).
  late bool _textStep = widget.survey.kind == IteralSurveyKind.text;
  bool _thanks = false;
  Timer? _hide;
  final _text = TextEditingController();

  bool get _isFollowUp => widget.survey.kind != IteralSurveyKind.text;

  @override
  void dispose() {
    _hide?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _answered() {
    if (widget.survey.followUp.isNotEmpty) {
      setState(() => _textStep = true);
    } else {
      _finish();
    }
  }

  void _finish({String? text}) {
    final value = text?.trim();
    if (value != null && value.isNotEmpty) widget.draft.text = value;
    widget.draft.finished = true;
    widget.onAnswered();
    FocusScope.of(context).unfocus();
    setState(() => _thanks = true);
    _hide = Timer(const Duration(milliseconds: 2500), widget.onClose);
  }

  @override
  Widget build(BuildContext context) {
    final p = IteralPalette.of(context);
    final s = widget.strings;
    if (_thanks) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration:
                  BoxDecoration(color: p.accentSoft, shape: BoxShape.circle),
              child: IteralIcon(IteralGlyph.check,
                  size: 17, stroke: 2.2, color: p.accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(s.surveyThanks,
                  style: iteralText(size: 15, weight: medium)),
            ),
          ],
        ),
      );
    }
    final survey = widget.survey;
    final title = _textStep && _isFollowUp ? survey.followUp : survey.question;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IteralMark(
                size: 20,
                tile: p.ink,
                ring: p.paper,
                dot: IteralPalette.dark.accent),
            const SizedBox(width: 8),
            Text(s.surveyLabel,
                style: iteralText(size: 13, weight: medium, color: p.lead)),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          title,
          style: iteralText(
              size: 17, weight: bold, height: 1.35, letterSpacing: -0.2),
        ),
        const SizedBox(height: 14),
        _textStep
            ? _textField(p)
            : survey.kind == IteralSurveyKind.nps
                ? _scale(p)
                : _choices(p),
        const SizedBox(height: 4),
      ],
    );
  }

  Widget _scale(IteralPalette p) {
    final s = widget.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (var i = 0; i <= 10; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                child: Pressable(
                  key: Key('iteral-score-$i'),
                  onTap: () {
                    widget.draft.score = i;
                    _answered();
                  },
                  label: '$i',
                  builder: (context, hovered, pressed) {
                    final on = hovered || pressed;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 100),
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: on ? p.accent : p.surface,
                        border: Border.all(color: on ? p.accent : p.line),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        '$i',
                        style: iteralText(
                          size: 14,
                          weight: medium,
                          color: on ? const Color(0xFFFFFFFF) : p.ink,
                        ).copyWith(fontFeatures: const [
                          FontFeature('cv11'),
                          FontFeature.tabularFigures(),
                        ]),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(s.surveyLow, style: iteralText(size: 12.5, color: p.lead)),
            Text(s.surveyHigh, style: iteralText(size: 12.5, color: p.lead)),
          ],
        ),
      ],
    );
  }

  Widget _choices(IteralPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, choice) in widget.survey.choices.indexed)
          Padding(
            padding: EdgeInsets.only(top: index == 0 ? 0 : 8),
            child: Pressable(
              onTap: () {
                widget.draft.choice = choice;
                _answered();
              },
              builder: (context, hovered, pressed) {
                final on = hovered || pressed;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 100),
                  constraints: const BoxConstraints(minHeight: 48),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(
                    color: p.surface,
                    border: Border.all(color: on ? p.accent : p.line),
                    boxShadow: [accentLine(p, on: on)],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child:
                      Text(choice, style: iteralText(size: 15, weight: medium)),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _textField(IteralPalette p) {
    final s = widget.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IteralField(
          fieldKey: const Key('iteral-survey-text'),
          controller: _text,
          hint: s.surveyAnswer,
          autofocus: true,
          minLines: 3,
          maxLines: 6,
          maxLength: 2000,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 14),
        PrimaryButton(
          key: const Key('iteral-survey-send'),
          label: s.send,
          onPressed: _isFollowUp || _text.text.trim().isNotEmpty
              ? () => _finish(text: _text.text)
              : null,
        ),
        if (_isFollowUp)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: LinkButton(label: s.surveySkip, onPressed: _finish),
          ),
      ],
    );
  }
}
