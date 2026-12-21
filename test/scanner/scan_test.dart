import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:dev_sweep/scanner/scan.dart';

void main() {
  late String root;
  File make(String key) {
    final file = File('$root/$key')..createSync(recursive: true);
    return file..writeAsStringSync('demo');
  }

  setUp(() {
    root = Directory.systemTemp
        .createTempSync('sweep_test')
        .resolveSymbolicLinksSync();
  });
  tearDown(() => Directory(root).deleteSync(recursive: true));
  test('Scan ignores releases and rejects changed cache', () async {
    make('shop/pubspec.yaml');
    make('shop/build/app/outputs/flutter-apk/app-release.apk');
    make('shop/build/app/outputs/bundle/release/app.aab');
    make('unknown/build/test_cache/f');
    final file = make('shop/build/test_cache/f');
    final item = (await scan(root)).entries.single;
    expect(item.bytes, 4);
    expect(await unchanged(item), isTrue);
    file.writeAsStringSync('changed');
    expect(await unchanged(item), isFalse);
  });
  test('No traversal of symlinks', () async {
    make('shop/pubspec.yaml');
    make('other/test_cache/f');
    Link('$root/shop/build').createSync('$root/other');
    expect((await scan(root)).entries, isEmpty);
  });
  test('Recognizes web and debug files', () async {
    make('app/package.json');
    make('app/node_modules/.cache/x');
    make('app/android/app/build/outputs/apk/debug/app-debug.apk');
    expect(
      (await scan(root)).entries.map((e) => e.kind),
      unorderedEquals([Kind.apk, Kind.web]),
    );
  });
}
