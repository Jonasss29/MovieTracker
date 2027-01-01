import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';

/// Instead of a list without entries (SPEC.md §3.6).
class EmptyView extends StatelessWidget {
  const EmptyView({
    required this.title,
    required this.text,
    this.action,
    super.key,
  });

  final String title;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            spacing: 10,
            children: [
              Text(title, textAlign: TextAlign.center, style: tokens.heading),
              Text(
                text,
                textAlign: TextAlign.center,
                style: TextStyle(color: tokens.dim),
              ),
              if (action != null)
                Padding(padding: const EdgeInsets.only(top: 6), child: action),
            ],
          ),
        ),
      ),
    );
  }
}
