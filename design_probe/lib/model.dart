import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';

/// Fixed day of the invented data, so every picture shows the same words.
const today = '2026-12-26';

const statusLabels = {
  'watching': 'Schaue ich',
  'watchlist': 'Merkliste',
  'awaiting': 'Wartet auf Folgen',
  'paused': 'Pausiert',
  'watched': 'Gesehen',
  'dropped': 'Abgebrochen',
};

/// Order of the tabs. "dates" is the view for release dates, which is not part of the probe.
const tabIds = ['all', 'watching', 'watchlist', 'dates', 'awaiting', 'paused', 'watched', 'dropped'];
String tabLabel(String id, {bool short = false}) => switch (id) {
      'all' => 'Alle',
      'dates' => 'Demnächst',
      'awaiting' when short => 'Wartet',
      _ => statusLabels[id]!,
    };

class Item {
  Item.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        series = j['type'] == 'series',
        status = j['status'] as String,
        title = j['title'] as String,
        season = j['se'] as int?,
        episode = j['ep'] as int?,
        position = j['pos'] as int?,
        rating = j['rating'] as int?,
        favourite = j['fav'] as bool,
        release = (j['rel'] as Map<String, dynamic>?)?['d'] as String?,
        views = (j['views'] as List<dynamic>).cast<String?>(),
        tags = (j['tags'] as List<dynamic>).cast<String>(),
        notes = j['notes'] as String,
        misc = j['misc'] as String,
        year = j['year'] as int?,
        link = j['link'] as String,
        seen = j['seen'] as String?,
        changed = j['changed'] as String,
        since = j['changed'] as String;

  Item._copy(Item o, {int? episode, int? season, this.position, String? status, bool? favourite, String? seen, String? changed, String? since})
      : id = o.id,
        series = o.series,
        status = status ?? o.status,
        title = o.title,
        season = season ?? o.season,
        episode = episode ?? o.episode,
        rating = o.rating,
        favourite = favourite ?? o.favourite,
        release = o.release,
        views = o.views,
        tags = o.tags,
        notes = o.notes,
        misc = o.misc,
        year = o.year,
        link = o.link,
        seen = seen ?? o.seen,
        changed = changed ?? o.changed,
        since = since ?? o.since;

  final String id, status, title, notes, misc, link, changed, since;
  final bool series, favourite;
  final int? season, episode, position, rating, year;
  final String? release, seen;
  final List<String?> views;
  final List<String> tags;

  Item step({int? season, required int episode}) => Item._copy(this, season: season, episode: episode, seen: today, changed: today);
  Item to(String status) => Item._copy(this, status: status, position: status == 'watched' ? null : position, seen: today, changed: today, since: today);
  Item toggleFavourite() => Item._copy(this, position: position, favourite: !favourite, changed: today);

  bool get canStep => series && season != null && const ['watching', 'paused', 'awaiting'].contains(status);
  bool get editable => status == 'watching' || status == 'paused';
  bool get _waits => status == 'watchlist' || status == 'awaiting';
  bool get isNew => _waits && release != null && _out(release!);
  bool get isSoon => _waits && release != null && !_out(release!);
  String get host => Uri.parse(link).host;
}

/* ---------- words and numbers ---------- */
String two(int n) => n.toString().padLeft(2, '0');
String fmtDate(String d) => d.split('-').reversed.join('.');
String fmtPosition(int p) => '${p ~/ 3600}:${two(p ~/ 60 % 60)}:${two(p % 60)}';
String fmtRating(int r) => '${r ~/ 10},${r % 10}';
int _days(String a, String b) => DateTime.parse('${b}T00:00Z').difference(DateTime.parse('${a}T00:00Z')).inDays;

String ago(String? d) {
  if (d == null) return '';
  final n = _days(d, today);
  return switch (n) { <= 0 => 'heute', 1 => 'gestern', < 14 => 'vor $n Tagen', < 60 => 'vor ${(n / 7).round()} Wochen', _ => 'vor ${(n / 30.4).round()} Monaten' };
}

const _months = ['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember'];
String _end(String d) => d.length == 7 ? '$d-31' : d; // only compared as text
bool _out(String d) => d.length == 7 ? _end(d).compareTo(today) < 0 && !today.startsWith(d) : d.compareTo(today) <= 0;
String fmtRelease(String d) => d.length == 7 ? '${_months[int.parse(d.substring(5)) - 1]} ${d.substring(0, 4)}' : fmtDate(d);

String releaseAway(String d) {
  if (d.length == 7) {
    final n = (int.parse(d.substring(0, 4)) - 2026) * 12 + int.parse(d.substring(5)) - 12;
    return switch (n) { < 0 => 'erschienen', 0 => 'diesen Monat', 1 => 'nächsten Monat', _ => 'in $n Monaten' };
  }
  final n = _days(today, d);
  return switch (n) {
    -1 => 'seit gestern',
    < 0 => n > -14 ? 'seit ${-n} Tagen' : 'seit ${(-n / 7).round()} Wochen',
    0 => 'heute',
    1 => 'morgen',
    < 14 => 'in $n Tagen',
    < 60 => 'in ${(n / 7).round()} Wochen',
    _ => 'in ${(n / 30.4).round()} Monaten',
  };
}

/* ---------- sorting ---------- */
int _desc(String? a, String? b) => (b ?? '').compareTo(a ?? '');
String _fold(String s) => s.toLowerCase().replaceAll('ä', 'a').replaceAll('ö', 'o').replaceAll('ü', 'u').replaceAll('ß', 'ss');
final Map<String, (String, int Function(Item, Item))> sorts = {
  'seen': ('Zuletzt gesehen', (a, b) => _desc(a.seen, b.seen)),
  'since': ('Status seit', (a, b) => _desc(a.since, b.since)),
  'title': ('Titel', (a, b) => _fold(a.title).compareTo(_fold(b.title))),
  'year': ('Jahr', (a, b) => (b.year ?? 0) - (a.year ?? 0)),
  'rating': ('Note', (a, b) => (b.rating ?? -1) - (a.rating ?? -1)),
  'changed': ('Zuletzt geändert', (a, b) => _desc(a.changed, b.changed)),
  'rel': ('Termin', (a, b) => a.release != null && b.release != null ? _end(a.release!).compareTo(_end(b.release!)) : a.release != null ? -1 : b.release != null ? 1 : 0),
};
const _auto = {'all': 'changed', 'watching': 'seen', 'watchlist': 'since', 'dates': 'rel', 'awaiting': 'rel', 'paused': 'since', 'watched': 'seen', 'dropped': 'seen'};

class Notice {
  Notice(this.text, {this.undo = false, this.link = false});
  final String text;
  final bool undo, link;
}

class _TabMemory {
  String? selected;
  String sort = '';
  double scroll = 0;
}

enum WindowClass { wide, medium, narrow }

class AppState extends ChangeNotifier {
  AppState(this._sets);

  static Future<AppState> load() async => AppState.parse(await rootBundle.loadString('assets/data.json'));
  factory AppState.parse(String json) => AppState({
        for (final MapEntry(:key, :value) in (jsonDecode(json) as Map<String, dynamic>).entries)
          key: [for (final j in value as List<dynamic>) Item.fromJson(j as Map<String, dynamic>)],
      })
        ..useData('normal');

  final Map<String, List<Item>> _sets;
  List<Item> _items = const [];
  List<Item> get items => _items;

  String tab = 'watching', kind = 'all', tag = '', sort = '';
  bool favouritesOnly = false, soonOpen = false, open = false;
  String? selectedId, armedId;
  Notice? notice;
  int noticeNo = 0;
  final split = {WindowClass.wide: true, WindowClass.medium: false, WindowClass.narrow: false};

  final _memory = {for (final t in tabIds) t: _TabMemory()};
  final _undo = <(List<Item>, String?)>[];
  Timer? _noticeTimer, _armTimer;
  final _armedAt = Stopwatch();

  /// Set by the list, so leaving a tab can remember where it was.
  double Function() scrollPosition = () => 0;
  double get rememberedScroll => _memory[tab]!.scroll;

  Item? get selected => _items.where((i) => i.id == selectedId).firstOrNull;
  String get sortKey => sort.isEmpty ? _auto[tab]! : sort;
  List<String> get allTags => ({for (final i in _items) ...i.tags}.toList())..sort((a, b) => _fold(a).compareTo(_fold(b)));

  void useData(String name) {
    _items = [..._sets[name]!];
    tag = '';
    sort = '';
    open = false;
    notice = null;
    _undo.clear();
    for (final m in _memory.values) {
      m
        ..selected = null
        ..sort = ''
        ..scroll = 0;
    }
    _rank = null;
    selectedId = visible.firstOrNull?.id;
    notifyListeners();
  }

  /* ---------- what is shown ---------- */
  // The order stays put while entries change, otherwise "+1" would move rows under the pointer.
  (String, Map<String, int>)? _rank;
  Map<String, int> get _order {
    if (_rank case (final k, final r) when k == sortKey) return r;
    final compare = sorts[sortKey]!.$2;
    final l = [..._items]..sort((a, b) => switch (compare(a, b)) { 0 => _fold(a.title).compareTo(_fold(b.title)), final n => n });
    return (_rank = (sortKey, {for (final (n, i) in l.indexed) i.id: n})).$2;
  }

  bool _fits(Item i) => (kind == 'all' || (kind == 'series') == i.series) && (tag.isEmpty || i.tags.contains(tag)) && (!favouritesOnly || i.favourite);
  bool _inTab(Item i, String t) => switch (t) { 'all' => true, 'dates' => i.isSoon, _ => i.status == t };
  int count(String t) => _items.where((i) => _inTab(i, t) && _fits(i)).length;
  int get newCount => _items.where((i) => i.isNew && _fits(i)).length;

  /// Announced titles of the watchlist, kept in a section of their own.
  List<Item> get soon => tab != 'watchlist' ? const [] : (_items.where((i) => i.status == tab && i.isSoon && _fits(i)).toList()..sort(sorts['rel']!.$2));

  /// The rows of the table, without the folded section.
  List<Item> get listed {
    final order = _order;
    return _items.where((i) => _inTab(i, tab) && _fits(i) && !(tab == 'watchlist' && i.isSoon)).toList()..sort((a, b) => (order[a.id] ?? -1) - (order[b.id] ?? -1));
  }

  List<Item> get visible => tab == 'dates' ? const [] : [if (soonOpen) ...soon, ...listed];

  /* ---------- moving around ---------- */
  void _changed() => notifyListeners();
  void _first() => selectedId = visible.firstOrNull?.id;

  void showTab(String t) {
    disarm();
    if (t == tab) {
      _memory[t]!.scroll = 0;
      _first();
      return _changed();
    }
    _memory[tab]!
      ..selected = selectedId
      ..sort = sort
      ..scroll = scrollPosition();
    tab = t;
    final m = _memory[t]!;
    sort = m.sort;
    open = false;
    selectedId = visible.any((i) => i.id == m.selected) ? m.selected : visible.firstOrNull?.id;
    _changed();
  }

  List<String> get tabs => [for (final t in tabIds) if (t != 'awaiting' || kind != 'movie') t];
  void stepTab(int by) {
    final n = tabs.indexOf(tab) + by;
    if (n >= 0 && n < tabs.length) showTab(tabs[n]);
  }

  void showKind(String k) {
    disarm();
    kind = k;
    if (k == 'movie' && tab == 'awaiting') tab = 'watching';
    open = false;
    _first();
    _changed();
  }

  void showTag(String t) {
    tag = t;
    _first();
    _changed();
  }

  void toggleFavourites() {
    favouritesOnly = !favouritesOnly;
    _first();
    _changed();
  }

  void toggleSoon() {
    soonOpen = !soonOpen;
    _changed();
  }

  void sortBy(String key) {
    sort = sortKey == key ? '' : key;
    _first();
    _changed();
  }

  void toggleSplit(WindowClass w) {
    split[w] = !split[w]!;
    open = false;
    _changed();
  }

  void select(String id, {bool andOpen = false}) {
    if (id != armedId) disarm();
    selectedId = id;
    if (andOpen) open = true;
    _changed();
  }

  void move(int by) {
    final l = visible;
    if (l.isEmpty) return;
    final at = l.indexWhere((i) => i.id == selectedId);
    disarm();
    selectedId = l[(at < 0 ? 0 : at + by).clamp(0, l.length - 1)].id;
    _changed();
  }

  void close(WindowClass w) {
    disarm();
    open = false;
    split[w] = false;
    _changed();
  }

  /* ---------- changing entries ---------- */
  void _snapshot() => _undo.add((_items, selectedId));
  void _replace(Item next) {
    _snapshot();
    _items = [for (final i in _items) i.id == next.id ? next : i];
  }

  void say(String text, {bool undo = false, bool link = false}) {
    notice = Notice(text, undo: undo, link: link);
    noticeNo++;
    _noticeTimer?.cancel();
    _noticeTimer = Timer(const Duration(seconds: 6), () {
      notice = null;
      _changed();
    });
    _changed();
  }

  void nextEpisode(Item i) {
    disarm();
    selectedId = i.id;
    _replace(i.step(episode: i.episode! + 1));
    say('${i.title}: jetzt S${i.season} F${i.episode! + 1}', undo: true, link: i.link.isNotEmpty);
  }

  void nextSeason(Item i) {
    _replace(i.step(season: i.season! + 1, episode: 1));
    say('${i.title}: jetzt S${i.season! + 1} F1', undo: true, link: i.link.isNotEmpty);
  }

  void toggleFavourite(Item i) {
    _replace(i.toggleFavourite());
    say(i.favourite ? 'Kein Favorit mehr' : 'Als Favorit markiert', undo: true);
  }

  void nextStep(Item i) {
    disarm();
    final to = i.status == 'watching' ? 'watched' : 'watching';
    _keepPlace(i.id, () => _replace(i.to(to)));
    say('${i.title}: ${statusLabels[to]}', undo: true);
  }

  void setStatus(Item i, String to) {
    _keepPlace(i.id, () => _replace(i.to(to)));
    say('${i.title}: ${statusLabels[to]}', undo: true);
  }

  /// When an entry leaves the current tab, the selection moves to its neighbour instead of getting lost.
  void _keepPlace(String id, VoidCallback change) {
    final before = [for (final i in visible) i.id], at = before.indexOf(id);
    change();
    final now = {for (final i in visible) i.id};
    if (at < 0 || now.contains(id) || selectedId != id) return;
    selectedId = before.skip(at + 1).where(now.contains).firstOrNull ?? visible.lastOrNull?.id;
    open = false;
  }

  /* The question belongs to one entry and ends with everything else: another entry, another action, Esc, or after four seconds. */
  void disarm() {
    _armTimer?.cancel();
    armedId = null;
  }

  void askOrDelete(Item i) {
    if (armedId != i.id) {
      disarm();
      armedId = i.id;
      notice = null;
      _armedAt
        ..reset()
        ..start();
      _armTimer = Timer(const Duration(seconds: 4), () {
        armedId = null;
        _changed();
      });
      return _changed();
    }
    if (_armedAt.elapsedMilliseconds < 350) return; // a double click must not delete
    disarm();
    _keepPlace(i.id, () {
      _snapshot();
      _items = [for (final x in _items) if (x.id != i.id) x];
    });
    say('„${i.title}“ gelöscht', undo: true);
  }

  void undo() {
    disarm();
    if (_undo.isEmpty) return say('Nichts zum Rückgängigmachen.');
    final (items, selected) = _undo.removeLast();
    _items = items;
    selectedId = selected;
    say('Rückgängig gemacht');
  }

  /// Esc closes one thing at a time.
  void escape() {
    if (armedId != null) {
      disarm();
    } else if (open) {
      open = false;
    } else if (notice != null) {
      notice = null;
    }
    _changed();
  }

  void notBuilt(String what) => say('$what gehört nicht zu dieser Probe.');

  @override
  void dispose() {
    _noticeTimer?.cancel();
    _armTimer?.cancel();
    super.dispose();
  }
}
