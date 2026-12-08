// Internal: not exported by the package, so its members need no API docs.
// ignore_for_file: public_member_api_docs

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'style.dart';

/// A bottom sheet in Iteral's look: slides up over a scrim, has a handle on top, and
/// goes when dragged down, when the scrim is tapped or on Escape. It always reaches the
/// bottom of the screen; an open keyboard covers its lower part, the content stays above.
/// (Sitting on top of the keyboard would leave the scrim showing through the keyboard's
/// rounded corners.)
///
/// Give it a [child] to show it and null to hide it; it keeps the last child while it
/// slides out. [onDismiss] asks the owner to hide it (it does not hide by itself).
class SheetSlot extends StatefulWidget {
  const SheetSlot({
    super.key,
    required this.child,
    required this.onDismiss,
    required this.dismissLabel,
    this.label,
    this.scrim = 1,
    this.scrimKey,
  });

  final Widget? child;
  final VoidCallback onDismiss;

  /// Read out for the scrim, which closes the sheet.
  final String dismissLabel;

  /// Names the sheet for screen readers.
  final String? label;

  /// Strength of the scrim, 0–1 of the palette's.
  final double scrim;
  final Key? scrimKey;

  @override
  State<SheetSlot> createState() => _SheetSlotState();
}

class _SheetSlotState extends State<SheetSlot>
    with SingleTickerProviderStateMixin {
  /// How much of the sheet shows: 0 hidden, 1 fully up.
  late final AnimationController _shown;
  final _sheet = GlobalKey();
  Widget? _last;

  bool get _open => widget.child != null;

  @override
  void initState() {
    super.initState();
    _shown = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _last = widget.child;
    if (_open) _show();
  }

  @override
  void didUpdateWidget(SheetSlot old) {
    super.didUpdateWidget(old);
    if (widget.child != null) _last = widget.child;
    if (_open && old.child == null) {
      _show();
    } else if (!_open && old.child != null) {
      _shown
          .animateBack(0,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeInCubic)
          .then((_) {
        if (mounted && !_open) setState(() => _last = null);
      });
    }
  }

  @override
  void dispose() {
    _shown.dispose();
    super.dispose();
  }

  void _show() => _shown.animateTo(1, curve: Curves.easeOutCubic);

  double get _height => _sheet.currentContext?.size?.height ?? 400;

  /// Follows the finger down (or back up).
  void _drag(double dy) {
    if (!_open) return;
    _shown.value -= dy / _height;
  }

  /// Let go: far enough or fast enough closes, otherwise it springs back.
  void _settle(double velocity) {
    if (!_open || _shown.value >= 1) return;
    if (velocity > 700 || _shown.value < 0.7) {
      widget.onDismiss();
    } else {
      _show();
    }
  }

  bool _onScroll(ScrollNotification n) {
    // Only the sheet's own scroll view, not a text field inside it.
    if (n.depth != 0) return false;
    if (n is OverscrollNotification &&
        n.dragDetails != null &&
        n.overscroll < 0) {
      _drag(-n.overscroll);
    } else if (n is ScrollEndNotification) {
      _settle(n.dragDetails?.primaryVelocity ?? 0);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child ?? _last;
    if (child == null) return const SizedBox.shrink();
    final p = IteralPalette.of(context);
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    final bottom =
        keyboard > 0 ? keyboard + 12 : math.max(16.0, media.viewPadding.bottom);
    final maxHeight =
        math.max(0.0, media.size.height - media.viewPadding.top - 8);
    final wide = media.size.width >= 600;

    final sheet = Container(
      key: _sheet,
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: p.brightness == Brightness.dark
            ? Border(top: BorderSide(color: p.line))
            : null,
        boxShadow: p.shadow,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The handle: always draggable, even when the content scrolls.
            Semantics(
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 12),
                child: Center(
                  child: Container(
                    width: 48,
                    height: 5,
                    decoration: BoxDecoration(
                      color: p.stone,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
              ),
            ),
            Flexible(
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                      parent: ClampingScrollPhysics()),
                  padding: EdgeInsets.fromLTRB(18, 0, 18, bottom),
                  child: child,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return AnimatedBuilder(
      animation: _shown,
      builder: (context, sheetChild) => Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              ignoring: !_open,
              child: Semantics(
                label: widget.dismissLabel,
                button: true,
                onTap: widget.onDismiss,
                child: GestureDetector(
                  key: widget.scrimKey,
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onDismiss,
                  child: ColoredBox(
                    color: p.scrim.withValues(
                        alpha: p.scrim.a * widget.scrim * _shown.value),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: media.viewPadding.left,
            right: media.viewPadding.right,
            bottom: 0,
            child: Align(
              alignment: Alignment.bottomCenter,
              heightFactor: 1,
              child: ConstrainedBox(
                constraints:
                    BoxConstraints(maxWidth: wide ? 560 : double.infinity),
                child: FractionalTranslation(
                  translation: Offset(0, 1 - _shown.value),
                  child: sheetChild,
                ),
              ),
            ),
          ),
        ],
      ),
      child: IgnorePointer(
        ignoring: !_open,
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): widget.onDismiss,
          },
          child: FocusScope(
            child: Semantics(
              scopesRoute: true,
              namesRoute: widget.label != null,
              explicitChildNodes: true,
              label: widget.label,
              onDismiss: widget.onDismiss,
              child: GestureDetector(
                onVerticalDragUpdate: (d) => _drag(d.primaryDelta ?? 0),
                onVerticalDragEnd: (d) => _settle(d.primaryVelocity ?? 0),
                child: sheet,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
