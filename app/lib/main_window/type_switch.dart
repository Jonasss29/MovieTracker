import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/widgets/pressable.dart';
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
    final tokens = DesignTokens.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: ShapeDecoration(
        color: tokens.raised,
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: isNarrow ? MainAxisSize.max : MainAxisSize.min,
        spacing: 2,
        children: [
          for (final type in [null, ...MediaType.values])
            Flexible(
              fit: isNarrow ? FlexFit.tight : FlexFit.loose,
              child: _segment(context, type),
            ),
        ],
      ),
    );
  }

  Widget _segment(BuildContext context, MediaType? type) {
    final texts = AppLocalizations.of(context);
    final tokens = DesignTokens.of(context);
    final isSelected = type == selected;
    final (label, glyph) = switch (type) {
      null => (texts.both, null),
      MediaType.movie => (texts.movies, Glyph.movie),
      MediaType.series => (texts.seriesPlural, Glyph.series),
    };
    return Pressable(
      label: label,
      isSelected: isSelected,
      ringDistance: 0,
      shrinks: false,
      onPressed: () => onSelected(type),
      builder: (context, {required isHovered}) {
        final color = isSelected || isHovered ? tokens.text : tokens.dim;
        return AnimatedContainer(
          duration: motionOf(context),
          height: boxHeight(context, isNarrow ? 38 : 30),
          padding: EdgeInsets.symmetric(horizontal: isNarrow ? 4 : 12),
          decoration: ShapeDecoration(
            color: isSelected
                ? tokens.segmentOn
                : tokens.segmentOn.withValues(alpha: 0),
            shape: const StadiumBorder(),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 7,
            children: [
              // Large text needs the room itself in a narrow window.
              if (glyph != null && (!isNarrow || textScaleOf(context) < 1.5))
                GlyphView(glyph, color: color, size: 16),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: (isSelected ? tokens.strong : tokens.body).copyWith(
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
