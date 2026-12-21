import 'dart:isolate';

import 'package:dev_sweep/scanner/job.dart';
import 'package:flutter_test/flutter_test.dart';

Future<int> pending(SendPort port) async {
  port.send('started');
  await Future<void>.delayed(const Duration(seconds: 15));
  return 1;
}

void main() {
  test('Cancel ends a running worker and allows another scan', () async {
    final updates = <String>[];
    late ScanControl control;
    control = ScanControl((text) {
      updates.add(text);
      control.cancel();
    });
    await expectLater(
      runScan<int>(pending, control).timeout(const Duration(seconds: 4)),
      throwsA(isA<ScanCancelled>()),
    );
    expect(updates, ['started']);
    expect(await runScan<int>((_) => 2, null), 2);
  });
  test('Worker failure reaches caller instead of hanging', () async {
    await expectLater(
      runScan<int>((_) => throw StateError('failed'), null),
      throwsStateError,
    );
  });
}
