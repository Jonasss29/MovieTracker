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
    required this.filters,
    super.key,
  });

  static const _gap = 14.0;

  final TableSize size;
  final MediaType? type;
  final ValueChanged<MediaType?> onType;
  final VoidCallback onNew;

  /// Missing in a narrow window, where they are below the tabs.
  final Widget? filters;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final isNarrow = size == TableSize.narrow;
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
        PrimaryButton(
          label: texts.newTitle,
          tooltip: texts.newTitleHint,
          glyph: Glyph.plus,
          showsLabel: !isNarrow,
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
              spacing: _gap,
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) => Row(
                      spacing: _gap,
                      children: [
                        // The switch never moves, because this has a fixed
                        // width as long as there is room.
                        Flexible(
                          child: SizedBox(width: 370 * textScaleOf(context)),
                        ),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: math.max(0, constraints.maxWidth - _gap),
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
