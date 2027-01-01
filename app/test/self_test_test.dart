import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movietracker/start/self_test.dart';

import 'test_folder.dart';

/// The other results are tested with the packaged app, see
/// `tools/lib/start_checks.dart`.
void main() {
  testWidgets('an error nobody expected fails the self-test', (tester) async {
    final onError = FlutterError.onError;
    final onPlatformError = tester.platformDispatcher.onError;
    // Without an answer, the window would be the unexpected error.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('movietracker/window'),
      (_) async => null,
    );

    final value = await runSelfTest(
      testFolder('self-test').path,
      open: (_) => throw StateError('broken'),
    );

    FlutterError.onError = onError;
    tester.platformDispatcher.onError = onPlatformError;
    await tester.pumpWidget(const SizedBox());
    expect(value, SelfTestResult.unexpectedError);
  });
}
