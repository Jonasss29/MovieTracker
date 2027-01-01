import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/widgets/pressable.dart';

/// One part of a [SegmentSwitch].
typedef Segment<T> = ({T value, String label, Glyph? glyph});

/// A few choices next to each other, one of which is always chosen.
class SegmentSwitch<T> extends StatelessWidget {
  const SegmentSwitch({
    required this.segments,
    required this.selected,
    required this.onSelected,
    this.segmentHeight = 30,
    this.isStretched = false,
    super.key,
  });

  final List<Segment<T>> segments;
  final T selected;
  final ValueChanged<T> onSelected;
  final double segmentHeight;

  /// Fills the width, and all parts are equally wide.
  final bool isStretched;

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
        mainAxisSize: isStretched ? MainAxisSize.max : MainAxisSize.min,
        spacing: 2,
        children: [
          for (final segment in segments)
            Flexible(
              fit: isStretched ? FlexFit.tight : FlexFit.loose,
              child: _segment(context, segment),
            ),
        ],
      ),
    );
  }

  Widget _segment(BuildContext context, Segment<T> segment) {
    final tokens = DesignTokens.of(context);
    final (:value, :label, :glyph) = segment;
    final isSelected = value == selected;
    return Pressable(
      label: label,
      isSelected: isSelected,
      ringDistance: 0,
      shrinks: false,
      onPressed: () => onSelected(value),
      builder: (context, {required isHovered}) {
        final color = isSelected || isHovered ? tokens.text : tokens.dim;
        return AnimatedContainer(
          duration: motionOf(context),
          height: boxHeight(context, segmentHeight),
          padding: EdgeInsets.symmetric(horizontal: isStretched ? 4 : 12),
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
              // Large text needs the room itself if there is not much.
              if (glyph != null &&
                  (!isStretched || textScaleOf(context) < 1.5))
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
