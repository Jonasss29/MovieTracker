import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/formats.dart';
import 'package:movietracker/item_sheet/browser_question.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/widgets/buttons.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// What the user can do with the link of an entry.
typedef LinkActions = ({
  VoidCallback onCopy,
  VoidCallback onPaste,
  VoidCallback onOpen,

  /// Answers the [BrowserQuestion].
  VoidCallback onConfirm,
  VoidCallback onCancel,
});

/// Where the user is in the movie or series, and the link to go on with
/// (SPEC.md §4.1).
class ProgressBox extends StatelessWidget {
  const ProgressBox(
    this.item, {
    required this.isNarrow,
    required this.color,
    required this.link,
    required this.isAsking,
    super.key,
  });

  final MediaItem item;
  final bool isNarrow;
  final Color color;
  final LinkActions link;

  /// Whether the browser has to be explained first.
  final bool isAsking;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final tokens = DesignTokens.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(tokens.cardRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Text(_progress(texts), style: tokens.heading),
            _host(texts, tokens),
            _buttons(texts),
            if (isAsking)
              BrowserQuestion(
                isNarrow: isNarrow,
                onOpen: link.onConfirm,
                onCancel: link.onCancel,
              ),
          ],
        ),
      ),
    );
  }

  String _progress(AppLocalizations texts) {
    final MediaItem(:type, :status, :season, :episode, :positionSeconds) = item;
    if (status == MediaStatus.awaitingEpisodes) {
      final awaited = awaitedText(texts, item);
      return awaited == null ? texts.waitsForEpisodes : texts.waitsFor(awaited);
    }
    final known = [
      if (season != null && episode != null)
        texts.seasonAndEpisode(season, episode),
      if (positionSeconds != null) formatPosition(positionSeconds),
    ];
    if (known.isNotEmpty) return known.join(valueSeparator);
    return status == MediaStatus.watched
        ? texts.completelyWatched
        : type == MediaType.series || status == MediaStatus.watchlist
        ? texts.notStarted
        : texts.noPosition;
  }

  /// Only the name of the computer. Nobody has to read the rest over the
  /// shoulder of the user.
  Widget _host(AppLocalizations texts, DesignTokens tokens) {
    final link = item.link;
    final host = Text(
      link == null ? texts.withoutLink : linkHost(link),
      style: tokens.body.copyWith(color: tokens.selectedDim),
    );
    return link == null
        ? host
        : Tooltip(
            message: shorten(texts, link, length: 500),
            constraints: const BoxConstraints(maxWidth: 480),
            excludeFromSemantics: true,
            child: host,
          );
  }

  Widget _buttons(AppLocalizations texts) {
    final height = isNarrow ? 40.0 : 30.0;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        if (item.link != null)
          PrimaryButton(
            label: texts.copyLink,
            tooltip: texts.copyLinkHint,
            glyph: Glyph.copy,
            isSmall: true,
            height: height,
            onPressed: link.onCopy,
          ),
        SecondaryButton(
          label: texts.paste,
          tooltip: item.link == null
              ? texts.pasteLinkHint
              : texts.replaceLinkHint,
          glyph: Glyph.paste,
          isSmall: true,
          height: height,
          onPressed: link.onPaste,
        ),
        if (item.link != null)
          SecondaryButton(
            label: texts.openLink,
            tooltip: texts.openLinkHint,
            glyph: Glyph.open,
            isSmall: true,
            height: height,
            onPressed: link.onOpen,
          ),
      ],
    );
  }
}
