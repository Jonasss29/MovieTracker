import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/widgets/choice_menu.dart';
import 'package:movietracker/widgets/pressable.dart';

/// Shows what is chosen and opens a menu with the other [choices].
class ChoiceButton<T extends Object> extends StatelessWidget {
  const ChoiceButton({
    required this.name,
    required this.selected,
    required this.label,
    required this.choices,
    required this.onSelected,
    this.isActive = false,
    this.height = 34,
    this.maxWidth = double.infinity,
    super.key,
  });

  /// What is chosen here, for screen readers and as a tooltip.
  final String name;
  final T selected;

  /// Name of [selected].
  final String label;

  /// Only asked when the menu opens.
  final List<Choice<T>> Function() choices;
  final ValueChanged<T> onSelected;

  /// Stands out, for example because it hides something.
  final bool isActive;
  final double height;
  final double maxWidth;

  Future<void> _open(BuildContext context) async {
    final choice = await showChoices(
      context,
      choices: choices(),
      selected: selected,
    );
    if (choice != null) onSelected(choice);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    return Pressable(
      label: [name, label].join(', '),
      tooltip: name,
      radius: tokens.fieldRadius,
      onPressed: () => unawaited(_open(context)),
      builder: (context, {required isHovered}) => AnimatedContainer(
        duration: motionOf(context),
        height: boxHeight(context, height),
        constraints: BoxConstraints(maxWidth: maxWidth * textScaleOf(context)),
        padding: const EdgeInsets.only(left: 12, right: 9),
        decoration: BoxDecoration(
          color: isHovered
              ? tokens.raisedHover
              : isActive
              ? tokens.segmentOn
              : tokens.raised,
          borderRadius: BorderRadius.circular(tokens.fieldRadius),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          // Only if the button is wider than it has to be.
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: 5,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: isActive ? tokens.strong : tokens.body,
              ),
            ),
            GlyphView(Glyph.down, color: tokens.dim, size: 14),
          ],
        ),
      ),
    );
  }
}
