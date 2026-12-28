import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;

import 'design.dart';
import 'icons.dart';
import 'model.dart';
import 'widgets.dart';

/// Width of the table, measured in text widths: with larger text a window counts as smaller.
enum TableSize { wide, medium, narrow }

/// A column: a fixed or smallest width and a share of what is left.
class _Track {
  const _Track(this.min, [this.share = 0]);
  final double min, share;
}

List<double> _solve(List<_Track> tracks, double width, double gap) {
  var free = width - gap * (tracks.length - 1);
  final out = List<double>.filled(tracks.length, 0), open = <int>{};
  for (final (n, t) in tracks.indexed) {
    if (t.share == 0) {
      free -= out[n] = t.min;
    } else {
      open.add(n);
    }
  }
  while (open.isNotEmpty) {
    final unit = free / open.fold(0.0, (s, n) => s + tracks[n].share);
    final small = open.where((n) => tracks[n].min > unit * tracks[n].share).toList();
    if (small.isEmpty) {
      for (final n in open) {
        out[n] = (unit * tracks[n].share).clamp(0, double.infinity);
      }
      break;
    }
    for (final n in small) {
      free -= out[n] = tracks[n].min;
      open.remove(n);
    }
  }
  return out;
}

const _columns = {
  'all': ['year', 'status', 'stand', 'rating', 'changed'],
  'watching': ['year', 'stand', 'seen'],
  'watchlist': ['year', 'tags', 'since'],
  'awaiting': ['year', 'stand', 'rel', 'rating'],
  'paused': ['year', 'stand', 'since'],
  'watched': ['year', 'rating', 'seen'],
  'dropped': ['year', 'stand', 'rating', 'seen'],
};

const _next = {
  'watchlist': ('Anfangen', 'play'),
  'watching': ('Fertig gesehen', 'check'),
  'paused': ('Weiterschauen', 'play'),
  'awaiting': ('Weiterschauen', 'play'),
  'watched': ('Noch mal schauen', 'again'),
  'dropped': ('Doch weiter', 'play'),
};
(String, String) nextStepOf(Item i) => _next[i.status]!;

class ItemTable extends StatefulWidget {
  const ItemTable({super.key, required this.app, required this.size, required this.onOpen, required this.scroll, required this.focus});
  final AppState app;
  final TableSize size;
  final ValueChanged<Item> onOpen;
  final ScrollController scroll;
  final FocusNode focus;

  /// Variants to measure: rows bound to their entry or to their place, and how far rows are prepared outside of the view.
  static bool keyed = false;
  static double ahead = 250;

  @override
  State<ItemTable> createState() => _ItemTableState();
}

class _ItemTableState extends State<ItemTable> {
  bool _focused = false;

  AppState get app => widget.app;
  bool get _narrow => widget.size == TableSize.narrow;

  List<String> _visibleColumns(List<Item> rows) {
    final all = _columns[app.tab]!;
    if (_narrow) {
      return [
        if (app.tab == 'awaiting') 'rel',
        if (app.tab == 'watched') 'rating',
        if (rows.any((i) => i.canStep)) 'inc',
      ];
    }
    return [for (final c in all) if (widget.size == TableSize.wide || c != 'year' && c != 'changed') c];
  }

  _Track _track(String c, double k) {
    final wide = widget.size == TableSize.wide;
    final t = switch (c) {
      'year' => const _Track(58),
      'status' => _Track(wide ? 150 : 148),
      'stand' when app.kind == 'movie' && wide => const _Track(110, .7),
      'stand' => wide ? const _Track(186, .5) : const _Track(180),
      'tags' => const _Track(120, 1.1),
      'rating' => _Track(_narrow ? 34 : 56),
      'changed' => const _Track(108, .3),
      'seen' => wide ? const _Track(124, .5) : const _Track(120, .7),
      'since' => const _Track(110, .7),
      'rel' => _narrow ? const _Track(100) : const _Track(150, .8),
      'inc' => const _Track(44),
      _ => throw ArgumentError(c),
    };
    return _Track(t.min * k, t.share);
  }

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context), k = textScale(context), icons = iconScale(context);
    final soon = app.soonOpen ? app.soon : const <Item>[], rows = [...soon, ...app.listed];
    final columns = _visibleColumns(rows), gap = _narrow ? 8.0 : 14.0;
    final pad = _narrow ? const EdgeInsets.only(left: 6) : const EdgeInsets.only(left: 10, right: 8);
    final extent = grow(context, _narrow ? d.narrowRowHeight + 21 * (k - 1) : d.rowHeight) + 1;
    final edge = _narrow ? 6.0 : 12.0;
    return Padding(
      padding: EdgeInsets.only(left: edge),
      child: LayoutBuilder(builder: (context, box) {
        final widths = _solve([
          _Track(20 * icons),
          const _Track(0, 1.6),
          for (final c in columns) _track(c, k),
          if (_narrow) _Track(40 * icons) else ...[_Track(30 * icons), _Track(32 * icons)],
        ], box.maxWidth - edge - pad.horizontal, gap);
        return Column(children: [
          if (app.soon.isNotEmpty) Padding(padding: EdgeInsets.only(right: edge), child: _SoonFold(app: app)),
          if (!_narrow) Padding(padding: EdgeInsets.only(right: edge, bottom: 2), child: _Header(app: app, columns: columns, widths: widths, gap: gap, pad: pad)),
          Expanded(
            child: Focus(
              focusNode: widget.focus,
              onFocusChange: (_) {
                final v = widget.focus.hasPrimaryFocus && FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
                if (v != _focused) setState(() => _focused = v);
              },
              child: Semantics(
                label: 'Einträge, ${rows.length}',
                explicitChildNodes: true,
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
                  child: RawScrollbar(
                    controller: widget.scroll,
                    thumbVisibility: true,
                    interactive: true,
                    thickness: _narrow ? 4 : 6,
                    radius: const Radius.circular(3),
                    crossAxisMargin: _narrow ? 1 : 3, // lies in the margin, so rows keep their full width
                    thumbColor: d.scrollThumb,
                    child: ListView.builder(
                      controller: widget.scroll,
                      clipBehavior: Clip.hardEdge,
                      itemExtent: extent,
                      itemCount: rows.length,
                      scrollCacheExtent: ScrollCacheExtent.pixels(ItemTable.ahead),
                      padding: EdgeInsets.only(right: edge, bottom: 12),
                      itemBuilder: (context, n) {
                        final i = rows[n], selected = i.id == app.selectedId;
                        return Padding(
                          key: ItemTable.keyed ? ValueKey(i.id) : null,
                          padding: const EdgeInsets.only(bottom: 1),
                          child: ItemRow(item: i, app: app, columns: columns, widths: widths, gap: gap, pad: pad, size: widget.size, selected: selected, ring: selected && _focused, onOpen: widget.onOpen),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ]);
      }),
    );
  }
}

class _SoonFold extends StatelessWidget {
  const _SoonFold({required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context), next = app.soon.first;
    return Tap(
      onTap: app.toggleSoon,
      radius: d.radius,
      shrink: false,
      ringInset: 1,
      label: 'Noch nicht erschienen, ${app.soon.length}',
      on: app.soonOpen,
      builder: (context, hover) => Container(
        height: grow(context, 37),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.only(left: 4),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: d.line))),
        child: Row(spacing: 6, children: [
          RotatedBox(quarterTurns: app.soonOpen ? 0 : 3, child: Glyph('down', color: d.dim)),
          Flexible(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: 'Noch nicht erschienen ', style: type(14, d.text, weight: 600)),
                TextSpan(text: '${app.soon.length}', style: type(12, d.dim, figures: true)),
                if (!app.soonOpen) TextSpan(text: '     als Nächstes: ${next.title}, ${releaseAway(next.release!)}', style: type(13, d.dim)),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ]),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.app, required this.columns, required this.widths, required this.gap, required this.pad});
  final AppState app;
  final List<String> columns;
  final List<double> widths;
  final double gap;
  final EdgeInsets pad;

  String _label(String c) => switch (c) {
        'title' => 'Titel',
        'year' => 'Jahr',
        'status' => 'Status',
        'stand' => app.tab == 'awaiting' ? 'Wartet auf' : 'Stand',
        'tags' => 'Tags',
        'rating' => 'Note',
        'changed' => 'Geändert',
        'seen' => app.tab == 'watched' ? 'Gesehen am' : 'Zuletzt gesehen',
        'since' => app.tab == 'watchlist' ? 'Gemerkt' : 'Pausiert',
        'rel' => 'Termin',
        _ => '',
      };

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context);
    Widget cell(String c, double w) {
      final sortable = sorts.containsKey(c), on = app.sortKey == c, text = Text(_label(c), maxLines: 1, softWrap: false, overflow: TextOverflow.clip, style: type(13, on ? d.text : d.dim));
      return SizedBox(
        width: w,
        child: Align(
          alignment: c == 'rating' ? Alignment.centerRight : Alignment.centerLeft,
          child: !sortable
              ? text
              : Tap(
                  onTap: () => app.sortBy(c),
                  label: 'Nach ${_label(c)} sortieren',
                  on: on,
                  radius: 4,
                  shrink: false,
                  builder: (context, hover) => SizedBox(
                    height: grow(context, 28),
                    child: Row(mainAxisSize: MainAxisSize.min, spacing: 2, children: [
                      Flexible(child: hover ? Text(_label(c), maxLines: 1, softWrap: false, style: type(13, d.text)) : text),
                      if (on) Glyph('down', size: 14, color: d.text),
                    ]),
                  ),
                ),
        ),
      );
    }

    return Container(
      height: grow(context, 32),
      padding: pad,
      decoration: BoxDecoration(color: d.header, borderRadius: BorderRadius.circular(10)),
      child: Row(spacing: gap, children: [
        SizedBox(width: widths[0]),
        cell('title', widths[1]),
        for (final (n, c) in columns.indexed) cell(c, widths[n + 2]),
      ]),
    );
  }
}

class ItemRow extends StatefulWidget {
  const ItemRow({super.key, required this.item, required this.app, required this.columns, required this.widths, required this.gap, required this.pad, required this.size, required this.selected, required this.ring, required this.onOpen});
  final Item item;
  final AppState app;
  final List<String> columns;
  final List<double> widths;
  final double gap;
  final EdgeInsets pad;
  final TableSize size;
  final bool selected, ring;
  final ValueChanged<Item> onOpen;

  @override
  State<ItemRow> createState() => _ItemRowState();
}

class _ItemRowState extends State<ItemRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context), i = widget.item, app = widget.app, narrow = widget.size == TableSize.narrow;
    final active = widget.selected || _hover, dim = widget.selected ? d.selectedDim : d.dim;
    void edit() => app.notBuilt('Das Ändern von Feldern');

    Widget stand() => Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
          if (i.series && i.season != null) Text('S${i.season} F${i.episode}', maxLines: 1, style: type(14.5, d.text, figures: true)),
          if (i.editable)
            Dashed(i.position == null ? 'Zeit' : fmtPosition(i.position!), style: type(14.5, i.position == null ? dim : d.text, figures: true), visible: i.position != null || active, onTap: edit, tooltip: 'Position ändern')
          else if (i.position != null)
            Text(fmtPosition(i.position!), maxLines: 1, style: type(14.5, d.text, figures: true)),
        ]);
    Widget plusOne() => Tap(
          onTap: () => app.nextEpisode(i),
          label: 'Folge plus eins',
          tooltip: 'Nächste Folge (Alt+↑)',
          builder: (context, hover) => AnimatedContainer(
            duration: motion(context),
            height: grow(context, narrow ? 36 : 28),
            constraints: BoxConstraints(minWidth: narrow ? 42 : 40),
            padding: const EdgeInsets.symmetric(horizontal: 7),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: hover ? d.accent : d.accent.withValues(alpha: 0),
              border: Border.all(color: hover ? d.accent : widget.selected ? d.selectedMiniLine : d.miniLine),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text('+1', style: type(13, hover ? d.onAccent : d.text, figures: true)),
          ),
        );
    Widget words(String t) => Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: type(14.5, dim, figures: true));
    Widget cell(String c, double w) => switch (c) {
          'year' => Align(
              alignment: Alignment.centerLeft,
              child: i.year == null
                  ? Dashed('Jahr', style: type(14.5, dim), visible: active, onTap: edit, tooltip: 'Jahr eintragen')
                  : Dashed('${i.year}', style: type(14.5, dim, figures: true), line: active, onTap: edit, tooltip: 'Jahr ändern'),
            ),
          'status' => Drop(name: 'Status', value: i.status, quiet: true, arrow: active, height: 28, options: [for (final MapEntry(:key, :value) in statusLabels.entries) if (key != 'awaiting' || i.series) (key, value)], onPick: (v) => app.setStatus(i, v)),
          'stand' => Row(children: [
              ConstrainedBox(constraints: BoxConstraints(minWidth: (widget.size == TableSize.wide ? 132 : 130) * textScale(context)), child: stand()),
              if (i.canStep) ...[const SizedBox(width: 10), plusOne()],
            ]),
          'tags' => words(i.tags.join(', ')),
          'rating' => Align(alignment: Alignment.centerRight, child: Text(i.rating == null ? '' : fmtRating(i.rating!), maxLines: 1, style: type(13, d.text, figures: true))),
          'changed' => words(ago(i.changed)),
          'seen' => app.tab == 'watched' ? Text(i.seen == null ? '' : fmtDate(i.seen!), maxLines: 1, style: type(14.5, dim, figures: true)) : words(ago(i.seen)),
          'since' => words(ago(i.since)),
          'rel' => Row(spacing: 12, children: [
              Dashed(i.release == null ? 'Termin' : fmtRelease(i.release!), style: type(narrow ? 13 : 14.5, i.release == null ? dim : d.text), visible: i.release != null || active, onTap: edit, tooltip: 'Termin ändern'),
              if (i.release != null && widget.size == TableSize.wide) Flexible(child: Text(releaseAway(i.release!), maxLines: 1, overflow: TextOverflow.ellipsis, style: type(13, dim))),
            ]),
          'inc' => i.canStep ? Align(alignment: Alignment.centerRight, child: plusOne()) : const SizedBox(),
          _ => const SizedBox(),
        };

    final (nextLabel, nextIcon) = nextStepOf(i);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onOpen(i),
        child: FocusRing(
          show: widget.ring,
          radius: d.rowRadius,
          inset: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(color: widget.selected ? d.selected : _hover ? d.rowHover : null, borderRadius: BorderRadius.circular(d.rowRadius)),
            child: Padding(
              padding: widget.pad,
              // Only the buttons of the chosen row can be reached with Tab, otherwise the list would be a dead end.
              child: FocusTraversalGroup(child: ExcludeFocus(
                excluding: !widget.selected,
                child: Row(spacing: widget.gap, children: [
                  SizedBox(width: widget.widths[0], child: Align(alignment: Alignment.centerLeft, child: Glyph(i.series ? 'series' : 'movie', color: dim))),
                  SizedBox(
                    width: widget.widths[1],
                    child: Semantics(
                      selected: widget.selected,
                      button: true,
                      label: '${i.title}, ${i.series ? 'Serie' : 'Film'}${i.favourite ? ', Favorit' : ''}',
                      excludeSemantics: true,
                      onTap: () => widget.onOpen(i),
                      child: narrow ? _TwoLines(i, app: app, dim: dim) : _OneLine(i, dim: dim, year: widget.size != TableSize.wide),
                    ),
                  ),
                  for (final (n, c) in widget.columns.indexed) SizedBox(width: widget.widths[n + 2], child: cell(c, widget.widths[n + 2])),
                  if (!narrow) IconTap(nextIcon, label: nextLabel, tooltip: '$nextLabel (Strg+Enter)', width: 30, color: active ? null : d.dim.withValues(alpha: .55), onTap: () => app.nextStep(i)),
                  if (i.link.isEmpty)
                    SizedBox(width: (narrow ? 40 : 32) * iconScale(context))
                  else
                    IconTap('copy', label: 'Link kopieren', tooltip: 'Link kopieren (Strg+C)', width: narrow ? 40 : 32, height: narrow ? 40 : 32, color: widget.selected && !_hover ? dim : null, onTap: () => app.say('Link kopiert (hier nur simuliert).')),
                ]),
              )),
            ),
          ),
        ),
      ),
    );
  }
}

class _TitleLine extends StatelessWidget {
  const _TitleLine(this.i, {this.yearColour});
  final Item i;
  final Color? yearColour;

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context);
    return Row(mainAxisSize: MainAxisSize.min, spacing: 7, children: [
      Flexible(child: Text(i.title, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: type(14.5, d.text))),
      if (yearColour != null && i.year != null) Text('${i.year}', maxLines: 1, style: type(14.5, yearColour!, figures: true)),
      if (i.favourite) Glyph('star', size: 14, color: d.favourite, fill: true),
      if (i.isNew) const NewPill('neu'),
    ]);
  }
}

/// Title, and the note behind it as long as there is room for a few words.
class _OneLine extends StatelessWidget {
  const _OneLine(this.i, {required this.dim, required this.year});
  final Item i;
  final Color dim;
  final bool year;

  @override
  Widget build(BuildContext context) => CustomMultiChildLayout(delegate: _NoteLayout(), children: [
        LayoutId(id: 'title', child: _TitleLine(i, yearColour: year ? dim : null)),
        if (i.notes.isNotEmpty) LayoutId(id: 'note', child: Text(i.notes, maxLines: 1, overflow: TextOverflow.ellipsis, style: type(13, dim))),
      ]);
}

class _NoteLayout extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    final title = layoutChild('title', BoxConstraints.loose(size));
    positionChild('title', Offset(0, (size.height - title.height) / 2));
    if (!hasChild('note')) return;
    final left = title.width + 12, room = size.width - left;
    final note = layoutChild('note', BoxConstraints(maxWidth: room >= 80 ? room : 0, maxHeight: room >= 80 ? size.height : 0));
    positionChild('note', Offset(left, (size.height - note.height) / 2));
  }

  @override
  bool shouldRelayout(_NoteLayout old) => false;
}

/// Narrow window: the title has the whole line, everything else stands below.
class _TwoLines extends StatelessWidget {
  const _TwoLines(this.i, {required this.app, required this.dim});
  final Item i;
  final AppState app;
  final Color dim;

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context);
    final stand = [if (i.series && i.season != null) 'S${i.season} F${i.episode}', if (i.position != null) fmtPosition(i.position!)].join('  ');
    final note = i.notes.isNotEmpty ? i.notes : app.tab == 'watchlist' ? i.tags.join(', ') : '';
    final parts = [
      if (app.tab == 'all') TextSpan(text: statusLabels[i.status]),
      if (stand.isNotEmpty) TextSpan(text: stand, style: TextStyle(color: d.text)),
      if (app.tab == 'watched' && i.seen != null) TextSpan(text: fmtDate(i.seen!)),
      if (i.year != null) TextSpan(text: '${i.year}'),
      if (note.isNotEmpty) TextSpan(text: note),
    ];
    return Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
      _TitleLine(i),
      if (parts.isNotEmpty)
        Text.rich(
          TextSpan(children: [for (final (n, p) in parts.indexed) ...[if (n > 0) const TextSpan(text: '  ·  '), p]]),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: type(13, dim, line: 20, figures: true),
        ),
    ]);
  }
}
