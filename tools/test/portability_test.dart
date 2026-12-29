import 'package:movietracker_tools/changes.dart';
import 'package:movietracker_tools/procmon.dart';
import 'package:movietracker_tools/strace.dart';
import 'package:test/test.dart';

void main() {
  group('verdict', () {
    Verdict check(
      List<Change> changes, {
      List<String> allowed = const ['/app/data'],
      List<String> known = const [],
    }) => judge(changes, allowed: allowed, known: known);

    test('allows changes only inside of the folder', () {
      for (final path in ['/app/data', '/app/data/x', '/app//data/./a/../b']) {
        expect(check([Change('mkdir', path)]).allowed, 1, reason: path);
      }
      for (final path in [
        '/app/database',
        '/app/data/../x',
        '/app',
        '/APP/data',
        'app/data',
        'data/x',
        '',
      ]) {
        expect(
          check([Change('mkdir', path)]).forbidden,
          hasLength(1),
          reason: path,
        );
      }
    });

    test('ignores upper and lower case on Windows', () {
      final verdict = check(
        const [
          Change('WriteFile', r'c:\APP\Data\x'),
          Change('WriteFile', r'C:\app\data2'),
        ],
        allowed: [r'C:\app\data'],
      );

      expect(verdict.allowed, 1);
      expect(verdict.forbidden.single.path, r'C:\app\data2');
    });

    test('counts known traces', () {
      final verdict = check(
        const [
          Change('RegSetValue', r'HKCU\SOFTWARE\AMD\HKIDs\1*x.exe'),
          Change('RegDeleteValue', r'HKCU\Software\AMD\HKIDs\1*x.exe'),
          Change('RegSetValue', r'HKCU\Software\AMD\Other'),
        ],
        known: [r'HKCU\Software\AMD\HKIDs'],
      );

      expect(verdict.known, {r'HKCU\Software\AMD\HKIDs': 2});
      expect(verdict.forbidden.single.path, r'HKCU\Software\AMD\Other');
    });

    test('accepts existing folders only on the way to an allowed one', () {
      const existing = [
        Change('mkdir', '/app', alreadyThere: true),
        Change('mkdir', '/home/someone/.cache', alreadyThere: true),
      ];

      expect(check(existing).forbidden.single.path, '/home/someone/.cache');
    });

    test('never allows the network', () {
      const change = Change('connect', '/app/data', isNetwork: true);

      expect(check([change]).forbidden, [change]);
    });
  });

  test('results do not contain the name of the user', () {
    const windows = r'C:\Users\Some One';
    for (final (home, path, expected) in [
      (windows, r'c:\users\some one\AppData\x', r'~\AppData\x'),
      (
        windows,
        r'HKLM\1\\Device\Disk9\Users\Some One\x',
        r'HKLM\1\\Device\Disk9~\x',
      ),
      (windows, r'HKLM\S-1-5-21-42-43-1001\x', r'HKLM\<user>\x'),
      ('/home/someone', '/home/someone/.cache', '~/.cache'),
      ('/', '/etc', '/etc'),
    ]) {
      expect(withoutUser(path, home: home), expected);
    }
  });

  group('strace', () {
    List<String> paths(String line) => [
      for (final change in readStrace(line)) change.path,
    ];

    test('finds what changes files', () {
      for (final (line, expected) in [
        (
          'openat(AT_FDCWD</tmp>, "/data/.lock", O_RDWR|O_CREAT, 0666) '
              '= 8</data/.lock>',
          ['/data/.lock'],
        ),
        ('openat(AT_FDCWD</tmp>, "x", O_RDONLY|O_CREAT, 0666) = 3', ['/tmp/x']),
        (
          'openat(7</data>, "x", O_WRONLY) = -1 EACCES (Permission denied)',
          ['/data/x'],
        ),
        ('mkdir("/data/runtime/424", 0700)      = 0', ['/data/runtime/424']),
        ('mkdir("relative", 0700) = 0', ['relative']),
        (
          'renameat2(AT_FDCWD</a>, "x", 5</b>, "/c/y", RENAME_NOREPLACE) = 0',
          ['/a/x', '/c/y'],
        ),
        ('unlinkat(AT_FDCWD</tmp>, "/data/x", 0) = 0', ['/data/x']),
        ('ftruncate(11</data/x.parc>, 8192) = 0', ['/data/x.parc']),
        (
          'bind(3<socket:[1]>, {sa_family=AF_UNIX, sun_path="/tmp/s"}, 9) = 0',
          ['/tmp/s'],
        ),
        ('openat(AT_FDCWD</tmp>, "x", O_WRONLY <unfinished ...>', ['/tmp/x']),
        (
          'openat(AT_FDCWD</>, "/dev/shm/x", O_RDWR|O_CREAT) = 3',
          ['/dev/shm/x'],
        ),
      ]) {
        expect(paths(line), expected, reason: line);
      }
    });

    test('ignores everything else', () {
      for (final line in [
        'openat(AT_FDCWD</tmp>, "/etc/fonts", O_RDONLY|O_CLOEXEC) = 3</etc>',
        'access("/home/someone/.config", F_OK) = -1 ENOENT (No such file)',
        'openat(AT_FDCWD</tmp>, "/dev/null", O_RDWR) = 3</dev/null>',
        'openat(AT_FDCWD</tmp>, "/dev/dri/card0", O_RDWR) = 3</dev/dri/card0>',
        'fallocate(6</memfd:wayland-cursor (deleted)>, 0, 0, 5568) = 0',
        'fchmod(6<socket:[9691]>, 0600) = 0',
        'connect(5<socket:[1]>, {sa_family=AF_UNIX, sun_path="/run/x"}, 9) = 0',
        'bind(10<socket:[9693]>, {sa_family=AF_UNIX}, 2) = 0',
        'bind(3<socket:[1]>, {sa_family=AF_UNIX, sun_path=@"x"}, 9) = 0',
        '+++ exited with 0 +++',
        '--- SIGCHLD {si_signo=SIGCHLD} ---',
        'execve("/app/MovieTracker", <unfinished ...>',
      ]) {
        expect(paths(line), isEmpty, reason: line);
      }
    });

    test('reads names that are not plain ASCII', () {
      expect(
        paths(
          r'mkdir("/F\303\274r Gr\303\266\303\237e \"&\" 100 % '
          r'\346\230\240", 0700) = 0',
        ),
        ['/Für Größe "&" 100 % 映'],
      );
    });

    test('finds the network', () {
      for (final line in [
        'socket(AF_INET, SOCK_STREAM|SOCK_CLOEXEC, IPPROTO_IP) = 9',
        'connect(9<socket:[1]>, {sa_family=AF_INET6, sin6_port=htons(443)}, 28)'
            ' = -1 ENETUNREACH (Network is unreachable)',
      ]) {
        expect(readStrace(line).single.isNetwork, isTrue, reason: line);
      }
    });

    test('notices folders that exist', () {
      final change = readStrace(
        'mkdir("/data", 0700) = -1 EEXIST (File exists)',
      ).single;

      expect(change.alreadyThere, isTrue);
    });
  });

  group('Process Monitor', () {
    const header =
        '"Time of Day","Process Name","PID","Operation","Path","Result",'
        '"Detail"';
    const exe = r'C:\Größe 映画\app-windows\MovieTracker.exe';

    String row(
      String process,
      int id,
      String action,
      String path, [
      String detail = '',
      String result = 'SUCCESS',
    ]) => [
      '22:32:54,4896934', process, '$id', action, path, result, detail, //
    ].map((field) => '"${field.replaceAll('"', '""')}"').join(',');

    late ProcmonReader reader;

    void read(List<String> rows) => rows.forEach(reader.add);

    List<String> pathsOf(String name) => [
      for (final change in reader.changes[name]!) change.path,
    ];

    setUp(() {
      reader = ProcmonReader({
        'app': exe,
        'control': 'forbidden before',
      }, program: 'MovieTracker.exe');
      read([
        '\uFEFF$header',
        // Upper and lower case may differ from what the test expects.
        row(
          'dart.exe',
          1,
          'Process Create',
          exe.replaceFirst('C:', 'c:'),
          'PID: 20, Command line: x',
        ),
      ]);
    });

    test('needs the original columns', () {
      expect(
        () => ProcmonReader(const {}, program: '').add('"PID","Path"'),
        throwsFormatException,
      );
    });

    test('finds what changes files and the registry', () {
      read([
        for (final (action, path, detail) in [
          ('WriteFile', r'C:\1', 'Offset: 0, Length: 3, Priority: Normal'),
          (
            'CreateFile',
            r'C:\2',
            'Desired Access: Generic Read/Write, Disposition: Open, Options: ',
          ),
          (
            'CreateFile',
            r'C:\3',
            'Desired Access: Generic Read, Disposition: OpenIf, Options: ',
          ),
          (
            'CreateFile',
            r'C:\4',
            'Desired Access: Read Attributes, Delete, Disposition: Open, ',
          ),
          ('CreateFile', r'C:\5', 'something new'),
          ('SetDispositionInformationEx', r'C:\6', 'Flags: 0x1'),
          (
            'SetRenameInformationFile',
            r'C:\7',
            r'ReplaceIfExists: True, FileName: C:\8',
          ),
          ('RegSetValue', r'HKCU\9', 'Type: REG_SZ, Length: 4, Data: "x"'),
          ('RegCreateKey', r'HKCU\10', 'Desired Access: All Access'),
          ('RegDeleteValue', r'HKCU\11', ''),
          ('RegSetInfoKey', r'HKCU\12', 'KeyWriteTimeInformation'),
        ])
          row('MovieTracker.exe', 20, action, path, detail),
      ]);

      expect(pathsOf('app'), [
        for (var i = 1; i <= 6; i++) 'C:\\$i',
        r'C:\7',
        r'C:\8',
        for (var i = 9; i <= 12; i++) 'HKCU\\$i',
      ]);
    });

    test('ignores everything else', () {
      const reading = 'Desired Access: Generic Read, Disposition: Open, ';
      read([
        for (final (action, path, detail) in [
          ('CreateFile', r'C:\x', reading),
          ('CreateFileMapping', r'C:\x', 'SyncType: SyncTypeCreateSection'),
          ('ReadFile', r'C:\x', ''),
          ('RegOpenKey', r'HKCU\x', 'Desired Access: Read/Write'),
          (
            'RegSetInfoKey',
            'HKLM',
            'KeySetInformationClass: KeySetHandleTagsInformation, Length: 0',
          ),
          ('WriteFile', r'\Device\NamedPipe\dart_1', 'Offset: 0, Length: 3'),
          ('WriteFile', 'C:', 'Offset: 0, I/O Flags: Non-cached, Paging I/O'),
          ('SetEndOfFileInformationFile', 'C:', 'EndOfFile: 21.289.472'),
        ])
          row('MovieTracker.exe', 20, action, path, detail),
      ]);

      expect(reader.changes['app'], isEmpty);
    });

    test('notices folders that exist, even if a program fails', () {
      const creating = 'Desired Access: Synchronize, Disposition: Create, ';
      read([
        for (final result in ['NAME COLLISION', 'ACCESS DENIED'])
          row('x.exe', 20, 'CreateFile', r'C:\Users', creating, result),
      ]);

      expect(reader.changes['app']!.map((change) => change.alreadyThere), [
        true,
        false,
      ]);
    });

    test('survives details with several lines', () {
      read([
        row(
          'x.exe',
          3,
          'RegSetValue',
          r'HKCU\x',
          'Data: a\nb',
        ).split('\n').first,
        ...['', 'b"', 'a","b","c"', '","","', '"'],
        row('MovieTracker.exe', 20, 'WriteFile', r'C:\x'),
      ]);

      expect(pathsOf('app'), [r'C:\x']);
    });

    test('finds the network', () {
      read([row('MovieTracker.exe', 20, 'TCP Connect', 'pc:1 -> host:443')]);

      expect(reader.changes['app']!.single.isNetwork, isTrue);
    });

    test('follows processes, also when their number is used again', () {
      const write = 'WriteFile';
      read([
        row('x.exe', 20, 'Process Create', r'C:\child.exe', 'PID: 21, x'),
        row('child.exe', 21, write, r'C:\by child'),
        row('sh.exe', 1, 'Process Create', r'C:\sh.exe', 'PID: 21, x'),
        row('sh.exe', 21, write, r'C:\by somebody else'),
        row(
          'dart.exe',
          1,
          'Process Create',
          r'C:\sh.exe',
          r'PID: 22, Command line: sh "C:\forbidden before"',
        ),
        row('sh.exe', 22, write, r'C:\by control'),
      ]);

      expect(pathsOf('app'), [r'C:\by child']);
      expect(pathsOf('control'), [r'C:\by control']);
      expect(reader.others, isEmpty);
    });

    test('lists what other programs note about the app', () {
      read([
        row('svchost.exe', 3, 'WriteFile', r'C:\MOVIETRACKER.EXE-1.pf'),
        row('svchost.exe', 3, 'ReadFile', r'C:\MOVIETRACKER.EXE-1.pf'),
        row('svchost.exe', 3, 'WriteFile', r'C:\Other.pf'),
      ]);

      expect(reader.others.keys, ['svchost.exe']);
      expect(
        reader.others['svchost.exe']!.single.path,
        r'C:\MOVIETRACKER.EXE-1.pf',
      );
    });
  });
}
