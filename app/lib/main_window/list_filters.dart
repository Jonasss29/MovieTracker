import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/main_window/media_tab.dart';
import 'package:movietracker/main_window/table_size.dart';
import 'package:movietracker/widgets/buttons.dart';
import 'package:movietracker/widgets/choice_button.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// Limits the whole window to a tag and to favorites (SPEC.md §3.1).
class ListFilters extends StatelessWidget {
  const ListFilters({
    required this.size,
    required this.filter,
    required this.tags,
    required this.onFilter,
    super.key,
  });

  final TableSize size;
  final ItemFilter filter;

  /// All tags to choose from. Only asked when the menu opens.
  final List<Tag> Function() tags;
  final ValueChanged<ItemFilter> onFilter;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final isNarrow = size == TableSize.narrow;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Flexible(
          // A menu returns null when it is closed, so all tags need a value.
          child: ChoiceButton<({Tag? tag})>(
            name: texts.filterByTag,
            label: filter.tag?.name ?? texts.allTags,
            selected: (tag: filter.tag),
            choices: () => [
              (value: (tag: null), label: texts.allTags, detail: null),
              for (final tag in tags())
                (
                  // The same object, so that the menu finds the chosen one.
                  value: (tag: tag.id == filter.tag?.id ? filter.tag : tag),
                  label: tag.name,
                  detail: null,
                ),
            ],
            onSelected: (choice) =>
                onFilter(filter.copyWith(tag: () => choice.tag)),
            isActive: filter.tag != null,
            height: isNarrow ? 40 : 34,
            maxWidth: size == TableSize.wide ? 180 : 130,
          ),
        ),
        GlyphButton(
          Glyph.star,
          label: texts.onlyFavorites,
          size: isNarrow ? 40 : 32,
          isOn: filter.onlyFavorites,
          colorOn: DesignTokens.of(context).favorite,
          onPressed: () =>
              onFilter(filter.copyWith(onlyFavorites: !filter.onlyFavorites)),
        ),
      ],
    );
  }
}

/// Chooses the order of the list where there are no columns (SPEC.md §3.3).
class SortChoice extends StatelessWidget {
  const SortChoice({
    required this.tab,
    required this.sort,
    required this.onSort,
    super.key,
  });

  final MediaTab tab;
  final ItemSort sort;
  final ValueChanged<ItemSort> onSort;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return ChoiceButton(
      name: texts.sortBy,
      label: _label(texts, sort),
      selected: sort,
      choices: () => [
        for (final sort in ItemSort.values)
          (value: sort, label: _label(texts, sort), detail: null),
      ],
      onSelected: onSort,
      height: 40,
    );
  }

  String _label(AppLocalizations texts, ItemSort sort) => switch (sort) {
    ItemSort.title => texts.columnTitle,
    ItemSort.year => texts.columnYear,
    ItemSort.rating => texts.columnRating,
    ItemSort.lastWatched => texts.sortLastWatched,
    ItemSort.updated => texts.sortUpdated,
    ItemSort.statusChanged =>
      tab == MediaTab.watchlist ? texts.sortNoted : texts.sortStatusChanged,
    ItemSort.releaseDate => texts.columnReleaseDate,
  };
}

/// Names everything that hides entries at the moment (SPEC.md §3.6).
String activeFilters(AppLocalizations texts, ItemFilter filter) => [
  ?switch (filter.type) {
    null => null,
    MediaType.movie => texts.movies,
    MediaType.series => texts.seriesPlural,
  },
  if (filter.tag case final tag?) texts.tagNamed(tag.name),
  if (filter.onlyFavorites) texts.onlyFavorites,
].join(', ');
