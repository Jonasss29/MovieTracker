import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/widgets/buttons.dart';

/// Explains what the browser does with a link before it gets one for the first
/// time (docs/SECURITY-CONCEPT.md §4.5).
class BrowserQuestion extends StatefulWidget {
  const BrowserQuestion({
    required this.isNarrow,
    required this.onOpen,
    required this.onCancel,
    super.key,
  });

  final bool isNarrow;
  final VoidCallback onOpen;
  final VoidCallback onCancel;

  @override
  State<BrowserQuestion> createState() => _BrowserQuestionState();
}

class _BrowserQuestionState extends State<BrowserQuestion> {
  final _openFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _openFocus.requestFocus();
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  @override
  void dispose() {
    _openFocus.dispose();
    super.dispose();
  }

  /// Holding the key that has asked the question must not answer it.
  KeyEventResult _onKey(FocusNode _, KeyEvent event) =>
      event is KeyRepeatEvent &&
          [
            LogicalKeyboardKey.enter,
            LogicalKeyboardKey.numpadEnter,
            LogicalKeyboardKey.space,
          ].contains(event.logicalKey)
      ? KeyEventResult.handled
      : KeyEventResult.ignored;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final tokens = DesignTokens.of(context);
    final height = widget.isNarrow ? 40.0 : 38.0;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: tokens.line)),
        ),
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 14,
            children: [
              MergeSemantics(
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [
                      Text(texts.browserQuestion, style: tokens.strong),
                      Text(texts.browserHistory),
                      Text(
                        texts.browserWithoutHistory,
                        style: tokens.small.copyWith(color: tokens.selectedDim),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    SecondaryButton(
                      label: texts.cancel,
                      height: height,
                      onPressed: widget.onCancel,
                    ),
                    PrimaryButton(
                      label: texts.openLink,
                      glyph: Glyph.open,
                      height: height,
                      focus: _openFocus,
                      onPressed: widget.onOpen,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
