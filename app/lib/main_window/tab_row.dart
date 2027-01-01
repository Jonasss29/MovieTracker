import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/formats.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/main_window/media_tab.dart';
import 'package:movietracker/main_window/table_size.dart';
import 'package:movietracker/widgets/buttons.dart';
import 'package:movietracker/widgets/choice_menu.dart';
import 'package:movietracker/widgets/pressable.dart';

/// The tabs with the number of their entries (SPEC.md §3.2). If there is not
/// enough room for all of them, an arrow opens a list.
class TabRow extends StatefulWidget {
  const TabRow({
    required this.size,
    required this.tabs,
    required this.selected,
    required this.countOf,
    required this.onSelected,
    required this.onStep,
    super.key,
  });

  final TableSize size;
  final List<MediaTab> tabs;
  final MediaTab selected;
  final int Function(MediaTab tab) countOf;
  final ValueChanged<MediaTab> onSelected;

  /// Called with 1 or -1 when the user turns the mouse wheel.
  final ValueChanged<int> onStep;

  @override
  State<TabRow> createState() => _TabRowState();
}

class _TabRowState extends State<TabRow> {
  /// The list below the arrow covers this much of the tabs.
  static const _arrowWidth = 64.0;

  final _keys = {for (final tab in MediaTab.values) tab: GlobalKey()};
  final _wheel = _WheelSteps();
  bool _isTooWide = false;

  /// Width of the row for which the selected tab has been brought into view.
  double? _width;

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(TabRow old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected || old.size != widget.size) _reveal();
  }

  /// Brings the selected tab into view as soon as it is there.
  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _scrollToSelected(motionOf(context));
  });

  void _scrollToSelected(Duration duration) {
    final tab = _keys[widget.selected]!.currentContext;
    if (tab == null || !tab.mounted) return;
    unawaited(
      Scrollable.ensureVisible(tab, alignment: 0.4, duration: duration),
    );
  }

  bool _onMetrics(ScrollMetricsNotification notification) {
    final ScrollMetrics(:maxScrollExtent, :viewportDimension) =
        notification.metrics;
    final hidden = maxScrollExtent - (_isTooWide ? _arrowWidth : 0);
    if ((hidden > 0) != _isTooWide) {
      // The room for the arrow changes the metrics once more.
      _width = null;
      setState(() => _isTooWide = !_isTooWide);
    } else if (viewportDimension != _width) {
      _width = viewportDimension;
      _scrollToSelected(Duration.zero);
    }
    return true;
  }

  Future<void> _showAll(BuildContext arrow) async {
    final texts = AppLocalizations.of(context);
    final tab = await showChoices(
      arrow,
      selected: widget.selected,
      choices: [
        for (final tab in widget.tabs)
          (
            value: tab,
            label: tab.label(texts),
            detail: formatCount(context, widget.countOf(tab)),
          ),
      ],
    );
    if (tab != null && mounted) widget.onSelected(tab);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    final isMedium = widget.size == TableSize.medium;
    final margin = isMedium ? 8.0 : 14.0;
    final tabs = NotificationListener(
      onNotification: _onMetrics,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.only(
          left: margin,
          right: margin + (_isTooWide ? _arrowWidth : 0),
        ),
        child: Row(
          spacing: 4,
          children: [
            for (final tab in widget.tabs)
              KeyedSubtree(key: _keys[tab], child: _tab(context, tab)),
          ],
        ),
      ),
    );
    return Listener(
      onPointerSignal: (event) {
        if (_wheel.stepFor(event) case final step?) widget.onStep(step);
      },
      child: SizedBox(
        height: _height(context),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Also there if nothing has to fade out. Otherwise the tabs would
            // move to another place in the tree, and Flutter loses track of
            // them for screen readers if a window covers them.
            ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (box) => LinearGradient(
                // Only how transparent they are makes a difference.
                colors: [
                  tokens.text,
                  tokens.text.withValues(alpha: _isTooWide ? 0 : 1),
                ],
                stops: [
                  (1 - 92 / box.width).clamp(0, 1),
                  (1 - 52 / box.width).clamp(0, 1),
                ],
              ).createShader(box),
              child: tabs,
            ),
            if (_isTooWide)
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Builder(
                    builder: (arrow) => GlyphButton(
                      Glyph.down,
                      label: AppLocalizations.of(context).allTabs,
                      size: widget.size == TableSize.narrow ? 40 : 32,
                      onPressed: () => unawaited(_showAll(arrow)),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  double _height(BuildContext context) =>
      boxHeight(context, widget.size == TableSize.narrow ? 42 : 38);

  Widget _tab(BuildContext context, MediaTab tab) {
    final texts = AppLocalizations.of(context);
    final tokens = DesignTokens.of(context);
    final isMedium = widget.size == TableSize.medium;
    final isSelected = tab == widget.selected;
    final count = formatCount(context, widget.countOf(tab));
    return Pressable(
      label: texts.tabWithCount(tab.label(texts), count),
      isSelected: isSelected,
      ringDistance: -1,
      onPressed: () => widget.onSelected(tab),
      builder: (context, {required isHovered}) => AnimatedContainer(
        duration: motionOf(context),
        decoration: ShapeDecoration(
          color: isSelected ? tokens.tabOn : tokens.tabOn.withValues(alpha: 0),
          shape: const StadiumBorder(),
        ),
        // Not animated, so that the row can scroll to the final place at once.
        child: Container(
          height: _height(context),
          padding: EdgeInsets.symmetric(horizontal: isMedium ? 7 : 15),
          child: Row(
            spacing: 5,
            children: [
              Text(
                widget.size == TableSize.wide
                    ? tab.label(texts)
                    : tab.shortLabel(texts),
                style: (isMedium ? tokens.small : tokens.body).copyWith(
                  color: isSelected || isHovered ? tokens.text : tokens.dim,
                  fontWeight: isSelected ? tokens.strong.fontWeight : null,
                ),
              ),
              Text(
                count,
                style: tokens.tiny.copyWith(
                  color: isSelected ? tokens.tabOnCount : tokens.dim,
                  fontWeight: isSelected ? tokens.strong.fontWeight : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Turns the many small movements of a wheel into single steps.
class _WheelSteps {
  static const _pause = Duration(milliseconds: 110);
  static const _distance = 50;

  double _sum = 0;
  Duration _last = Duration.zero;

  /// Returns 1, -1 or null.
  int? stepFor(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return null;
    if (event.timeStamp - _last < _pause) return null;
    _sum += event.scrollDelta.dy + event.scrollDelta.dx;
    if (_sum.abs() < _distance) return null;
    final step = _sum.sign.toInt();
    _sum = 0;
    _last = event.timeStamp;
    return step;
  }
}
