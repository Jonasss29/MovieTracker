import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/storage_problem_text.dart';
import 'package:movietracker/widgets/buttons.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// Adds a title to the watchlist, which is enough to try out the app. The
/// window "New title" replaces it (PLAN.md §6, phase 4, step 3).
Future<void> showProvisionalNewTitle(
  BuildContext context,
  MediaLibrary library,
) => showDialog(
  context: context,
  barrierColor: DesignTokens.of(context).veil,
  animationStyle: AnimationStyle(
    duration: motionOf(context),
    reverseDuration: motionOf(context),
  ),
  builder: (_) => _ProvisionalNewTitle(library),
);

class _ProvisionalNewTitle extends StatefulWidget {
  const _ProvisionalNewTitle(this.library);

  final MediaLibrary library;

  @override
  State<_ProvisionalNewTitle> createState() => _ProvisionalNewTitleState();
}

class _ProvisionalNewTitleState extends State<_ProvisionalNewTitle> {
  final _title = TextEditingController();
  final _focus = FocusNode();
  MediaType _type = MediaType.movie;
  String? _error;
  bool _isSaving = false;

  @override
  void dispose() {
    _title.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving) return;
    _isSaving = true;
    final texts = AppLocalizations.of(context);
    String? error;
    try {
      await widget.library.createItem(
        NewItem(title: _title.text, type: _type, status: MediaStatus.watchlist),
      );
    } on InvalidItemException catch (exception) {
      error = exception.fields.first.reason == InvalidReason.tooLong
          ? texts.titleTooLong
          : texts.titleMissing;
    } on StorageException catch (exception) {
      error = texts.titleNotSaved(storageProblemText(texts, exception.problem));
    } on Object {
      error = texts.titleNotSaved(texts.unexpectedError);
    }
    _isSaving = false;
    if (!mounted) return;
    if (error == null) return Navigator.of(context).pop();
    setState(() => _error = error);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final tokens = DesignTokens.of(context);
    return Dialog(
      backgroundColor: tokens.glass,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.windowRadius),
        side: BorderSide(color: tokens.popupLine),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        // Everything scrolls, so that large text fits into a small window.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [
              TextField(
                controller: _title,
                focusNode: _focus,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: texts.title,
                  errorText: _error,
                  errorMaxLines: 5,
                ),
                onSubmitted: (_) => unawaited(_save()),
              ),
              Wrap(
                spacing: 16,
                runSpacing: 16,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SegmentedButton<MediaType>(
                    showSelectedIcon: false,
                    segments: [
                      for (final type in MediaType.values)
                        ButtonSegment(
                          value: type,
                          label: Text(_typeText(texts, type)),
                        ),
                    ],
                    selected: {_type},
                    onSelectionChanged: (types) =>
                        setState(() => _type = types.single),
                  ),
                  PrimaryButton(
                    label: texts.addToWatchlist,
                    onPressed: () => unawaited(_save()),
                  ),
                ],
              ),
              Text(
                texts.provisionalNotice,
                style: tokens.small.copyWith(color: tokens.dim),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _typeText(AppLocalizations texts, MediaType type) => switch (type) {
  MediaType.movie => texts.movie,
  MediaType.series => texts.series,
};
