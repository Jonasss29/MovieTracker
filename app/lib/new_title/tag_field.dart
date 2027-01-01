import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/widgets/entry_field.dart';
import 'package:movietracker/widgets/pressable.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// Shows the chosen tags and adds others: the Enter key takes the first
/// suggestion, or the text itself if there is none (SPEC.md §4.1).
class TagField extends StatefulWidget {
  const TagField({
    required this.tags,
    required this.known,
    required this.controller,
    required this.focus,
    required this.onAdded,
    required this.onRemoved,
    required this.onChanged,
    required this.onSubmitted,
    required this.hasProblem,
    required this.isNarrow,
    super.key,
  });

  final List<String> tags;

  /// All tags to choose from, from A to Z.
  final List<String> known;
  final TextEditingController controller;
  final FocusNode focus;
  final ValueChanged<String> onAdded;
  final ValueChanged<String> onRemoved;
  final VoidCallback onChanged;

  /// Called with the Enter key if there is nothing to add.
  final VoidCallback onSubmitted;
  final bool hasProblem;
  final bool isNarrow;

  @override
  State<TagField> createState() => _TagFieldState();
}

class _TagFieldState extends State<TagField> {
  static const _maxKnown = 4;
  static const _margin = 4.0;

  final _popup = OverlayPortalController();

  /// Which suggestion the Enter key takes.
  int _marked = 0;

  String get _typed => widget.controller.text.trim();

  /// The ones that begin with what has been typed, and that itself if it is
  /// not among all tags. Case and accents do not matter for the first ones.
  List<({String name, bool isNew})> get _suggestions {
    final typed = _typed.replaceFirst(RegExp(r'^#\s*'), '');
    if (typed.isEmpty) return const [];
    final key = textKey(typed);
    final chosen = {for (final tag in widget.tags) tag.toLowerCase()};
    bool isSame(String tag) => tag.toLowerCase() == typed.toLowerCase();
    return [
      ...[
        for (final tag in widget.known)
          if (textKey(tag).startsWith(key) &&
              !chosen.contains(tag.toLowerCase()))
            (name: tag, isNew: false),
      ].take(_maxKnown),
      if (!widget.known.any(isSame) && !widget.tags.any(isSame))
        (name: typed, isNew: true),
    ];
  }

  @override
  void initState() {
    super.initState();
    widget.focus.addListener(_update);
    widget.controller.addListener(_update);
  }

  @override
  void dispose() {
    widget.focus.removeListener(_update);
    widget.controller.removeListener(_update);
    super.dispose();
  }

  String _shownFor = '';

  void _update() {
    if (_typed != _shownFor) {
      _shownFor = _typed;
      _marked = 0;
    }
    widget.focus.hasFocus && _suggestions.isNotEmpty
        ? _popup.show()
        : _popup.hide();
    setState(() {});
  }

  void _submit() {
    if (_typed.isEmpty) return widget.onSubmitted();
    final suggestions = _suggestions;
    _add(suggestions.isEmpty ? _typed : suggestions[_marked].name);
  }

  void _add(String name) {
    widget.onAdded(name);
    widget.focus.requestFocus();
  }

  void _move(int by) => setState(
    () =>
        _marked = (_marked + by).clamp(0, math.max(0, _suggestions.length - 1)),
  );

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final chipHeight = widget.isNarrow ? 36.0 : 26.0;
    return OverlayPortal.overlayChildLayoutBuilder(
      controller: _popup,
      overlayChildBuilder: _suggestionList,
      child: FieldFrame(
        focus: widget.focus,
        hasProblem: widget.hasProblem,
        child: LayoutBuilder(
          builder: (context, constraints) => Padding(
            padding: const EdgeInsets.all(_margin),
            child: Wrap(
              spacing: 5,
              runSpacing: 5,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final tag in widget.tags)
                  _TagChip(
                    tag,
                    height: chipHeight,
                    onRemoved: () {
                      widget.onRemoved(tag);
                      widget.focus.requestFocus();
                    },
                  ),
                SizedBox(
                  width: math.min(
                    constraints.maxWidth - 2 * _margin,
                    widget.tags.isEmpty
                        ? double.infinity
                        : 160 * textScaleOf(context),
                  ),
                  child: CallbackShortcuts(
                    bindings: {
                      if (_popup.isShowing) ...{
                        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                            _move(-1),
                        const SingleActivator(
                          LogicalKeyboardKey.arrowDown,
                        ): () =>
                            _move(1),
                      },
                      if (widget.controller.text.isNotEmpty)
                        const SingleActivator(LogicalKeyboardKey.escape): () {
                          widget.controller.clear();
                          widget.onChanged();
                        },
                    },
                    child: EntryField(
                      label: texts.columnTags,
                      hint: texts.addTag,
                      controller: widget.controller,
                      focus: widget.focus,
                      isPlain: true,
                      height: chipHeight,
                      onChanged: widget.onChanged,
                      onSubmitted: _submit,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Below the field, or above it if there is more room.
  Widget _suggestionList(BuildContext context, OverlayChildLayoutInfo layout) {
    // It would hide what is wrong.
    if (widget.hasProblem) return const SizedBox();
    const gap = 4.0;
    final field = MatrixUtils.transformRect(
      layout.childPaintTransform,
      Offset.zero & layout.childSize,
    );
    final below = layout.overlaySize.height - field.bottom;
    final opensUp = below < 200 && field.top > below;
    final tokens = DesignTokens.of(context);
    final texts = AppLocalizations.of(context);
    return Positioned(
      left: field.left,
      width: field.width,
      top: opensUp ? 8 : field.bottom + gap,
      bottom: opensUp ? layout.overlaySize.height - field.top + gap : 8,
      child: Align(
        alignment: opensUp ? Alignment.bottomCenter : Alignment.topCenter,
        // Otherwise a click would take the focus away from the field first.
        child: TextFieldTapRegion(
          child: ExcludeFocus(
            child: Material(
              color: tokens.popup,
              elevation: 8,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(tokens.sheetRadius),
                side: BorderSide(color: tokens.popupLine),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, (:name, :isNew)) in _suggestions.indexed)
                      _Suggestion(
                        isNew ? texts.createTag(name) : name,
                        isMarked: index == _marked,
                        height: widget.isNarrow ? 40 : 34,
                        onPressed: () => _add(name),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Suggestion extends StatelessWidget {
  const _Suggestion(
    this.label, {
    required this.isMarked,
    required this.height,
    required this.onPressed,
  });

  final String label;
  final bool isMarked;
  final double height;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    return Pressable(
      label: label,
      isSelected: isMarked,
      shrinks: false,
      onPressed: onPressed,
      builder: (context, {required isHovered}) => Container(
        constraints: BoxConstraints(minHeight: boxHeight(context, height)),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isMarked || isHovered ? tokens.segmentOn : null,
          borderRadius: BorderRadius.circular(tokens.fieldRadius),
        ),
        child: Text(label, style: tokens.body),
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip(this.name, {required this.height, required this.onRemoved});

  final String name;
  final double height;
  final VoidCallback onRemoved;

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    return Container(
      constraints: BoxConstraints(minHeight: boxHeight(context, height)),
      padding: const EdgeInsets.only(left: 11),
      decoration: ShapeDecoration(
        color: tokens.segmentOn,
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(name, style: tokens.small)),
          Pressable(
            label: AppLocalizations.of(context).removeTag(name),
            tooltip: AppLocalizations.of(context).removeTag(name),
            ringDistance: -2,
            onPressed: onRemoved,
            builder: (context, {required isHovered}) => SizedBox.square(
              dimension: height * symbolScaleOf(context),
              child: Center(
                child: GlyphView(
                  Glyph.close,
                  color: isHovered ? tokens.text : tokens.dim,
                  size: 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
