import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/formats.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// What is known about an entry, line by line (SPEC.md §4.1).
class ItemValues extends StatelessWidget {
  const ItemValues(
    this.entry, {
    required this.today,
    required this.isNarrow,
    super.key,
  });

  final TaggedItem entry;
  final Day today;
  final bool isNarrow;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final tokens = DesignTokens.of(context);
    final TaggedItem(:item, :tags, :viewings) = entry;
    final status = item.status;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (item.note case final note?)
          _line(context, texts.fieldNote, Text(note)),
        _line(context, texts.columnStatus, Text(statusText(texts, status))),
        if (item.releaseDate case final date?)
          _line(
            context,
            date.isReleasedOn(today)
                ? texts.releasedOn
                : status == MediaStatus.awaitingEpisodes
                ? texts.fieldContinues
                : texts.fieldReleased,
            Text(formatReleaseDate(texts, date)),
          ),
        if (item.ratingTenths case final tenths?)
          _line(
            context,
            texts.columnRating,
            Text(formatRating(context, tenths)),
          ),
        if (tags.isNotEmpty)
          _line(
            context,
            texts.columnTags,
            _chips(tokens, [for (final tag in tags) tag.name]),
          ),
        // The line below says it while it is watched.
        if (item.lastWatchedOn case final day?
            when status != MediaStatus.watched)
          _line(
            context,
            texts.lastWatched,
            Text.rich(
              TextSpan(
                text: formatDay(texts, day),
                children: [
                  const TextSpan(text: '  '),
                  TextSpan(
                    text: formatAgo(texts, day, today),
                    style: tokens.small.copyWith(color: tokens.selectedDim),
                  ),
                ],
              ),
            ),
          ),
        if (viewings.isNotEmpty)
          _line(
            context,
            status == MediaStatus.watched
                ? texts.statusWatched
                : texts.viewings,
            _chips(tokens, [
              for (final viewing in viewings.reversed)
                switch (viewing.completedOn) {
                  null => texts.withoutDay,
                  final day => formatDay(texts, day),
                },
            ]),
          ),
        _line(context, texts.fieldType, Text(typeText(texts, item.type))),
        if (item.details case final details?)
          _line(context, texts.fieldDetails, Text(details)),
      ],
    );
  }

  /// The name is as wide in every line, so that all values are below each
  /// other.
  Widget _line(BuildContext context, String name, Widget value) {
    final tokens = DesignTokens.of(context);
    return MergeSemantics(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: isNarrow ? 10 : 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: 10,
          children: [
            SizedBox(
              width: 74 * textScaleOf(context),
              child: Text(
                name,
                style: tokens.small.copyWith(color: tokens.selectedDim),
              ),
            ),
            Expanded(child: value),
          ],
        ),
      ),
    );
  }

  Widget _chips(DesignTokens tokens, List<String> names) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final name in names)
        DecoratedBox(
          decoration: ShapeDecoration(
            color: tokens.raised,
            shape: const StadiumBorder(),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
            child: Text(name, style: tokens.small),
          ),
        ),
    ],
  );
}
