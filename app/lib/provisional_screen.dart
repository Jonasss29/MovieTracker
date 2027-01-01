import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/storage_problem_text.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// Shows that everything from the window to the database works together. The
/// main window replaces it (PLAN.md §6, phase 4).
class ProvisionalScreen extends StatefulWidget {
  const ProvisionalScreen({required this.library, super.key});

  final MediaLibrary library;

  @override
  State<ProvisionalScreen> createState() => _ProvisionalScreenState();
}

class _ProvisionalScreenState extends State<ProvisionalScreen> {
  late final _items = widget.library.watchItems();
  final _title = TextEditingController();
  final _focus = FocusNode();
  var _type = MediaType.movie;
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
    if (error == null) _title.clear();
    setState(() => _error = error);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final tokens = DesignTokens.of(context);
    return Scaffold(
      // Everything scrolls, so that large text fits into a small window.
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(24),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 16,
                children: [
                  Text(
                    texts.provisionalNotice,
                    style: tokens.small.copyWith(color: tokens.dim),
                  ),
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
                    children: [
                      SegmentedButton<MediaType>(
                        showSelectedIcon: false,
                        segments: [
                          for (final type in MediaType.values)
                            ButtonSegment(
                              value: type,
                              label: Text(
                                _typeText(texts, type),
                                style: type == _type
                                    ? tokens.strong
                                    : tokens.body,
                              ),
                            ),
                        ],
                        selected: {_type},
                        onSelectionChanged: (types) =>
                            setState(() => _type = types.single),
                      ),
                      FilledButton(
                        onPressed: () => unawaited(_save()),
                        child: Text(texts.addToWatchlist, style: tokens.strong),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            sliver: StreamBuilder(
              stream: _items,
              builder: (context, snapshot) => switch (snapshot) {
                AsyncSnapshot(error: final StorageException error) =>
                  SliverToBoxAdapter(
                    child: Text(storageProblemText(texts, error.problem)),
                  ),
                AsyncSnapshot(data: final items?) when items.isEmpty =>
                  SliverToBoxAdapter(child: Text(texts.noItems)),
                AsyncSnapshot(data: final items?) => SliverList.builder(
                  itemCount: items.length,
                  itemBuilder: (context, index) => _Row(items[index]),
                ),
                _ => const SliverToBoxAdapter(),
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.item);

  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: tokens.rowHeight),
      child: Row(
        spacing: 16,
        children: [
          Expanded(
            child: Text(
              item.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            _typeText(AppLocalizations.of(context), item.type),
            style: TextStyle(color: tokens.dim),
          ),
        ],
      ),
    );
  }
}

String _typeText(AppLocalizations texts, MediaType type) => switch (type) {
  MediaType.movie => texts.movie,
  MediaType.series => texts.series,
};
