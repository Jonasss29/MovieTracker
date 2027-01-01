import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// A whole number the way the language of the app writes it.
String formatCount(BuildContext context, int count) =>
    NumberFormat.decimalPattern(Localizations.localeOf(context).toLanguageTag())
        .format(count);
