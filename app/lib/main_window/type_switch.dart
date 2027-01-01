import 'package:flutter/widgets.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/widgets/segment_switch.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// Chooses between movies, series and both (SPEC.md §3.1).
class TypeSwitch extends StatelessWidget {
  const TypeSwitch({
    required this.selected,
    required this.onSelected,
    this.isNarrow = false,
    super.key,
  });

  /// Null for both.
  final MediaType? selected;
  final ValueChanged<MediaType?> onSelected;

  /// Fills the width and is high enough for a finger.
  final bool isNarrow;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return SegmentSwitch<MediaType?>(
      segments: [
        (value: null, label: texts.both, glyph: null),
        (value: MediaType.movie, label: texts.movies, glyph: Glyph.movie),
        (
          value: MediaType.series,
          label: texts.seriesPlural,
          glyph: Glyph.series,
        ),
      ],
      selected: selected,
      onSelected: onSelected,
      segmentHeight: isNarrow ? 38 : 30,
      isStretched: isNarrow,
    );
  }
}
