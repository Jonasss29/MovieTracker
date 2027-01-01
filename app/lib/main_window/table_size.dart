import 'package:flutter/widgets.dart';
import 'package:movietracker/design/scaling.dart';

/// How much room there is for the list and everything above it
/// (docs/design/DESIGN.md §3).
enum TableSize {
  wide,
  medium,
  narrow;

  /// Large text needs more room: with text at 200 %, a width of 1200 counts as
  /// 600.
  factory TableSize.of(BuildContext context, double width) =>
      switch (width / textScaleOf(context)) {
        >= 900 => wide,
        >= 600 => medium,
        _ => narrow,
      };
}
