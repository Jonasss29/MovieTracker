import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:movietracker_tools/archive.dart';
import 'package:movietracker_tools/local_paths.dart';
import 'package:movietracker_tools/package_content.dart';
import 'package:test/test.dart';

void main() {
  group('local paths', () {
    Uint8List utf16(String text) =>
        Uint8List.sublistView(Uint16List.fromList(text.codeUnits));

    for (final path in [
      r'C:\Users\someone\project\main.dart',
      r'C:\Users\someone\vcruntime140.amd64.pdb.txt',
      r'C:\Users\someone\libsodium.pdb',
      r'd:\\a\\project\\main.dart',
      r'K:/A_e1`f;/main.dart',
      'C:/dev/project/main.dart',
      'file:///C:/dev/project/main.dart',
      '/home/someone/project/main.dart',
      'file:///home/someone/project/main.dart',
      '/Users/someone/project',
      '-I/home/someone/include',
    ]) {
      test('finds $path', () {
        final text = 'before\x00$path\x00after';

        expect(findLocalPaths(utf8.encode(text)), hasLength(1));
        expect(findLocalPaths(utf16(text)), hasLength(1));
        expect(
          findLocalPaths(Uint8List.fromList(gzip.encode(utf8.encode(text)))),
          hasLength(1),
        );
      });
    }

    test('finds known folders in any spelling', () {
      final bytes = utf8.encode('/srv/build/app and /SRV//Build/app');

      expect(findLocalPaths(bytes), isEmpty);
      expect(findLocalPaths(bytes, known: ['/srv/build/']), hasLength(2));
    });

    test(
      'ignores addresses, package names and the leftovers of the engine',
      () {
        for (final text in [
          'https://example.com/a/home/page',
          'package:movietracker/app.dart',
          'file:///',
          r'C:\b\s\w\ir\x\w\flutter_windows.dll.pdb',
          r'C:\fakepath',
          r'D:\a\sqlite3.dart\sqlite3.dart\openssl-src\crypto\init.c',
          r'C:\Users\RUNNER~1\AppData\Local\Temp\compile-openssl1a\init.c',
          r'D:\a\_work\1\s\bin\amd64\\vcruntime140.amd64.pdb',
          r'F:\1\s\bin\amd64\\vcruntime140.amd64.pdb',
          r'K:/A_e1`f;;;',
        ]) {
          expect(findLocalPaths(utf8.encode(text)), isEmpty, reason: text);
        }
      },
    );
  });

  group('package', () {
    late Directory temp;
    late Directory app;

    File inApp(String name) => File.fromUri(app.uri.resolve(name));

    setUp(() {
      temp = Directory.systemTemp.createTempSync('movietracker-test-');
      app = Directory.fromUri(temp.uri.resolve('MovieTracker/app/'))
        ..createSync(recursive: true);
      inApp('text.txt').writeAsStringSync('some text');
    });
    tearDown(() => temp.deleteSync(recursive: true));

    test('loses the path of a debug file, but nothing else', () {
      final before = [0x4d, 0x5a, 0xff, 0, ...ascii.encode('RSDS')];
      final id = [for (var i = 0; i < 20; i++) i * 12];
      final after = [0, 0xff, ...ascii.encode(r'C:\Windows')];
      Uint8List library(List<int> path) =>
          Uint8List.fromList([...before, ...id, ...path, 0, ...after]);
      final path = latin1.encode('C:\\Users\\J\xf6rg\\a b\\libsodium.pdb');
      final name = ascii.encode('libsodium.pdb');

      expect(
        withoutDebugPath(library(path)),
        library([...name, ...Uint8List(path.length - name.length)]),
      );
      expect(withoutDebugPath(library(name)), isNull);
      expect(withoutDebugPath(utf8.encode('no debug file')), isNull);
    });

    test('names the file that contains a local path', () {
      expect(checkContent(app), isEmpty);

      Directory.fromUri(app.uri.resolve('lib')).createSync();
      inApp('lib/code.so').writeAsStringSync('/home/someone/main.dart');

      expect(
        checkContent(app).single,
        allOf(contains('code.so'), contains('/home/someone/main.dart')),
      );
    });

    test('has to bring the Visual C++ runtime along if it needs it', () {
      inApp('some.dll').writeAsStringSync('\x00VCRUNTIME140.dll\x00');

      expect(checkContent(app).single, contains('needs vcruntime140.dll'));

      inApp('vcruntime140.dll').createSync();

      expect(checkContent(app), isEmpty);
    });

    test('survives packing and unpacking', () {
      final archive = File.fromUri(
        temp.uri.resolve(Platform.isWindows ? 'x.zip' : 'x.tar.gz'),
      );
      final target = Directory.fromUri(temp.uri.resolve('Größe 映画/'))
        ..createSync();

      pack(temp, 'MovieTracker', archive);
      unpack(archive, target);

      expect(
        File.fromUri(target.uri.resolve('MovieTracker/app/text.txt'))
            .readAsStringSync(),
        'some text',
      );
    });

    test('does not contain the user who packed it', () {
      final archive = File.fromUri(temp.uri.resolve('x.tar.gz'));

      pack(temp, 'MovieTracker', archive);

      // Owner and group in the header of the first entry.
      final header = gzip.decode(archive.readAsBytesSync());
      expect(ascii.decode(header.sublist(108, 124)), '0000000\x000000000\x00');
      expect(header.sublist(265, 329), everyElement(0));
    }, testOn: 'linux');
  });
}
