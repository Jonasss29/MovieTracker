import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'design.dart';
import 'icons.dart';
import 'model.dart';
import 'table.dart';
import 'widgets.dart';

enum SheetKind { pinned, floating, full }

/// The chosen entry. Reads like a page, editing is not part of the probe.
class EntrySheet extends StatelessWidget {
  const EntrySheet({super.key, required this.app, required this.item, required this.kind, required this.onClose});
  final AppState app;
  final Item? item;
  final SheetKind kind;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context), i = item;
    if (i == null) {
      return Padding(padding: const EdgeInsets.only(top: 48), child: Align(alignment: Alignment.topCenter, child: Text('Kein Eintrag gewählt.', style: type(14.5, d.dim))));
    }
    final full = kind == SheetKind.full, touch = full ? 40.0 : 32.0;
    void edit() => app.notBuilt('Das Ändern von Feldern');
    final now = i.status == 'awaiting' && i.season != null
        ? 'Wartet auf Staffel ${i.season}${i.episode == 1 ? '' : ', Folge ${i.episode}'}'
        : [if (i.season != null) 'Staffel ${i.season}, Folge ${i.episode}', if (i.position != null) fmtPosition(i.position!)].join(' · ');
    final (nextLabel, nextIcon) = nextStepOf(i);
    final large = i.title.length > 64 ? 2 : i.title.length > 34 ? 1 : 0;

    Widget text(String t, [Color? c]) => Text(t, style: type(14.5, c ?? d.text, line: 21)); // may run over several lines
    Widget field(String name, Widget value, {bool padded = true}) => ConstrainedBox(
          constraints: BoxConstraints(minHeight: grow(context, full ? 40 : 32)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: EdgeInsets.only(top: full ? 9 : 5), child: SizedBox(width: 74 * textScale(context), child: Text(name, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: type(13, d.dim)))),
            const SizedBox(width: 3),
            Expanded(
              child: !padded
                  ? Padding(padding: const EdgeInsets.only(left: 7, top: 1), child: Align(alignment: Alignment.topLeft, child: value))
                  : Tap(
                      onTap: edit,
                      radius: 5,
                      shrink: false,
                      label: name,
                      tooltip: 'Zum Ändern klicken',
                      builder: (context, hover) => Container(
                        margin: const EdgeInsets.only(right: 7),
                        padding: EdgeInsets.symmetric(horizontal: 7, vertical: full ? 7 : 3),
                        alignment: Alignment.topLeft,
                        decoration: BoxDecoration(color: hover ? d.raised : null, borderRadius: BorderRadius.circular(5)),
                        child: value,
                      ),
                    ),
            ),
          ]),
        );
    final empty = text('Hinzufügen', d.dim);

    return FocusTraversalGroup(
        child: Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Eintrag ${i.title}',
      child: SingleChildScrollView(
        key: ValueKey(i.id),
        padding: const EdgeInsets.fromLTRB(20, 16, 12, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(spacing: 2, children: [
            if (full) Transform.translate(offset: const Offset(-8, 0), child: IconTap('back', label: 'Zurück', tooltip: 'Zurück (Esc)', width: touch, height: touch, onTap: onClose)),
            Text(i.series ? 'Serie' : 'Film', style: type(13, d.dim)),
            const SizedBox(width: 5),
            Text(i.year == null ? 'Jahr eintragen' : '${i.year}', style: type(13, d.dim, figures: true)),
            const Spacer(),
            IconTap('star', label: 'Favorit', on: i.favourite, fill: i.favourite, color: i.favourite ? d.favourite : null, width: touch, height: touch, onTap: () => app.toggleFavourite(i)),
            DeleteButton(armed: app.armedId == i.id, height: touch, onTap: () => app.askOrDelete(i)),
            if (!full) IconTap('close', label: 'Schließen', tooltip: 'Schließen (Esc)', onTap: onClose),
          ]),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const SizedBox(height: 7),
              Text(i.title, style: switch (large) { 0 => type(27, d.text, weight: 500, line: 32), 1 => type(23, d.text, weight: 500, line: 28), _ => type(19, d.text, weight: 600, line: 24, spacing: -.095) }),
              const SizedBox(height: 15),
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(color: kind == SheetKind.floating ? const Color(0x14FFFFFF) : d.surface, borderRadius: BorderRadius.circular(d.cardRadius)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _Spread(
                    left: Text(now.isEmpty ? (i.status == 'watched' ? 'Ganz gesehen' : i.series ? 'Noch nicht angefangen' : 'Keine Position') : now, style: type(17, d.text, weight: 600, line: 24, figures: true)),
                    right: !i.canStep || i.status == 'awaiting'
                        ? null
                        : Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
                            PillButton('Staffel +1', size: 13, pad: 9, height: full ? 40 : 34, tooltip: 'Nächste Staffel, Folge 1', onTap: () => app.nextSeason(i)),
                            PillButton('Folge +1', size: 13, pad: 9, height: full ? 40 : 34, tooltip: 'Alt+↑', primary: i.link.isEmpty, onTap: () => app.nextEpisode(i)),
                          ]),
                    height: grow(context, full ? 40 : 34),
                  ),
                  SizedBox(height: full ? 17 : 13),
                  text(i.link.isEmpty ? 'Kein Link' : i.host, d.dim),
                  SizedBox(height: full ? 15 : 12),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    if (i.link.isNotEmpty) PillButton('Kopieren', icon: 'copy', iconSize: 15, size: 13, pad: 9, height: full ? 40 : 30, primary: true, tooltip: 'Strg+C', onTap: () => app.say('Link kopiert (hier nur simuliert).')),
                    PillButton('Einfügen', icon: 'paste', iconSize: 15, size: 13, pad: 9, height: full ? 40 : 30, tooltip: 'Strg+V', onTap: () => app.notBuilt('Das Einfügen eines Links')),
                    if (i.link.isNotEmpty) PillButton('Öffnen', icon: 'open', iconSize: 15, size: 13, pad: 9, height: full ? 40 : 30, onTap: () => app.say('Würde den Browser öffnen (hier nur simuliert).')),
                  ]),
                ]),
              ),
              const SizedBox(height: 15),
              PillButton(nextLabel, icon: nextIcon, wide: true, height: full ? 40 : 34, primary: i.link.isEmpty && !i.canStep && i.status != 'watched' && i.status != 'dropped', tooltip: 'Strg+Enter', onTap: () => app.nextStep(i)),
              const SizedBox(height: 15),
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [
                field('Notiz', i.notes.isEmpty ? empty : text(i.notes)),
                field('Status', text(statusLabels[i.status]!)),
                if (i.status == 'awaiting' || i.status == 'watchlist') field(i.isNew ? 'Erschienen' : i.status == 'awaiting' ? 'Geht weiter' : 'Erscheint', i.release == null ? text('Termin eintragen', d.dim) : _WithAside(fmtRelease(i.release!), releaseAway(i.release!))),
                field('Note', i.rating == null ? empty : text(fmtRating(i.rating!))),
                field('Tags', i.tags.isEmpty ? empty : Wrap(spacing: 5, runSpacing: 5, children: [for (final t in i.tags) _Tag(t)])),
                if (i.status != 'watched' && i.status != 'watchlist') field('Zuletzt', i.seen == null ? text('Datum eintragen', d.dim) : _WithAside(fmtDate(i.seen!), ago(i.seen))),
                field(
                    i.status == 'watched' ? 'Gesehen' : 'Durchgänge',
                    Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      for (final v in i.views) _Tag(v == null ? 'ohne Datum' : fmtDate(v)),
                      PillButton('Durchgang', icon: 'plus', iconSize: 15, size: 13, height: 30, onTap: () => app.notBuilt('Das Eintragen eines Durchgangs')),
                    ]),
                    padded: false),
                field('Typ', text(i.series ? 'Serie' : 'Film')),
                field('Sonstiges', i.misc.isEmpty ? empty : text(i.misc)),
              ]),
              const SizedBox(height: 9),
              Text('${statusLabels[i.status]} seit ${fmtDate(i.since)}', style: type(13, d.dim)),
            ]),
          ),
        ]),
      ),
    ));
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context);
    return Container(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 2), decoration: BoxDecoration(color: d.raised, borderRadius: BorderRadius.circular(99)), child: Text(text, style: type(13, d.text, figures: true)));
  }
}

class _WithAside extends StatelessWidget {
  const _WithAside(this.text, this.aside);
  final String text, aside;

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context);
    return Text.rich(TextSpan(children: [TextSpan(text: text, style: type(14.5, d.text, line: 21)), TextSpan(text: '  $aside', style: type(13, d.dim))]));
  }
}

/// Text on the left, buttons on the right. If both do not fit, the buttons move to a line of their own.
class _Spread extends StatelessWidget {
  const _Spread({required this.left, required this.right, required this.height});
  final Text left;
  final Widget? right;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 8, children: [
          ConstrainedBox(constraints: BoxConstraints(minHeight: right == null ? 30 : math.min(height, 34)), child: Align(widthFactor: 1, heightFactor: 1, alignment: Alignment.centerLeft, child: left)),
          ?right,
        ]),
      );
}

/// Deleting asks on the spot: the bin opens to the left and stays where it was, so the second tap hits the same place.
class DeleteButton extends StatefulWidget {
  const DeleteButton({super.key, required this.armed, required this.height, required this.onTap});
  final bool armed;
  final double height;
  final VoidCallback onTap;

  @override
  State<DeleteButton> createState() => _DeleteButtonState();
}

class _DeleteButtonState extends State<DeleteButton> with SingleTickerProviderStateMixin {
  late final _wiggle = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void didUpdateWidget(DeleteButton old) {
    super.didUpdateWidget(old);
    if (widget.armed && !old.armed && !MediaQuery.disableAnimationsOf(context)) _wiggle.forward(from: 0);
  }

  @override
  void dispose() {
    _wiggle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context), armed = widget.armed;
    return Tap(
      onTap: widget.onTap,
      label: armed ? 'Löschen bestätigen' : 'Löschen',
      tooltip: armed ? null : 'Löschen (Entf)',
      shrink: !armed,
      builder: (context, hover) => AnimatedContainer(
        duration: motion(context),
        height: widget.height,
        decoration: BoxDecoration(color: armed ? d.danger : hover ? d.iconHover : d.iconHover.withValues(alpha: 0), borderRadius: BorderRadius.circular(99)),
        child: AnimatedSize(
          duration: motion(context),
          curve: Curves.easeOut,
          alignment: Alignment.centerRight,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (armed) Padding(padding: const EdgeInsets.only(left: 11), child: Text('Löschen?', maxLines: 1, softWrap: false, style: type(13, d.onDanger, weight: 600))),
            SizedBox(
              width: widget.height,
              child: Center(
                child: AnimatedBuilder(
                  animation: _wiggle,
                  builder: (context, child) => Transform.rotate(angle: _wiggle.isAnimating ? math.sin(_wiggle.value * math.pi * 4) * (1 - _wiggle.value) * .3 : 0, child: child),
                  child: Glyph('trash', color: armed ? d.onDanger : hover ? d.text : d.dim),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
