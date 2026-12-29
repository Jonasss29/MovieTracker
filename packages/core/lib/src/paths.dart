import 'dart:io';

String join(String folder, String name) =>
    '$folder${Platform.pathSeparator}$name';

/// The last part of [path].
String nameOf(String path) => path.split(Platform.pathSeparator).last;
