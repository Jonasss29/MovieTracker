import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/new_title/new_title_fields.dart';
import 'package:movietracker/new_title/new_title_form.dart';
import 'package:movietracker/widgets/buttons.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// Adds a title (SPEC.md §5). Covers everything below it.
///
/// Disposes the [form] as soon as the window is gone.
class NewTitleWindow extends StatefulWidget {
  const NewTitleWindow(
    this.form, {
    required this.entries,
    required this.isNarrow,
    required this.onSave,
    required this.onSaveAndNext,
    required this.onCancel,
    required this.onPasteLink,
    this.notice,
    super.key,
  });

  final NewTitleForm form;
  final List<TaggedItem> Function() entries;

  /// Fills everything then.
  final bool isNarrow;
  final VoidCallback onSave;
  final VoidCallback onSaveAndNext;
  final VoidCallback onCancel;

  /// Called to fill in the link from the clipboard.
  final VoidCallback onPasteLink;

  /// Shown above the buttons, so that it does not hide them.
  final Widget? notice;

  @override
  State<NewTitleWindow> createState() => _NewTitleWindowState();
}

class _NewTitleWindowState extends State<NewTitleWindow> {
  @override
  void initState() {
    super.initState();
    // Everything below gives its focus away in this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.form.goTo(ItemField.title);
    });
  }

  @override
  void dispose() {
    widget.form.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      _KeepsFocus(
        ModalBarrier(
          color: DesignTokens.of(context).veil,
          onDismiss: widget.onCancel,
        ),
      ),
      LayoutBuilder(
        builder: (context, constraints) => Padding(
          padding: widget.isNarrow
              ? EdgeInsets.zero
              // There is always room for the hint at the bottom.
              : EdgeInsets.fromLTRB(
                  20,
                  math.min(constraints.maxHeight * 0.09, 64),
                  20,
                  boxHeight(context, 72),
                ),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: widget.isNarrow ? double.infinity : 520,
              ),
              child: _window(context, constraints.maxHeight),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _window(BuildContext context, double height) {
    final texts = AppLocalizations.of(context);
    final tokens = DesignTokens.of(context);
    final isNarrow = widget.isNarrow;
    // Large buttons would leave no room for the fields in a low window.
    final hasFixedButtons = height / textScaleOf(context) >= 400;
    final buttons = Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: _KeepsFocus(_buttons(texts)),
    );
    final fields = SingleChildScrollView(
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, hasFixedButtons ? 8 : 0),
            child: ListenableBuilder(
              listenable: widget.form,
              builder: (context, _) => Column(
                spacing: 12,
                children: [
                  _heading(texts, tokens),
                  NewTitleFields(
                    widget.form,
                    entries: widget.entries(),
                    isNarrow: isNarrow,
                    onSubmitted: widget.onSave,
                    onPasteLink: widget.onPasteLink,
                  ),
                ],
              ),
            ),
          ),
          if (!hasFixedButtons) buttons,
        ],
      ),
    );
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: texts.newTitleHeading,
      child: Material(
        color: isNarrow ? tokens.ground : tokens.glass,
        clipBehavior: Clip.antiAlias,
        shape: isNarrow
            ? null
            : RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(tokens.windowRadius),
                side: BorderSide(color: tokens.popupLine),
              ),
        child: Column(
          mainAxisSize: isNarrow ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Flexible(
              fit: isNarrow ? FlexFit.tight : FlexFit.loose,
              child: Stack(
                fit: isNarrow ? StackFit.expand : StackFit.loose,
                children: [
                  fields,
                  if (widget.notice case final notice?)
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 12,
                      child: Center(child: notice),
                    ),
                ],
              ),
            ),
            if (hasFixedButtons) buttons,
          ],
        ),
      ),
    );
  }

  Widget _heading(AppLocalizations texts, DesignTokens tokens) => Row(
    children: [
      Expanded(child: Text(texts.newTitleHeading, style: tokens.windowHeading)),
      GlyphButton(
        Glyph.star,
        label: texts.favorite,
        size: widget.isNarrow ? 40 : 32,
        isOn: widget.form.favorite,
        colorOn: tokens.favorite,
        onPressed: () => widget.form.favorite = !widget.form.favorite,
      ),
    ],
  );

  Widget _buttons(AppLocalizations texts) => SizedBox(
    width: double.infinity,
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        SecondaryButton(
          label: texts.saveAndNext,
          tooltip: texts.saveAndNextHint,
          keys: widget.isNarrow ? null : texts.saveAndNextKeys,
          isQuiet: true,
          height: 38,
          onPressed: widget.onSaveAndNext,
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            SecondaryButton(
              label: texts.cancel,
              height: 38,
              onPressed: widget.onCancel,
            ),
            PrimaryButton(label: texts.save, onPressed: widget.onSave),
          ],
        ),
      ],
    ),
  );
}

/// Pressing the pointer here does not leave the field for text, which would
/// point out what is wrong with it just before the window closes.
class _KeepsFocus extends StatelessWidget {
  const _KeepsFocus(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => TextFieldTapRegion(child: child);
}
