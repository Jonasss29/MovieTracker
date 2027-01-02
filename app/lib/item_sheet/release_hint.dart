import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/formats.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/widgets/buttons.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// Says in an entry that what the user waits for is out (SPEC.md §4.1).
class ReleaseHint extends StatelessWidget {
  const ReleaseHint(
    this.item, {
    required this.isNarrow,
    required this.onHidden,
    super.key,
  });

  /// Has a release date that is over.
  final MediaItem item;
  final bool isNarrow;
  final VoidCallback onHidden;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final tokens = DesignTokens.of(context);
    final date = item.releaseDate!;
    final awaited = item.status == MediaStatus.awaitingEpisodes
        ? awaitedText(texts, item)
        : null;
    final written = formatReleaseDate(texts, date);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.selected,
        borderRadius: BorderRadius.circular(tokens.cardRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 10, 10, 10),
        child: Row(
          spacing: 11,
          children: [
            GlyphView(Glyph.bell, color: tokens.news),
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 11,
                runSpacing: 6,
                children: [
                  MergeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          awaited != null
                              ? texts.somethingIsOut(awaited)
                              : item.type == MediaType.movie
                              ? texts.movieIsOut
                              : texts.seriesIsOut,
                          style: tokens.strong,
                        ),
                        Text(
                          date.day == null
                              ? texts.outInMonth(written)
                              : texts.outSince(written),
                          style: tokens.small.copyWith(
                            color: tokens.selectedDim,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SecondaryButton(
                    label: texts.hideRelease,
                    tooltip: texts.hideReleaseHint,
                    isSmall: true,
                    height: isNarrow ? 40 : 30,
                    onPressed: onHidden,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
