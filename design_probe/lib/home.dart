import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'design.dart';
import 'icons.dart';
import 'model.dart';
import 'sheet.dart';
import 'table.dart';
import 'widgets.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key, required this.app, this.scroll});
  final AppState app;
  final ScrollController? scroll;

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  late final _scroll = widget.scroll ?? ScrollController();
  final _root = FocusNode(debugLabel: 'app', skipTraversal: true), _list = FocusNode(debugLabel: 'list');
  late String _tab = app.tab;
  WindowClass _window = WindowClass.wide;
  double _wheel = 0;
  Duration _wheelAt = Duration.zero;

  AppState get app => widget.app;

  @override
  void initState() {
    super.initState();
    app
      ..addListener(_changed)
      ..scrollPosition = () => _scroll.hasClients ? _scroll.offset : 0;
  }

  @override
  void dispose() {
    app.removeListener(_changed);
    if (widget.scroll == null) _scroll.dispose();
    _root.dispose();
    _list.dispose();
    super.dispose();
  }

  void _changed() {
    final other = app.tab != _tab;
    _tab = app.tab;
    setState(() {});
    if (other || app.rememberedScroll == 0 && app.sort.isEmpty && app.selectedId == app.visible.firstOrNull?.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients && other) _scroll.jumpTo(app.rememberedScroll.clamp(0, _scroll.position.maxScrollExtent));
      });
    }
  }

  /// Keeps the chosen row in view while the arrow keys move through the list.
  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        final rows = app.visible, n = rows.indexWhere((i) => i.id == app.selectedId), p = _scroll.position;
        if (n < 0) return;
        final extent = (p.maxScrollExtent + p.viewportDimension - 12) / rows.length;
        if (p.maxScrollExtent == 0) return;
        final top = n * extent, bottom = top + extent;
        if (top < p.pixels) _scroll.jumpTo(top.clamp(0, p.maxScrollExtent));
        if (bottom > p.pixels + p.viewportDimension) _scroll.jumpTo((bottom - p.viewportDimension).clamp(0, p.maxScrollExtent));
      });

  void _open(Item i) => app.select(i.id, andOpen: !(app.split[_window]! && _window != WindowClass.narrow));

  KeyEventResult _key(FocusNode node, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final k = e.logicalKey, keys = HardwareKeyboard.instance, ctrl = keys.isControlPressed, alt = keys.isAltPressed, i = app.selected;
    final repeat = e is KeyRepeatEvent;
    VoidCallback? act;
    if (ctrl) {
      act = switch (k) {
        LogicalKeyboardKey.digit1 => () => app.showKind('all'),
        LogicalKeyboardKey.digit2 => () => app.showKind('movie'),
        LogicalKeyboardKey.digit3 => () => app.showKind('series'),
        LogicalKeyboardKey.keyZ => app.undo,
        LogicalKeyboardKey.keyK => () => app.notBuilt('Die Suche'),
        LogicalKeyboardKey.keyN => () => app.notBuilt('Das Fenster „Neuer Titel“'),
        LogicalKeyboardKey.keyC when i != null => () => app.say(i.link.isEmpty ? 'Kein Link gespeichert.' : 'Link kopiert (hier nur simuliert).'),
        LogicalKeyboardKey.enter when i != null && !repeat => () => app.nextStep(i),
        _ => null,
      };
    } else if (alt) {
      if (k == LogicalKeyboardKey.arrowUp && i != null && i.canStep) act = () => app.nextEpisode(i);
    } else {
      act = switch (k) {
        LogicalKeyboardKey.arrowDown => () => _step(1),
        LogicalKeyboardKey.arrowUp => () => _step(-1),
        LogicalKeyboardKey.arrowRight => () => app.stepTab(1),
        LogicalKeyboardKey.arrowLeft => () => app.stepTab(-1),
        LogicalKeyboardKey.escape => app.escape,
        LogicalKeyboardKey.delete when i != null && !repeat => () => app.askOrDelete(i), // holding the key down is no answer
        LogicalKeyboardKey.enter when i != null && (_list.hasPrimaryFocus || _root.hasPrimaryFocus) => () => _open(i),
        _ => null,
      };
    }
    if (act == null) return KeyEventResult.ignored;
    act();
    return KeyEventResult.handled;
  }

  void _step(int by) {
    // The buttons of the old row vanish from the tab order, so the focus goes back to the list.
    if (_list.hasFocus && !_list.hasPrimaryFocus) _list.requestFocus();
    app.move(by);
    _reveal();
  }

  void _wheelOverTabs(PointerSignalEvent e) {
    if (e is! PointerScrollEvent || e.timeStamp - _wheelAt < const Duration(milliseconds: 110)) return;
    _wheel += e.scrollDelta.dy + e.scrollDelta.dx;
    if (_wheel.abs() < 50) return;
    app.stepTab(_wheel.sign.toInt());
    _wheel = 0;
    _wheelAt = e.timeStamp;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final d = Design.of(context), k = textScale(context), em = box.maxWidth / k;
        // Thresholds of the draft, measured in text widths: with text at 200 % a wide window is laid out like a medium one.
        _window = em >= 998 ? WindowClass.wide : em >= 638 ? WindowClass.medium : WindowClass.narrow;
        final narrow = _window == WindowClass.narrow, split = !narrow && app.split[_window]!;
        final tableEm = em - (split ? 412 : 0);
        final size = tableEm >= 898 ? TableSize.wide : tableEm >= 598 ? TableSize.medium : TableSize.narrow;
        final current = app.selected, showSheet = app.open && current != null && !split;
        final asks = app.armedId != null && !split && !showSheet;

        final list = app.tab == 'dates'
            ? const _Empty('„Demnächst“ gehört nicht zur Probe', 'Hier stehen später die Erscheinungstermine.')
            : app.items.isEmpty
                ? _Empty('Noch keine Einträge', 'Merke dir den ersten Film oder die erste Serie. Ein Titel genügt, alles andere kannst du später ergänzen.', action: PillButton('Ersten Titel merken', icon: 'plus', primary: true, onTap: () => app.notBuilt('Das Fenster „Neuer Titel“')))
                : app.visible.isEmpty && app.soon.isEmpty
                    ? const _Empty('Hier ist nichts', 'Kein Eintrag passt zu diesem Filter.')
                    : ItemTable(app: app, size: size, onOpen: _open, scroll: _scroll, focus: _list);

        return Focus(
          focusNode: _root,
          autofocus: true,
          onKeyEvent: _key,
          child: Stack(children: [
            // Under the full page of the narrow window nothing may be reached, neither with Tab nor by a screen reader.
            ExcludeSemantics(excluding: narrow && showSheet, child: ExcludeFocus(excluding: narrow && showSheet, child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                child: FocusTraversalGroup(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  // Groups keep the Tab key inside one area until it is done. Otherwise it follows the position on the screen
                  // and jumps between list and entry, or circles in the tabs, which move while it passes.
                  FocusTraversalGroup(child: _TopBar(app: app, size: size, window: _window)),
                  FocusTraversalGroup(child: Listener(onPointerSignal: _wheelOverTabs, child: _Tabs(app: app, size: size))),
                  const SizedBox(height: 8),
                  if (size == TableSize.narrow) _SubBar(app: app, window: _window),
                  Expanded(
                    child: Stack(fit: StackFit.expand, children: [
                      FocusTraversalGroup(child: _Swipe(enabled: narrow, onSwipe: app.stepTab, child: list)),
                      if (!narrow)
                        Positioned(
                          top: 0,
                          right: 12,
                          bottom: 12,
                          width: 400 * k,
                          child: _SlideIn(
                            show: showSheet,
                            child: () => Container(
                              clipBehavior: Clip.antiAlias,
                              decoration: BoxDecoration(color: d.glass, borderRadius: BorderRadius.circular(d.sheetRadius), boxShadow: const [BoxShadow(color: Color(0x77000000), blurRadius: 34, offset: Offset(-14, 0))]),
                              child: EntrySheet(app: app, item: current, kind: SheetKind.floating, onClose: app.escape),
                            ),
                          ),
                        ),
                    ]),
                  ),
                ])),
              ),
              if (split)
                Container(
                  width: 400 * k,
                  margin: const EdgeInsets.only(right: 12, bottom: 12),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(color: d.sheet, borderRadius: BorderRadius.circular(d.sheetRadius)),
                  child: EntrySheet(app: app, item: current, kind: SheetKind.pinned, onClose: () => app.close(_window)),
                ),
            ]))),
            if (narrow && showSheet) Positioned.fill(child: ColoredBox(color: d.ground, child: EntrySheet(app: app, item: current, kind: SheetKind.full, onClose: app.escape))),
            Positioned(
              left: 12,
              right: 12,
              bottom: 18,
              child: Center(
                heightFactor: 1,
                child: asks
                    ? NoticeBar(key: const ValueKey('ask'), text: '„${current?.title}“ löschen?', actions: [('Löschen', 'Entf', () => app.askOrDelete(current!))])
                    : app.notice == null
                        ? null
                        : NoticeBar(key: ValueKey(app.noticeNo), text: app.notice!.text, actions: [
                            if (app.notice!.link) ('Neuen Link einfügen', 'Strg V', () => app.notBuilt('Das Einfügen eines Links')),
                            if (app.notice!.undo) ('Rückgängig', 'Strg Z', app.undo),
                          ]),
              ),
            ),
          ]),
        );
      });
}

/* ---------- top ---------- */
class _TopBar extends StatelessWidget {
  const _TopBar({required this.app, required this.size, required this.window});
  final AppState app;
  final TableSize size;
  final WindowClass window;

  @override
  Widget build(BuildContext context) {
    final slim = size == TableSize.narrow, wide = size == TableSize.wide, k = textScale(context);
    void create() => app.notBuilt('Das Fenster „Neuer Titel“');
    final search = _SearchField(app: app, keys: wide, pad: size == TableSize.medium ? 12 : 16);
    final create_ = PillButton(slim ? '' : 'Neu', icon: 'plus', label: 'Neuer Titel', primary: true, height: 38, pad: 20, tooltip: 'Titel merken (Strg+N)', onTap: create);
    final more = Builder(
        builder: (context) => IconTap('more', label: 'Mehr', onTap: () async {
              final v = await showChoices(context, const [('Sperren', 'Sperren'), ('Die Einstellungen', 'Einstellungen')], null);
              if (v != null) app.notBuilt(v == 'Sperren' ? 'Das Sperren' : v);
            }));
    if (slim) {
      return Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(14, 12, 14, 10), child: Row(children: [Expanded(child: search), const SizedBox(width: 8), create_, const SizedBox(width: 4), more])),
        Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 10), child: _KindSwitch(app: app, stretch: true)),
      ]);
    }
    final tools = Row(mainAxisSize: MainAxisSize.min, children: [
      _TagDrop(app: app, width: (wide ? 130 : 104) * k),
      const SizedBox(width: 8),
      _FavouriteFilter(app: app),
      const SizedBox(width: 8),
      _SplitSwitch(app: app, window: window),
      const SizedBox(width: 8),
      create_,
      const SizedBox(width: 4),
      more,
    ]);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Row(spacing: wide ? 14 : 8, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        // The search has a fixed width as long as there is room, so the switch next to it never moves.
        Flexible(
          child: Row(mainAxisSize: MainAxisSize.min, spacing: wide ? 14 : 8, children: [
            Flexible(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: (wide ? 370 : 420) * k), child: search)),
            _KindSwitch(app: app, pad: wide ? 15 : 10),
          ]),
        ),
        tools,
      ]),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.app, required this.keys, required this.pad});
  final AppState app;
  final bool keys;
  final double pad;

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context);
    return Tap(
      onTap: () => app.notBuilt('Die Suche'),
      label: 'Suchen oder merken',
      shrink: false,
      builder: (context, hover) => Container(
        height: grow(context, 38),
        padding: EdgeInsets.only(left: pad + 1, right: 9),
        decoration: BoxDecoration(color: hover ? d.raisedHover : d.raised, borderRadius: BorderRadius.circular(99)),
        child: Row(spacing: pad == 12 ? 7 : 8, children: [
          Glyph('search', color: d.dim),
          Expanded(child: Text('Suchen oder merken', maxLines: 1, overflow: TextOverflow.ellipsis, style: type(14.5, d.placeholder))),
          if (keys) const KeyCap('Strg K'),
        ]),
      ),
    );
  }
}

class _KindSwitch extends StatelessWidget {
  const _KindSwitch({required this.app, this.stretch = false, this.pad = 15});
  final AppState app;
  final bool stretch;
  final double pad;

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context);
    Widget part(String id, String label, String? icon) {
      final on = app.kind == id;
      return Tap(
        onTap: () => app.showKind(id),
        label: label,
        on: on,
        shrink: false,
        ringInset: 0,
        builder: (context, hover) => AnimatedContainer(
          duration: motion(context),
          height: grow(context, stretch ? 38 : 30),
          padding: EdgeInsets.symmetric(horizontal: stretch ? 4 : pad),
          decoration: BoxDecoration(color: on ? d.segmentOn : d.segmentOn.withValues(alpha: 0), borderRadius: BorderRadius.circular(99)),
          child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, spacing: 7, children: [
            if (icon != null) Glyph(icon, size: 16, color: on || hover ? d.text : d.dim),
            Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: type(14.5, on ? const Color(0xFFFFFFFF) : hover ? d.text : d.dim, weight: on ? 600 : 400))),
          ]),
        ),
      );
    }

    final parts = [part('all', 'Beides', null), part('movie', 'Filme', 'movie'), part('series', 'Serien', 'series')];
    return Semantics(
      role: SemanticsRole.none,
      label: 'Filme oder Serien',
      explicitChildNodes: true,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: d.raised, borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: stretch ? MainAxisSize.max : MainAxisSize.min, spacing: 2, children: stretch ? [for (final p in parts) Expanded(child: p)] : parts),
      ),
    );
  }
}

class _TagDrop extends StatelessWidget {
  const _TagDrop({required this.app, required this.width, this.height = 34});
  final AppState app;
  final double width, height;
  @override
  Widget build(BuildContext context) => Drop(name: 'Tag filtern', value: app.tag, width: width, height: height, options: [('', 'Alle Tags'), for (final t in app.allTags) (t, t)], onPick: app.showTag);
}

class _FavouriteFilter extends StatelessWidget {
  const _FavouriteFilter({required this.app, this.height = 32});
  final AppState app;
  final double height;
  @override
  Widget build(BuildContext context) {
    final d = Design.of(context), on = app.favouritesOnly;
    return IconTap('star', label: 'Nur Favoriten', on: on, fill: on, color: on ? d.text : null, height: height, onTap: app.toggleFavourites);
  }
}

class _SplitSwitch extends StatelessWidget {
  const _SplitSwitch({required this.app, required this.window});
  final AppState app;
  final WindowClass window;
  @override
  Widget build(BuildContext context) {
    final d = Design.of(context), on = app.split[window]!;
    return IconTap('split', label: 'Fenster teilen', on: on, color: on ? d.text : null, background: on ? d.selected : null, onTap: () => app.toggleSplit(window));
  }
}

class _SubBar extends StatelessWidget {
  const _SubBar({required this.app, required this.window});
  final AppState app;
  final WindowClass window;
  @override
  Widget build(BuildContext context) {
    final k = textScale(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      child: LayoutBuilder(
        builder: (context, box) => Row(spacing: 6, children: [
          _TagDrop(app: app, width: math.min(130 * k, box.maxWidth * .36), height: 40),
          _FavouriteFilter(app: app, height: 40),
          if (window != WindowClass.narrow) _SplitSwitch(app: app, window: window),
          const Spacer(),
          Drop(
            name: 'Sortieren',
            value: app.sortKey,
            width: math.min(150 * k, box.maxWidth * .42),
            height: 40,
            options: [for (final MapEntry(:key, :value) in sorts.entries) (key, key == 'since' && app.tab == 'watchlist' ? 'Zuletzt gemerkt' : value.$1)],
            onPick: (v) {
              if (v != app.sortKey) app.sortBy(v);
            },
          ),
        ]),
      ),
    );
  }
}

/* ---------- tabs ---------- */
class _Tabs extends StatefulWidget {
  const _Tabs({required this.app, required this.size});
  final AppState app;
  final TableSize size;
  @override
  State<_Tabs> createState() => _TabsState();
}

class _TabsState extends State<_Tabs> {
  final _scroll = ScrollController(), _current = GlobalKey();
  String? _shown;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Brings the active tab into view after it changed.
  void _reveal() {
    if (_shown == widget.app.tab) return;
    _shown = widget.app.tab;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _current.currentContext;
      if (c != null && c.mounted) Scrollable.ensureVisible(c, alignment: .4, duration: motion(c));
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context), app = widget.app, medium = widget.size == TableSize.medium, narrow = widget.size == TableSize.narrow;
    _reveal();
    final font = medium ? 13.4 : 14.5, height = grow(context, narrow ? 42 : 38);
    Widget tab(String id) {
      final on = app.tab == id, fresh = id == 'dates' ? app.newCount : 0;
      return Tap(
        key: on ? _current : null,
        onTap: () => app.showTab(id),
        label: '${tabLabel(id)}, ${app.count(id)}${fresh > 0 ? ', $fresh neu' : ''}',
        on: on,
        ringInset: 1,
        builder: (context, hover) => AnimatedContainer(
          duration: motion(context),
          height: height,
          padding: EdgeInsets.symmetric(horizontal: medium ? 6.4 : 15),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: on ? d.tabOn : d.tabOn.withValues(alpha: 0), borderRadius: BorderRadius.circular(99)),
          child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
            Text.rich(
                TextSpan(children: [
                  TextSpan(text: '${tabLabel(id, short: widget.size != TableSize.wide)} '),
                  TextSpan(text: '${app.count(id)}', style: type(12, on ? d.tabOnCount : d.dim, weight: on ? 600 : 400, figures: true)),
                ]),
                maxLines: 1,
                style: type(font, on || hover ? d.text : d.dim, weight: on ? 600 : 400)),
            if (fresh > 0) NewPill('$fresh neu'),
          ]),
        ),
      );
    }

    final row = SingleChildScrollView(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      physics: narrow ? null : const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.only(left: medium ? 8 : 14, right: narrow ? 64 : 0),
      child: Row(spacing: 4, children: [for (final id in app.tabs) tab(id)]),
    );
    if (!narrow) return SizedBox(height: height, child: row);
    return SizedBox(
      height: height,
      child: Stack(children: [
        FocusTraversalGroup(child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => LinearGradient(colors: const [Color(0xFF000000), Color(0x00000000)], stops: [1 - 92 / r.width, 1 - 52 / r.width]).createShader(r),
          child: row,
        )),
        Positioned(
          right: 8,
          top: 0,
          bottom: 0,
          child: Center(
            child: Builder(
              builder: (context) => Stack(clipBehavior: Clip.none, children: [
                IconTap('down', label: 'Alle Tabs', color: d.text, width: 40, height: 40, onTap: () async {
                  final v = await showChoices(context, [for (final t in app.tabs) (t, '${tabLabel(t)}  ${app.count(t)}')], app.tab);
                  if (v != null) app.showTab(v);
                }),
                if (app.newCount > 0) Positioned(right: 7, top: 7, child: Container(width: 9, height: 9, decoration: BoxDecoration(color: d.news, shape: BoxShape.circle, border: Border.all(color: d.ground, width: 1)))),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/* ---------- parts ---------- */
class _Empty extends StatelessWidget {
  const _Empty(this.title, this.text, {this.action});
  final String title, text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
      child: Column(spacing: 10, children: [
        Text(title, textAlign: TextAlign.center, style: type(17, d.text, weight: 600, line: 24)),
        ConstrainedBox(constraints: BoxConstraints(maxWidth: 394 * textScale(context)), child: Text(text, textAlign: TextAlign.center, style: type(14.5, d.dim, line: 21))),
        ?action,
      ]),
    );
  }
}

/// Swiping sideways changes the tab in the narrow window, with a finger as well as with the mouse.
class _Swipe extends StatelessWidget {
  const _Swipe({required this.enabled, required this.onSwipe, required this.child});
  final bool enabled;
  final ValueChanged<int> onSwipe;
  final Widget child;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onHorizontalDragEnd: enabled ? (e) => (e.primaryVelocity ?? 0).abs() > 200 ? onSwipe(-e.primaryVelocity!.sign.toInt()) : null : null,
        child: child,
      );
}

/// The entry over the list in the medium window.
class _SlideIn extends StatelessWidget {
  const _SlideIn({required this.show, required this.child});
  final bool show;
  final Widget Function() child;
  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: motion(context, 200),
        reverseDuration: Duration.zero,
        switchInCurve: Curves.easeOutCubic,
        layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [?current]),
        transitionBuilder: (child, a) => SlideTransition(position: Tween(begin: const Offset(.12, 0), end: Offset.zero).animate(a), child: FadeTransition(opacity: a, child: child)),
        child: show ? KeyedSubtree(key: const ValueKey(true), child: child()) : const SizedBox(key: ValueKey(false)),
      );
}

class NoticeBar extends StatelessWidget {
  const NoticeBar({super.key, required this.text, required this.actions});
  final String text;
  final List<(String, String, VoidCallback)> actions;

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context);
    final bar = Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(color: d.toast, border: Border.all(color: d.toastLine), borderRadius: BorderRadius.circular(d.toastRadius), boxShadow: const [BoxShadow(color: Color(0xBB000000), blurRadius: 44, offset: Offset(0, 16))]),
        child: LayoutBuilder(
          builder: (context, box) => Wrap(spacing: 16, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, alignment: WrapAlignment.end, children: [
            Text(text, maxLines: 3, overflow: TextOverflow.ellipsis, style: type(14.5, d.text, figures: true)),
            for (final (label, keys, act) in actions)
              Tap(
                onTap: act,
                label: label,
                radius: 6,
                shrink: false,
                builder: (context, hover) => Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
                  Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: type(14.5, d.accent, weight: 600).copyWith(decoration: hover ? TextDecoration.underline : null, decorationColor: d.accent))),
                  KeyCap(keys, line: d.miniLine),
                ]),
              ),
          ]),
        ),
      ),
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: motion(context),
      curve: Curves.easeOut,
      builder: (context, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 10 * (1 - v)), child: child)),
      child: bar,
    );
  }
}
