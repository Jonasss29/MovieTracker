import 'dart:io';
import 'dart:typed_data';

/// Calls [before] before every change to a file or folder that the code in its
/// zone makes with `dart:io`. What SQLite writes does not count.
final class FileSteps extends IOOverrides {
  FileSteps(this.before);

  final void Function() before;
  var _isPaused = false;

  void _step() {
    if (_isPaused) return;
    // It may use files itself.
    _isPaused = true;
    try {
      before();
    } finally {
      _isPaused = false;
    }
  }

  @override
  File createFile(String path) => _File(this, super.createFile(path));

  @override
  Directory createDirectory(String path) =>
      _Directory(this, super.createDirectory(path));
}

/// Fails with everything that is not listed here, so that no change is missed.
class _File implements File {
  _File(this._steps, this._file);

  final FileSteps _steps;
  final File _file;

  @override
  String get path => _file.path;

  @override
  Directory get parent => _Directory(_steps, _file.parent);

  @override
  bool existsSync() => _file.existsSync();

  @override
  Uint8List readAsBytesSync() => _file.readAsBytesSync();

  @override
  RandomAccessFile openSync({FileMode mode = FileMode.read}) =>
      _file.openSync(mode: mode);

  @override
  void writeAsBytesSync(
    List<int> bytes, {
    FileMode mode = FileMode.write,
    bool flush = false,
  }) {
    _steps._step();
    _file.writeAsBytesSync(bytes, mode: mode, flush: flush);
  }

  @override
  File copySync(String newPath) {
    _steps._step();
    return _File(_steps, _file.copySync(newPath));
  }

  @override
  File renameSync(String newPath) {
    _steps._step();
    return _File(_steps, _file.renameSync(newPath));
  }

  @override
  void deleteSync({bool recursive = false}) {
    _steps._step();
    _file.deleteSync(recursive: recursive);
  }

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('File: ${invocation.memberName}');
}

class _Directory implements Directory {
  _Directory(this._steps, this._directory);

  final FileSteps _steps;
  final Directory _directory;

  @override
  String get path => _directory.path;

  @override
  bool existsSync() => _directory.existsSync();

  @override
  List<FileSystemEntity> listSync({
    bool recursive = false,
    bool followLinks = true,
  }) => [
    for (final entry in _directory.listSync(
      recursive: recursive,
      followLinks: followLinks,
    ))
      switch (entry) {
        _File() || _Directory() => entry,
        File() => _File(_steps, entry),
        Directory() => _Directory(_steps, entry),
        _ => entry,
      },
  ];

  @override
  void createSync({bool recursive = false}) {
    _steps._step();
    _directory.createSync(recursive: recursive);
  }

  @override
  Directory renameSync(String newPath) {
    _steps._step();
    return _Directory(_steps, _directory.renameSync(newPath));
  }

  @override
  void deleteSync({bool recursive = false}) {
    _steps._step();
    _directory.deleteSync(recursive: recursive);
  }

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Directory: ${invocation.memberName}');
}
