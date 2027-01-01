import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/widgets/pressable.dart';

/// One line of a menu. The [detail] is less important, such as a number.
typedef Choice<T> = ({T value, String label, String? detail});

/// Opens a menu at the widget of [context] and returns what the user picks, or
/// null if they close it.
Future<T?> showChoices<T extends Object>(
  BuildContext context, {
  required List<Choice<T>> choices,
  required T selected,
}) {
  final navigator = Navigator.of(context);
  final button = context.findRenderObject()! as RenderBox;
  final origin = button.localToGlobal(
    Offset.zero,
    ancestor: navigator.context.findRenderObject(),
  );
  return navigator.push(
    _ChoiceRoute(
      button: origin & button.size,
      choices: choices,
      selected: selected,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      transitionDuration: motionOf(context),
    ),
  );
}

class _ChoiceRoute<T extends Object> extends PopupRoute<T> {
  _ChoiceRoute({
    required this.button,
    required this.choices,
    required this.selected,
    required this.barrierLabel,
    required this.transitionDuration,
  });

  final Rect button;
  final List<Choice<T>> choices;
  final T selected;

  @override
  final String barrierLabel;

  @override
  final Duration transitionDuration;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => CustomSingleChildLayout(
    delegate: _BesideButton(button),
    child: _ChoiceList(choices: choices, selected: selected),
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => FadeTransition(opacity: animation, child: child);
}

/// Below the button, or above it if there is not enough room.
class _BesideButton extends SingleChildLayoutDelegate {
  const _BesideButton(this.button);

  static const _margin = 8.0;
  static const _gap = 4.0;

  final Rect button;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.deflate(const EdgeInsets.all(_margin)).loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final lowest = size.height - _margin - childSize.height;
    final below = button.bottom + _gap;
    final above = button.top - _gap - childSize.height;
    return Offset(
      button.left.clamp(_margin, size.width - _margin - childSize.width),
      below <= lowest ? below : above.clamp(_margin, lowest),
    );
  }

  @override
  bool shouldRelayout(_BesideButton old) => old.button != button;
}

class _ChoiceList<T extends Object> extends StatelessWidget {
  const _ChoiceList({required this.choices, required this.selected});

  final List<Choice<T>> choices;
  final T selected;

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    return Material(
      color: tokens.popup,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.sheetRadius),
        side: BorderSide(color: tokens.popupLine),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(6),
        child: IntrinsicWidth(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final choice in choices)
                _ChoiceLine(choice, isSelected: choice.value == selected),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoiceLine<T extends Object> extends StatelessWidget {
  const _ChoiceLine(this.choice, {required this.isSelected});

  final Choice<T> choice;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    final (:value, :label, :detail) = choice;
    return Pressable(
      label: [label, ?detail].join(', '),
      isSelected: isSelected,
      autofocus: isSelected,
      radius: tokens.fieldRadius,
      ringDistance: -1,
      shrinks: false,
      onPressed: () => Navigator.of(context).pop(value),
      builder: (context, {required isHovered}) => Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isHovered
              ? tokens.segmentOn
              : isSelected
              ? tokens.raised
              : null,
          borderRadius: BorderRadius.circular(tokens.fieldRadius),
        ),
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: Text(
                label,
                style: isSelected ? tokens.strong : tokens.body,
              ),
            ),
            if (detail != null)
              Text(detail, style: tokens.tiny.copyWith(color: tokens.dim)),
            // Always takes its room, so that all numbers are below each other.
            Opacity(
              opacity: isSelected ? 1 : 0,
              child: GlyphView(Glyph.check, color: tokens.dim, size: 16),
            ),
          ],
        ),
      ),
    );
  }
}
