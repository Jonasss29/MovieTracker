import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/main_window/table_size.dart';
import 'package:movietracker/main_window/type_switch.dart';
import 'package:movietracker/widgets/buttons.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// The line at the top of the window (SPEC.md §3.1).
///
/// The quick search at the left and the menu at the right follow later. Their
/// places stay empty until then, so that nothing else moves.
class Header extends StatelessWidget {
  const Header({
    required this.size,
    required this.type,
    required this.onType,
    required this.onNew,
    this.filters,
    this.split,
    super.key,
  });

  final TableSize size;
  final MediaType? type;
  final ValueChanged<MediaType?> onType;
  final VoidCallback onNew;

  /// Missing in a narrow window, where they are below the tabs.
  final Widget? filters;

  /// The button that splits the window. Missing if it is somewhere else or if
  /// there is not enough room to split it.
  final Widget? split;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => _header(
      context,
      // Next to an entry, the switch needs every bit of it.
      hasRoom: constraints.maxWidth / textScaleOf(context) >= 700,
    ),
  );

  Widget _header(BuildContext context, {required bool hasRoom}) {
    final texts = AppLocalizations.of(context);
    final isNarrow = size == TableSize.narrow;
    final gap = hasRoom ? 14.0 : 6.0;
    final searchGap = hasRoom ? gap : 0.0;
    final typeSwitch = TypeSwitch(
      selected: type,
      onSelected: onType,
      isNarrow: isNarrow,
    );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (filters case final filters?)
          Padding(padding: const EdgeInsets.only(right: 8), child: filters),
        if (split case final split?)
          Padding(padding: const EdgeInsets.only(right: 8), child: split),
        PrimaryButton(
          label: texts.newTitle,
          tooltip: texts.newTitleHint,
          glyph: Glyph.plus,
          showsLabel: hasRoom,
          onPressed: onNew,
        ),
        SizedBox(width: 36 * symbolScaleOf(context)),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: isNarrow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 10,
              children: [actions, typeSwitch],
            )
          : Row(
              spacing: gap,
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) => Row(
                      spacing: searchGap,
                      children: [
                        // The switch never moves, because this has a fixed
                        // width as long as there is room.
                        Flexible(
                          child: SizedBox(width: 370 * textScaleOf(context)),
                        ),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: math.max(
                              0,
                              constraints.maxWidth - searchGap,
                            ),
                          ),
                          child: typeSwitch,
                        ),
                      ],
                    ),
                  ),
                ),
                actions,
              ],
            ),
    );
  }
}
