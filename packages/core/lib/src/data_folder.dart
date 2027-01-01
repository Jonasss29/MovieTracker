import 'dart:io';

import 'package:movietracker_core/src/paths.dart';

/// Why the data folder cannot be used (SPEC.md §13.1).
enum DataFolderProblem {
  /// `--data-dir` is not followed by a full path.
  invalidPath,
  notWritable,

  /// Another running app holds the lock.
  inUse,
}

class DataFolderException implements Exception {
  const DataFolderException(this.problem, this.path);

  final DataFolderProblem problem;
  final String path;
}

/// The folder with all data, locked against a second app (PLAN.md §2.7).
class DataFolder {
  DataFolder._(this.path, this._lock);

  final String path;
  final RandomAccessFile _lock;

  /// Keeps the locked files reachable. Otherwise the garbage collector closes
  /// them, which releases the lock while the app is still running.
  static final _held = <RandomAccessFile>[];

  /// Locks the folder at [path] and clears the temporary files of earlier
  /// starts. The runner passes an empty path if `--data-dir` is invalid.
  ///
  /// The system releases the lock when the process ends, even after a crash.
  /// The file `.lock` itself stays and means nothing.
  ///
  /// Throws a [DataFolderException] and leaves existing files alone if the
  /// folder cannot be used.
  static DataFolder open(String path) {
    if (path.isEmpty) {
      throw DataFolderException(DataFolderProblem.invalidPath, path);
    }
    try {
      Directory(path).createSync(recursive: true);
      final lock = File(join(path, '.lock')).openSync(mode: FileMode.append);
      try {
        _acquire(lock, path);
        _checkWritable(path);
        _clearRuntime(path);
      } on Object {
        lock.closeSync();
        rethrow;
      }
      _held.add(lock);
      return DataFolder._(path, lock);
    } on FileSystemException {
      throw DataFolderException(DataFolderProblem.notWritable, path);
    }
  }

  /// Whether the folder at [path] holds more than the lock and the temporary
  /// files, which every start creates. False if the folder does not exist.
  static bool holdsData(String path) {
    final folder = Directory(path);
    return folder.existsSync() &&
        folder
            .listSync(followLinks: false)
            .map((entry) => nameOf(entry.path))
            .any((name) => !const {'.lock', 'runtime'}.contains(name));
  }

  /// Whether another running app uses the folder at [path]. Changes nothing
  /// there, unlike [open].
  ///
  /// Must not be called after [open] with the same path: on Linux, closing the
  /// file releases every lock that this process has on it.
  static bool isInUse(String path) {
    final file = File(join(path, '.lock'));
    if (path.isEmpty || !file.existsSync()) return false;
    final lock = file.openSync(mode: FileMode.append);
    try {
      _acquire(lock, path);
      return false;
    } on DataFolderException {
      return true;
    } finally {
      lock.closeSync();
    }
  }

  /// For temporary files of this process. Later starts delete it.
  String get temporary => join(join(path, 'runtime'), '$pid');

  /// Releases the lock.
  void close() {
    _held.remove(_lock);
    _lock.closeSync();
  }

  static void _acquire(RandomAccessFile lock, String path) {
    try {
      lock.lockSync();
    } on FileSystemException catch (error) {
      // ERROR_LOCK_VIOLATION, or EAGAIN and EACCES as fcntl(2) allows both.
      final taken = Platform.isWindows ? const {33} : const {11, 13};
      if (!taken.contains(error.osError?.errorCode)) rethrow;
      throw DataFolderException(DataFolderProblem.inUse, path);
    }
  }

  /// SQLite has to create files next to the database, which can be forbidden
  /// even if `.lock` may be written.
  static void _checkWritable(String path) => File(join(path, '.write-test'))
    ..createSync()
    ..deleteSync();

  /// Each process has its own folder `runtime/<process id>`, because the
  /// engine may already use it when the lock is taken. The runner creates it,
  /// see `data_dir.cpp` and `data_dir.cc`.
  static void _clearRuntime(String path) {
    final runtime = Directory(join(path, 'runtime'));
    Directory(join(runtime.path, '$pid')).createSync(recursive: true);
    for (final entry in runtime.listSync(followLinks: false)) {
      if (nameOf(entry.path) == '$pid') continue;
      try {
        entry.deleteSync(recursive: true);
      } on FileSystemException {
        // Still open somewhere, for example in a virus scanner. The next start
        // tries again.
      }
    }
  }
}
