import 'package:movietracker/app_version.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// Locks the folder at [path] and opens the data in it. Creates them without
/// encryption if there are none, as long as nobody can choose (PLAN.md §2.6).
///
/// Throws a [DataFolderException], a [StorageException] or, if the data are
/// encrypted, a [WrongSecretException]. The folder is free again then.
Future<MediaLibrary> openLibrary(String path) async {
  final folder = DataFolder.open(path);
  try {
    if (await MediaLibrary.stateOf(folder) == LibraryState.empty) {
      await MediaLibrary.create(folder);
    }
    return await MediaLibrary.open(folder, appVersion: appVersion);
  } on Object {
    folder.close();
    rethrow;
  }
}
