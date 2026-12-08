// Internal: not exported by the package, so its members need no API docs.
// ignore_for_file: public_member_api_docs

import 'package:flutter/cupertino.dart' show CupertinoThemeData;
import 'package:flutter/material.dart';

/// Iteral's own colours: the same tokens as the Iteral web app, light or dark after
/// the device. Deliberately independent of the app's theme, so the sheet reads as
/// Iteral's and not as part of the app.
@immutable
class IteralPalette {
  const IteralPalette._({
    required this.brightness,
    required this.ink,
    required this.paper,
    required this.surface,
    required this.carton,
    required this.line,
    required this.stone,
    required this.graphite,
    required this.lead,
    required this.accent,
    required this.accentStrong,
    required this.accentSoft,
    required this.onAccentSoft,
    required this.danger,
    required this.scrim,
    required this.shadow,
  });

  final Brightness brightness;

  /// Text, and the launcher's background.
  final Color ink;

  /// Text on [ink].
  final Color paper;

  /// The sheet and fields.
  final Color surface;

  /// Quiet fills: the kind switch, chips.
  final Color carton;

  /// Borders.
  final Color line;

  /// Stronger borders, the handle, an empty switch.
  final Color stone;

  /// Secondary text.
  final Color graphite;

  /// Hints, captions, icons.
  final Color lead;

  /// Violet: the main button, focus, selection, dots.
  final Color accent;

  /// The main button while pressed.
  final Color accentStrong;

  /// Focus ring, badges, the avatar.
  final Color accentSoft;

  /// Text on [accentSoft].
  final Color onAccentSoft;

  final Color danger;

  /// Behind the sheet.
  final Color scrim;

  /// Above the sheet.
  final List<BoxShadow> shadow;

  static const light = IteralPalette._(
    brightness: Brightness.light,
    ink: Color(0xFF18181B),
    paper: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    carton: Color(0xFFF4F4F6),
    line: Color(0xFFE7E7EA),
    stone: Color(0xFFD4D4DA),
    graphite: Color(0xFF52525B),
    lead: Color(0xFF71717A),
    accent: Color(0xFF5B47F0),
    accentStrong: Color(0xFF4A36DB),
    accentSoft: Color(0xFFECE9FF),
    onAccentSoft: Color(0xFF4A36DB),
    danger: Color(0xFFE5484D),
    scrim: Color(0x6B09090B),
    shadow: [
      BoxShadow(
          color: Color(0x1F000000), offset: Offset(0, -6), blurRadius: 30),
    ],
  );

  static const dark = IteralPalette._(
    brightness: Brightness.dark,
    ink: Color(0xFFF0F0F2),
    paper: Color(0xFF101012),
    surface: Color(0xFF17171A),
    carton: Color(0xFF222226),
    line: Color(0xFF2A2A2F),
    stone: Color(0xFF3A3A41),
    graphite: Color(0xFFB4B4BC),
    lead: Color(0xFF8A8A94),
    accent: Color(0xFF7C6CFF),
    accentStrong: Color(0xFF6A5AF0),
    accentSoft: Color(0xFF2A2550),
    onAccentSoft: Color(0xFFA99FFF),
    danger: Color(0xFFF2555A),
    scrim: Color(0x99000000),
    shadow: [
      BoxShadow(
          color: Color(0x80000000), offset: Offset(0, -6), blurRadius: 30),
    ],
  );

  /// The palette in effect (light if none is set).
  static IteralPalette of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<IteralStyle>()?.palette ??
      light;

  /// A Material theme for the few Material pieces used inside (text fields, their
  /// menus), so they take these colours and Inter rather than Material's defaults.
  ThemeData get material {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
    ).copyWith(
      primary: accent,
      surface: surface,
      onSurface: ink,
      onSurfaceVariant: lead,
      outline: line,
      error: danger,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: 'packages/$_package/$_family',
      splashFactory: NoSplash.splashFactory,
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: accent,
        selectionColor: accent.withAlpha(0x40),
        selectionHandleColor: accent,
      ),
      cupertinoOverrideTheme: CupertinoThemeData(primaryColor: accent),
    );
  }
}

// ---- Type -------------------------------------------------------------------------------

const _family = 'Inter';
const _package = 'iteral_feedback';

/// Inter weights as the web app uses them: a little heavier than usual.
const regular = 480;
const medium = 550;
const bold = 630;

/// Inter (bundled with the package) at [size] and [weight] (one of [regular],
/// [medium], [bold]). The variable font's weight axis is set directly; the matching
/// [FontWeight] is for fallback fonts (emoji, other scripts).
TextStyle iteralText({
  double size = 14,
  int weight = regular,
  Color? color,
  double? height,
  double? letterSpacing,
}) =>
    TextStyle(
      fontFamily: _family,
      package: _package,
      fontSize: size,
      fontWeight: weight >= bold
          ? FontWeight.w600
          : weight >= medium
              ? FontWeight.w500
              : FontWeight.w400,
      fontVariations: [FontVariation('wght', weight.toDouble())],
      // The web app's letter forms (Inter's cv11: a simpler "a").
      fontFeatures: const [FontFeature('cv11')],
      color: color,
      height: height,
      // Extra line height goes equally above and below, so text sits centred.
      leadingDistribution: TextLeadingDistribution.even,
      letterSpacing: letterSpacing,
    );

/// Puts an [IteralPalette] and matching text and Material styles in effect.
class IteralStyle extends InheritedWidget {
  /// Applies [palette] below.
  IteralStyle({super.key, required this.palette, required Widget child})
      : super(
          child: Theme(
            data: palette.material,
            child: DefaultTextStyle(
              style: iteralText(color: palette.ink, height: 1.45),
              child: IconTheme(
                data: IconThemeData(color: palette.lead, size: 16),
                child: child,
              ),
            ),
          ),
        );

  final IteralPalette palette;

  @override
  bool updateShouldNotify(IteralStyle old) => old.palette != palette;
}

// ---- Icons ----------------------------------------------------------------------------

/// The few icons the sheet uses, drawn on a 16 × 16 grid, so they do not depend on the
/// app shipping Material icons.
enum IteralGlyph { close, back, check, image }

/// Draws an [IteralGlyph].
class IteralIcon extends StatelessWidget {
  const IteralIcon(this.glyph,
      {super.key, this.size = 16, this.color, this.stroke = 1.6});

  final IteralGlyph glyph;
  final double size;
  final Color? color;

  /// Line width on the 16 × 16 grid.
  final double stroke;

  @override
  Widget build(BuildContext context) {
    final color =
        this.color ?? IconTheme.of(context).color ?? const Color(0xFF71717A);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _GlyphPainter(glyph, color, stroke)),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph, this.color, this.stroke);

  final IteralGlyph glyph;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 16);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    const r = Radius.circular(1.5);
    switch (glyph) {
      case IteralGlyph.close:
        canvas
          ..drawLine(const Offset(4, 4), const Offset(12, 12), paint)
          ..drawLine(const Offset(12, 4), const Offset(4, 12), paint);
      case IteralGlyph.back:
        canvas.drawPath(
          Path()
            ..moveTo(10, 3.5)
            ..lineTo(5.5, 8)
            ..lineTo(10, 12.5),
          paint,
        );
      case IteralGlyph.check:
        canvas.drawPath(
          Path()
            ..moveTo(3.5, 8.4)
            ..lineTo(6.6, 11.4)
            ..lineTo(12.5, 5),
          paint,
        );
      case IteralGlyph.image:
        canvas
          ..drawRRect(
            RRect.fromRectAndRadius(const Rect.fromLTWH(2, 3, 12, 10), r),
            paint,
          )
          ..drawPath(
            Path()
              ..moveTo(2.5, 11)
              ..lineTo(6, 7.5)
              ..lineTo(9, 10.5)
              ..lineTo(11, 8.5)
              ..lineTo(13.5, 11),
            paint,
          )
          ..drawCircle(const Offset(10.5, 6), 1, paint);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color || old.stroke != stroke;
}

/// Iteral's mark: an open ring with a violet dot, optionally on a rounded tile
/// (the logo). Drawn from the web logo's 72 × 72 SVG.
class IteralMark extends StatelessWidget {
  const IteralMark({
    super.key,
    this.size = 22,
    this.tile,
    required this.ring,
    required this.dot,
  });

  final double size;

  /// The tile behind the ring; null draws the ring alone.
  final Color? tile;
  final Color ring;
  final Color dot;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _MarkPainter(tile, ring, dot)),
      );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.tile, this.ring, this.dot);

  final Color? tile;
  final Color ring;
  final Color dot;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 72);
    if (tile case final tile?) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(0, 0, 72, 72), const Radius.circular(18)),
        Paint()..color = tile,
      );
    }
    canvas
      ..drawPath(
        Path()
          ..moveTo(36, 19)
          ..arcToPoint(const Offset(50.72, 27.5),
              radius: const Radius.circular(17),
              largeArc: true,
              clockwise: false),
        Paint()
          ..color = ring
          ..style = PaintingStyle.stroke
          ..strokeWidth = tile == null ? 8 : 7
          ..strokeCap = StrokeCap.round,
      )
      ..drawCircle(const Offset(44.5, 21.3), tile == null ? 6.5 : 5.5,
          Paint()..color = dot);
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.tile != tile || old.ring != ring || old.dot != dot;
}

// ---- Controls ---------------------------------------------------------------------------

/// Something tappable with hover and press states, and the semantics of a button.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onTap,
    required this.builder,
    this.label,
    this.selected,
  });

  final VoidCallback? onTap;
  final Widget Function(BuildContext context, bool hovered, bool pressed)
      builder;

  /// Read out instead of the content, e.g. for icon buttons.
  final String? label;

  /// For segments and toggles.
  final bool? selected;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _hovered = false;
  bool _pressed = false;

  void _press(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      selected: widget.selected,
      label: widget.label,
      excludeSemantics: widget.label != null,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapDown: enabled ? (_) => _press(true) : null,
          onTapUp: enabled ? (_) => _press(false) : null,
          onTapCancel: enabled ? () => _press(false) : null,
          child:
              widget.builder(context, enabled && _hovered, enabled && _pressed),
        ),
      ),
    );
  }
}

/// The violet main action ("Send"), as wide as its parent.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final p = IteralPalette.of(context);
    return Pressable(
      onTap: busy ? null : onPressed,
      label: label,
      builder: (context, hovered, pressed) => AnimatedOpacity(
        duration: const Duration(milliseconds: 120),
        opacity: onPressed == null && !busy ? 0.4 : 1,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: hovered || pressed ? p.accentStrong : p.accent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Color(0xFFFFFFFF)),
                )
              : Text(
                  label,
                  style: iteralText(
                      size: 15, weight: medium, color: const Color(0xFFFFFFFF)),
                ),
        ),
      ),
    );
  }
}

/// The outlined secondary action ("Close"), as wide as its parent.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton(
      {super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = IteralPalette.of(context);
    return Pressable(
      onTap: onPressed,
      label: label,
      builder: (context, hovered, pressed) => Container(
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: hovered || pressed ? p.carton : p.surface,
          border: Border.all(color: p.line),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(label, style: iteralText(size: 15, weight: medium)),
      ),
    );
  }
}

/// A plain text action ("Skip").
class LinkButton extends StatelessWidget {
  const LinkButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = IteralPalette.of(context);
    return Pressable(
      onTap: onPressed,
      label: label,
      builder: (context, hovered, pressed) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: iteralText(
              size: 14,
              weight: medium,
              color: hovered || pressed ? p.ink : p.lead),
        ),
      ),
    );
  }
}

/// A quiet square icon button (back).
class GlyphButton extends StatelessWidget {
  const GlyphButton({
    super.key,
    required this.glyph,
    required this.label,
    required this.onPressed,
  });

  final IteralGlyph glyph;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = IteralPalette.of(context);
    return Pressable(
      onTap: onPressed,
      label: label,
      builder: (context, hovered, pressed) => Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: hovered || pressed ? p.carton : null,
          borderRadius: BorderRadius.circular(9),
        ),
        child: IteralIcon(glyph, size: 18, stroke: 2, color: p.ink),
      ),
    );
  }
}

/// Two or more segments on a quiet track, one selected (problem / idea).
class SegmentSwitch<T> extends StatelessWidget {
  const SegmentSwitch({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  final List<(T, String)> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = IteralPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.carton,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        children: [
          for (final (value, label) in segments)
            Expanded(
              child: Pressable(
                onTap: () => onChanged(value),
                selected: value == selected,
                label: label,
                builder: (context, hovered, pressed) {
                  final on = value == selected;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: on ? p.surface : null,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          color: on ? p.line : const Color(0x00000000)),
                      boxShadow: on
                          ? const [
                              BoxShadow(
                                  color: Color(0x0D000000),
                                  offset: Offset(0, 1),
                                  blurRadius: 2),
                            ]
                          : null,
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: iteralText(
                        size: 13.5,
                        weight: medium,
                        color: on || hovered ? p.ink : p.lead,
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// A small on/off switch in Iteral's colours.
class Toggle extends StatelessWidget {
  const Toggle({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = IteralPalette.of(context);
    return Semantics(
      toggled: value,
      label: label,
      child: Pressable(
        onTap: () => onChanged(!value),
        builder: (context, hovered, pressed) => AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 40,
          height: 24,
          padding: const EdgeInsets.all(2),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          decoration: BoxDecoration(
            color: value ? p.accent : p.stone,
            borderRadius: BorderRadius.circular(99),
          ),
          child: Container(
            width: 20,
            height: 20,
            decoration: const BoxDecoration(
              color: Color(0xFFFFFFFF),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                    color: Color(0x33000000),
                    offset: Offset(0, 1),
                    blurRadius: 2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The half pixel that turns a 1px violet border into the 1.5px line of focused
/// fields and chosen options (transparent while [on] is false, so it can animate).
BoxShadow accentLine(IteralPalette p, {required bool on}) => BoxShadow(
      color: on ? p.accent : p.accent.withAlpha(0),
      spreadRadius: 0.5,
    );

/// A text field in the web app's look: hairline border, one violet line (1.5px)
/// while focused.
class IteralField extends StatefulWidget {
  const IteralField({
    super.key,
    this.fieldKey,
    required this.controller,
    required this.hint,
    this.minLines = 1,
    this.maxLines = 1,
    this.maxLength,
    this.autofocus = false,
    this.keyboardType,
    this.autocorrect = true,
    this.textCapitalization = TextCapitalization.none,
    this.onChanged,
  });

  /// Key of the inner [TextField] (for tests).
  final Key? fieldKey;
  final TextEditingController controller;
  final String hint;
  final int minLines;
  final int maxLines;
  final int? maxLength;
  final bool autofocus;
  final TextInputType? keyboardType;
  final bool autocorrect;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onChanged;

  @override
  State<IteralField> createState() => _IteralFieldState();
}

class _IteralFieldState extends State<IteralField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = IteralPalette.of(context);
    final focused = _focus.hasFocus;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: focused ? p.accent : p.line),
        // The extra half pixel outside the border, so the text doesn't move.
        boxShadow: [accentLine(p, on: focused)],
      ),
      child: TextField(
        key: widget.fieldKey,
        controller: widget.controller,
        focusNode: _focus,
        autofocus: widget.autofocus,
        minLines: widget.minLines,
        maxLines: widget.maxLines,
        maxLength: widget.maxLength,
        buildCounter: (_,
                {required currentLength, required isFocused, maxLength}) =>
            null,
        keyboardType: widget.keyboardType,
        autocorrect: widget.autocorrect,
        textCapitalization: widget.textCapitalization,
        onChanged: widget.onChanged,
        style: iteralText(size: 15, color: p.ink, height: 1.45),
        cursorColor: p.accent,
        decoration: InputDecoration(
          hintText: widget.hint,
          hintStyle: iteralText(size: 15, color: p.lead, height: 1.45),
          hintMaxLines: 3,
          isDense: true,
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        ),
      ),
    );
  }
}

/// Initials in a violet circle, for the person sending.
class Initials extends StatelessWidget {
  const Initials(this.name, {super.key, this.size = 24});

  final String name;
  final double size;

  /// "Anna Berger" → "AB", "anna@example.com" → "A".
  static String of(String name) {
    final email = name.contains('@');
    final words = (email ? name.split('@').first : name)
        .split(RegExp(r'[\s._-]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '?';
    final letters = email
        ? words.first.characters.first
        : words.take(2).map((w) => w.characters.first).join();
    return letters.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final p = IteralPalette.of(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: p.accentSoft, shape: BoxShape.circle),
      child: Text(
        of(name),
        style: iteralText(
            size: size * 0.42, weight: bold, color: p.onAccentSoft, height: 1),
      ),
    );
  }
}
