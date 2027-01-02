import 'package:movietracker/formats.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/main_window/item_column.dart';
import 'package:movietracker/main_window/table_size.dart';
import 'package:movietracker/widgets/choice_menu.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// The tabs in their order (SPEC.md §3.2).
enum MediaTab {
  all(null, ItemSort.updated, [
    ItemColumn.year,
    ItemColumn.status,
    ItemColumn.progress,
    ItemColumn.rating,
    ItemColumn.updated,
  ]),
  watching(MediaStatus.watching, ItemSort.lastWatched, [
    ItemColumn.year,
    ItemColumn.progress,
    ItemColumn.lastWatched,
  ]),
  watchlist(MediaStatus.watchlist, ItemSort.statusChanged, [
    ItemColumn.year,
    ItemColumn.tags,
    ItemColumn.noted,
  ]),
  awaitingEpisodes(MediaStatus.awaitingEpisodes, ItemSort.releaseDate, [
    ItemColumn.year,
    ItemColumn.awaited,
    ItemColumn.releaseDate,
    ItemColumn.rating,
  ]),
  paused(MediaStatus.paused, ItemSort.statusChanged, [
    ItemColumn.year,
    ItemColumn.progress,
    ItemColumn.paused,
  ]),
  watched(MediaStatus.watched, ItemSort.lastWatched, [
    ItemColumn.year,
    ItemColumn.rating,
    ItemColumn.watchedOn,
  ]),
  dropped(MediaStatus.dropped, ItemSort.lastWatched, [
    ItemColumn.year,
    ItemColumn.progress,
    ItemColumn.rating,
    ItemColumn.lastWatched,
  ]);

  const MediaTab(this.status, this.sort, this._columns);

  /// Only media items with this status are in the tab. Null for all.
  final MediaStatus? status;

  /// The order as long as the user has not chosen another one.
  final ItemSort sort;

  final List<ItemColumn> _columns;

  bool contains(TaggedItem entry) =>
      status == null || entry.item.status == status;

  /// If the window is not wide, the year is next to the title, or below it in
  /// a narrow one, where all other values are as well.
  List<ItemColumn> columns(TableSize size) => size == TableSize.wide
      ? _columns
      : [
          for (final column in _columns)
            if (column != ItemColumn.year && column != ItemColumn.updated)
              column,
        ];

  String label(AppLocalizations texts) => switch (status) {
    null => texts.tabAll,
    final status => statusText(texts, status),
  };

  /// For windows that are not wide.
  String shortLabel(AppLocalizations texts) =>
      this == awaitingEpisodes ? texts.tabAwaitingShort : label(texts);

  /// What the tab is for, shown as long as it is empty.
  String explanation(AppLocalizations texts) => switch (this) {
    all => texts.tabAllEmpty,
    watching => texts.tabWatchingEmpty,
    watchlist => texts.tabWatchlistEmpty,
    awaitingEpisodes => texts.tabAwaitingEmpty,
    paused => texts.tabPausedEmpty,
    watched => texts.tabWatchedEmpty,
    dropped => texts.tabDroppedEmpty,
  };
}

/// All statuses for a media item of this [type], in the order of the tabs.
List<Choice<MediaStatus>> statusChoices(
  AppLocalizations texts,
  MediaType type,
) => [
  for (final MediaTab(:status) in MediaTab.values)
    if (status != null && status.isAllowedFor(type))
      (value: status, label: statusText(texts, status), detail: null),
];
