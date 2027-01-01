import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/desktop/clipboard.dart';

/// Sent upwards by a field whose text did not get into the clipboard.
class CopyFailed extends Notification {
  const CopyFailed();
}

/// A field for text. All fields of the app are made of this one, because it
/// only copies through the protected function (docs/SECURITY-CONCEPT.md §4.3).
class EntryField extends StatelessWidget {
  const EntryField({
    required this.label,
    required this.controller,
    required this.focus,
    this.hint,
    this.onChanged,
    this.onSubmitted,
    this.hasProblem = false,
    this.isPlain = false,
    this.isLarge = false,
    this.height = 34,
    this.maxLines = 1,
    this.textAlign = TextAlign.start,
    super.key,
  });

  /// Name for screen readers.
  final String label;
  final TextEditingController controller;
  final FocusNode focus;
  final String? hint;

  /// Only called when the user changes the text, not when the app does.
  final VoidCallback? onChanged;

  /// Called with the Enter key. The field keeps the focus.
  final VoidCallback? onSubmitted;
  final bool hasProblem;

  /// Without background and border, because it is inside of something that has
  /// them.
  final bool isPlain;
  final bool isLarge;

  /// Of a field with one line and text in normal size.
  final double height;

  /// With more than one, the Enter key begins a new line.
  final int maxLines;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    final style = isLarge ? tokens.largeField : tokens.body;
    final lineHeight = style.fontSize! * style.height!;
    OutlineInputBorder border(BorderSide side) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(tokens.fieldRadius),
      borderSide: side,
    );
    final idle = hasProblem ? BorderSide(color: tokens.error) : BorderSide.none;
    return Semantics(
      label: label,
      child: Actions(
        // Takes the place of what Flutter does for the keys.
        actions: {
          CopySelectionTextIntent: CallbackAction<CopySelectionTextIntent>(
            onInvoke: (intent) {
              final field = focus.context
                  ?.findAncestorStateOfType<EditableTextState>();
              if (field == null) return null;
              return _copy(field, isCut: intent.collapseSelection);
            },
          ),
        },
        child: TextField(
          controller: controller,
          focusNode: focus,
          style: style,
          textAlign: textAlign,
          minLines: maxLines == 1 ? null : 2,
          maxLines: maxLines,
          cursorColor: tokens.accent,
          autocorrect: false,
          enableSuggestions: false,
          contextMenuBuilder: _menu,
          // Keeps what is below the field in view as well.
          scrollPadding: const EdgeInsets.all(48),
          decoration: InputDecoration(
            isDense: true,
            filled: !isPlain,
            // Otherwise the height depends on the system.
            visualDensity: VisualDensity.standard,
            contentPadding: EdgeInsets.symmetric(
              // Flutter adds 4 inside of a border, and a frame has the same.
              // Together it is as much as in the buttons with a menu.
              horizontal: 8,
              vertical: (height - lineHeight) / 2,
            ),
            hintText: hint,
            hintMaxLines: 1,
            hintStyle: style.copyWith(color: tokens.placeholder),
            border: isPlain ? InputBorder.none : border(idle),
            enabledBorder: isPlain ? InputBorder.none : border(idle),
            focusedBorder: isPlain
                ? InputBorder.none
                : border(
                    BorderSide(
                      color: hasProblem ? tokens.error : tokens.accent,
                    ),
                  ),
          ),
          onChanged: onChanged == null ? null : (_) => onChanged!(),
          onEditingComplete: maxLines == 1 ? () {} : null,
          onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
        ),
      ),
    );
  }

  /// Copies what is marked in the [field]. If that does not work, a cut leaves
  /// the text where it is.
  static Future<void> _copy(
    EditableTextState field, {
    required bool isCut,
  }) async {
    final before = field.textEditingValue;
    final marked = before.selection;
    if (!marked.isValid || marked.isCollapsed) return;
    final isCopied = await copyProtected(marked.textInside(before.text));
    if (!field.mounted) return;
    if (!isCopied) return const CopyFailed().dispatch(field.context);
    // Whatever the user has typed in the meantime stays.
    if (!isCut || field.textEditingValue.text != before.text) return;
    field.userUpdateTextEditingValue(
      before.replaced(marked, ''),
      SelectionChangedCause.keyboard,
    );
  }

  static Widget _menu(BuildContext context, EditableTextState field) {
    ContextMenuButtonItem copying(
      ContextMenuButtonItem item, {
      required bool isCut,
    }) => item.copyWith(
      onPressed: () {
        field.hideToolbar();
        unawaited(_copy(field, isCut: isCut));
      },
    );
    final items = [
      for (final item in field.contextMenuButtonItems)
        ...switch (item.type) {
          ContextMenuButtonType.cut => [copying(item, isCut: true)],
          ContextMenuButtonType.copy => [copying(item, isCut: false)],
          ContextMenuButtonType.paste ||
          ContextMenuButtonType.selectAll => [item],
          // The others would hand the text to somebody else.
          _ => const <ContextMenuButtonItem>[],
        },
    ];
    return items.isEmpty
        ? const SizedBox.shrink()
        : AdaptiveTextSelectionToolbar.buttonItems(
            buttonItems: items,
            anchors: field.contextMenuAnchors,
          );
  }
}

/// Looks like a field around an [EntryField] that is plain, with something next
/// to it.
class FieldFrame extends StatelessWidget {
  const FieldFrame({
    required this.focus,
    required this.child,
    this.hasProblem = false,
    super.key,
  });

  /// The one of the field inside.
  final FocusNode focus;
  final bool hasProblem;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    return ListenableBuilder(
      listenable: focus,
      builder: (context, child) => DecoratedBox(
        decoration: BoxDecoration(
          color: tokens.raised,
          borderRadius: BorderRadius.circular(tokens.fieldRadius),
          border: hasProblem
              ? Border.all(color: tokens.error)
              : focus.hasFocus
              ? Border.all(color: tokens.accent)
              : null,
        ),
        child: child,
      ),
      // All of it looks like the field, so all of it leads there.
      child: TextFieldTapRegion(
        child: MouseRegion(
          cursor: SystemMouseCursors.text,
          child: GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onTap: focus.requestFocus,
            child: SizedBox(width: double.infinity, child: child),
          ),
        ),
      ),
    );
  }
}

/// A field with its name above.
class LabeledField extends StatelessWidget {
  const LabeledField(this.label, {required this.child, super.key});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 5,
      children: [
        // Screen readers read it together with the field.
        ExcludeSemantics(
          child: Text(label, style: tokens.small.copyWith(color: tokens.dim)),
        ),
        child,
      ],
    );
  }
}

/// Why a value was not accepted. Read out as soon as it appears, and moves into
/// view while the user is in the field.
class ProblemText extends StatefulWidget {
  const ProblemText(this.text, {required this.focus, super.key});

  final String text;

  /// The one of the field.
  final FocusNode focus;

  @override
  State<ProblemText> createState() => _ProblemTextState();
}

class _ProblemTextState extends State<ProblemText> {
  @override
  void initState() {
    super.initState();
    widget.focus.addListener(_reveal);
    _reveal();
  }

  @override
  void didUpdateWidget(ProblemText old) {
    super.didUpdateWidget(old);
    if (widget.focus != old.focus) {
      old.focus.removeListener(_reveal);
      widget.focus.addListener(_reveal);
    }
    if (widget.text != old.text || widget.focus != old.focus) _reveal();
  }

  @override
  void dispose() {
    widget.focus.removeListener(_reveal);
    super.dispose();
  }

  /// After the field, which does the same as soon as it has the focus. If that
  /// one is further up, it leaves enough room below.
  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !widget.focus.hasFocus) return;
    unawaited(
      Scrollable.ensureVisible(
        context,
        duration: motionOf(context),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ),
    );
  });

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    return Semantics(
      liveRegion: true,
      child: Text(
        widget.text,
        style: tokens.small.copyWith(color: tokens.error),
      ),
    );
  }
}
