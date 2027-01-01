import 'package:flutter/widgets.dart';

/// How much larger than normal the system wants text.
double textScaleOf(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(100) / 100;

/// Height of a box around one line of text. The line grows with the text, the
/// space around it stays.
double boxHeight(BuildContext context, double height) =>
    height + 20 * (textScaleOf(context) - 1);

/// Symbols grow with the text, but only up to one and a half. Larger ones would
/// take the room away from the titles.
double symbolScaleOf(BuildContext context) =>
    textScaleOf(context).clamp(1, 1.5);

/// How long colors and windows take to change. Nothing moves if the user has
/// asked for less motion.
Duration motionOf(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : const Duration(milliseconds: 180);

/// Size of a button while it is pressed.
const pressedScale = 0.96;
