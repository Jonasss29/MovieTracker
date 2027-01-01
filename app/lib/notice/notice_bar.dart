import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/notice/notice.dart';
import 'package:movietracker/widgets/buttons.dart';

/// Shows what is on the [board], in the middle of the width it gets.
class NoticeBar extends StatelessWidget {
  const NoticeBar(
    this.board, {
    required this.isNarrow,
    required this.showsKeys,
    required this.onUsed,
    super.key,
  });

  final NoticeBoard board;
  final bool isNarrow;

  /// Whether the keys of the action work at the moment.
  final bool showsKeys;

  /// Called before the notice goes away together with its focus.
  final VoidCallback onUsed;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: board,
    builder: (context, _) {
      final notice = board.current;
      return AnimatedSwitcher(
        duration: motionOf(context),
        child: notice == null
            ? const SizedBox()
            : FocusTraversalGroup(
                key: ObjectKey(notice),
                child: _Held(
                  onHeld: (isHeld) {
                    if (board.current == notice) board.hold(isHeld: isHeld);
                  },
                  child: _content(context, notice),
                ),
              ),
      );
    },
  );

  Widget _content(BuildContext context, Notice notice) {
    final tokens = DesignTokens.of(context);
    final height = isNarrow ? 38.0 : 28.0;
    // The one that is fading out must not do anything anymore.
    void use(VoidCallback action) {
      if (board.current != notice) return;
      onUsed();
      board.clear();
      action();
    }

    return Semantics(
      container: true,
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tokens.toast,
          border: Border.all(color: tokens.toastLine),
          borderRadius: BorderRadius.circular(tokens.windowRadius),
          boxShadow: [tokens.toastShadow],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(notice.text, style: tokens.body),
              ),
              if (notice.action case (
                :final label,
                :final keys,
                :final onPressed,
              ))
                TextAction(
                  label: label,
                  keys: showsKeys ? keys : null,
                  style: tokens.strong.copyWith(color: tokens.accent),
                  height: height,
                  onPressed: () => use(onPressed),
                ),
              if (notice.isProblem)
                GlyphButton(
                  Glyph.close,
                  label: AppLocalizations.of(context).closeNotice,
                  size: height,
                  onPressed: () => use(() {}),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tells whether the pointer or the focus is on its [child].
class _Held extends StatefulWidget {
  const _Held({required this.onHeld, required this.child});

  final ValueChanged<bool> onHeld;
  final Widget child;

  @override
  State<_Held> createState() => _HeldState();
}

class _HeldState extends State<_Held> {
  bool _isHovered = false;
  bool _hasFocus = false;

  void _tell() => widget.onHeld(_isHovered || _hasFocus);

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) {
      _isHovered = true;
      _tell();
    },
    onExit: (_) {
      _isHovered = false;
      _tell();
    },
    child: Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (value) {
        _hasFocus = value;
        _tell();
      },
      child: widget.child,
    ),
  );
}
