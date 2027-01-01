import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/formats.dart';
import 'package:movietracker/item_sheet/item_values.dart';
import 'package:movietracker/item_sheet/progress_box.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/widgets/buttons.dart';
import 'package:movietracker/widgets/focus_ring.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// Where the entry is.
enum SheetPlace {
  /// Next to the list, and always there.
  beside,

  /// Above the right part of the list, until the user closes it.
  above,

  /// Instead of the list, in a narrow window.
  full,
}

/// One entry with everything that is known about it. Reads like a page
/// (SPEC.md §4.1).
class ItemSheet extends StatefulWidget {
  const ItemSheet(
    this.entry, {
    required this.place,
    required this.today,
    required this.focus,
    required this.onClose,
    required this.onCopyLink,
    required this.onPasteLink,
    super.key,
  });

  /// Between the sheet and the edges of the window.
  static const margin = 12.0;

  /// Unless it fills the window.
  static double widthOf(BuildContext context) => 400 * textScaleOf(context);

  /// Null if none is selected.
  final TaggedItem? entry;
  final SheetPlace place;
  final Day today;

  /// The one of the sheet as a whole, where the keyboard arrives first.
  final FocusNode focus;
  final VoidCallback onClose;
  final VoidCallback onCopyLink;
  final VoidCallback onPasteLink;

  @override
  State<ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<ItemSheet> {
  static const _margin = 20.0;

  final _scroll = ScrollController();

  bool get _isFull => widget.place == SheetPlace.full;

  @override
  void didUpdateWidget(ItemSheet old) {
    super.didUpdateWidget(old);
    final isAnother = widget.entry?.item.id != old.entry?.item.id;
    if (isAnother && _scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Everywhere else, these keys go through the list.
  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent || !_scroll.hasClients) {
      return KeyEventResult.ignored;
    }
    final direction = switch (event.logicalKey) {
      LogicalKeyboardKey.pageUp => -1,
      LogicalKeyboardKey.pageDown => 1,
      _ => 0,
    };
    if (direction == 0) return KeyEventResult.ignored;
    final ScrollPosition(
      :pixels,
      :viewportDimension,
      :minScrollExtent,
      :maxScrollExtent,
    ) = _scroll.position;
    _scroll.jumpTo(
      (pixels + direction * viewportDimension * 0.9).clamp(
        minScrollExtent,
        maxScrollExtent,
      ),
    );
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    final texts = AppLocalizations.of(context);
    final radius = _isFull ? 0.0 : tokens.sheetRadius;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      scopesRoute: _isFull,
      namesRoute: _isFull,
      label: texts.entry,
      // Nothing gets through to what is below.
      child: Listener(
        behavior: HitTestBehavior.opaque,
        child: FocusTraversalGroup(
          child: Focus(
            focusNode: widget.focus,
            skipTraversal: true,
            onKeyEvent: _onKey,
            child: ListenableBuilder(
              listenable: widget.focus,
              builder: (context, child) => CustomPaint(
                // If there is nothing else, it does not have to be marked.
                foregroundPainter: widget.focus.hasPrimaryFocus && !_isFull
                    ? FocusRing(tokens.accent, radius, -1)
                    : null,
                child: child,
              ),
              child: Material(
                color: switch (widget.place) {
                  SheetPlace.beside => tokens.sheet,
                  // Not even a little of the list shines through its texts.
                  SheetPlace.above => tokens.glass.withValues(alpha: 1),
                  SheetPlace.full => tokens.ground,
                },
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(radius),
                  side: widget.place == SheetPlace.above
                      ? BorderSide(color: tokens.popupLine)
                      : BorderSide.none,
                ),
                child: switch (widget.entry) {
                  null => Center(
                    child: Text(
                      texts.noEntrySelected,
                      textAlign: TextAlign.center,
                      style: tokens.body.copyWith(color: tokens.selectedDim),
                    ),
                  ),
                  final entry => _page(context, entry),
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _page(BuildContext context, TaggedItem entry) {
    final texts = AppLocalizations.of(context);
    final tokens = DesignTokens.of(context);
    final item = entry.item;
    Widget inset(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: _margin),
      child: child,
    );
    return SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.only(top: 16, bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 15,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 7,
            children: [
              Padding(
                // The symbol is in line with everything else, not the edge of
                // its button.
                padding: _isFull
                    ? const EdgeInsets.only(left: 9, right: _margin)
                    : const EdgeInsets.only(left: _margin, right: 13),
                child: _topLine(texts, tokens, item),
              ),
              inset(
                Semantics(
                  header: true,
                  child: Text(
                    item.title,
                    style: tokens.titleOf(item.title.characters.length),
                  ),
                ),
              ),
            ],
          ),
          inset(
            ProgressBox(
              item,
              isNarrow: _isFull,
              color: widget.place == SheetPlace.above
                  ? tokens.raised
                  : tokens.surface,
              onCopyLink: widget.onCopyLink,
              onPasteLink: widget.onPasteLink,
            ),
          ),
          inset(ItemValues(entry, today: widget.today, isNarrow: _isFull)),
          inset(
            Text(
              texts.statusSince(
                statusText(texts, item.status),
                formatDay(texts, Day.of(item.statusChangedAt)),
              ),
              style: tokens.small.copyWith(color: tokens.selectedDim),
            ),
          ),
        ],
      ),
    );
  }

  Widget _topLine(AppLocalizations texts, DesignTokens tokens, MediaItem item) {
    final style = tokens.small.copyWith(color: tokens.selectedDim);
    final close = GlyphButton(
      _isFull ? Glyph.back : Glyph.close,
      label: switch (widget.place) {
        SheetPlace.beside => texts.unsplitWindow,
        SheetPlace.above => texts.closeEntry,
        SheetPlace.full => texts.backToList,
      },
      size: _isFull ? 40 : 32,
      onPressed: widget.onClose,
    );
    return Row(
      spacing: 8,
      children: [
        if (_isFull) close,
        Expanded(
          child: Wrap(
            spacing: 9,
            children: [
              Text(typeText(texts, item.type), style: style),
              if (item.year case final year?)
                Text(year.toString(), style: style),
            ],
          ),
        ),
        if (item.favorite)
          Semantics(
            label: texts.favorite,
            child: GlyphView(
              Glyph.star,
              color: tokens.favorite,
              isFilled: true,
            ),
          ),
        if (!_isFull) close,
      ],
    );
  }
}
