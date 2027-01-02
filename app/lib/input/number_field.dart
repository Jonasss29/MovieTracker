import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/widgets/buttons.dart';
import 'package:movietracker/widgets/entry_field.dart';

/// The number of a season or an episode that is [by] steps after the one in
/// [text].
String stepNumber(String text, int by) =>
    '${((int.tryParse(text.trim()) ?? 0) + by).clamp(1, 9999)}';

/// A field for the number of a season or an episode, with buttons for the next
/// and the previous one.
class NumberField extends StatelessWidget {
  const NumberField({
    required this.label,
    required this.controller,
    required this.focus,
    required this.onStep,
    required this.onChanged,
    required this.onSubmitted,
    required this.hasProblem,
    required this.isNarrow,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final FocusNode focus;

  /// Called with 1 or -1.
  final ValueChanged<int> onStep;
  final VoidCallback onChanged;
  final VoidCallback onSubmitted;
  final bool hasProblem;
  final bool isNarrow;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    // The arrow keys do the same, so the Tab key does not stop here.
    Widget step(Glyph glyph, String name, int by) => ExcludeFocus(
      child: GlyphButton(
        glyph,
        label: name,
        size: isNarrow ? 36 : 30,
        onPressed: () => onStep(by),
      ),
    );
    return StepKeys(
      onStep: onStep,
      child: FieldFrame(
        focus: focus,
        hasProblem: hasProblem,
        child: Row(
          children: [
            step(Glyph.minus, texts.oneLess(label), -1),
            Expanded(
              child: EntryField(
                label: label,
                controller: controller,
                focus: focus,
                onChanged: onChanged,
                onSubmitted: onSubmitted,
                hasProblem: hasProblem,
                isPlain: true,
                height: isNarrow ? 40 : 34,
                textAlign: TextAlign.center,
              ),
            ),
            step(Glyph.plus, texts.oneMore(label), 1),
          ],
        ),
      ),
    );
  }
}

/// The arrow keys go one step further, for example to the next day.
class StepKeys extends StatelessWidget {
  const StepKeys({required this.onStep, required this.child, super.key});

  /// Called with 1 or -1.
  final ValueChanged<int> onStep;
  final Widget child;

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.arrowUp): () => onStep(1),
      const SingleActivator(LogicalKeyboardKey.arrowDown): () => onStep(-1),
    },
    child: child,
  );
}
