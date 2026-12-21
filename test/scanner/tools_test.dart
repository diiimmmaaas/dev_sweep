import 'dart:io';

import 'package:dev_sweep/scanner/tools.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late String root;
  void file(String path, String content) {
    File('$root/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
  }

  setUp(
    () => root = Directory.systemTemp
        .createTempSync('sweep_inventory_')
        .resolveSymbolicLinksSync(),
  );
  tearDown(() => Directory(root).deleteSync(recursive: true));
  test(
    'Inventory limits itself to known directories and orders by size',
    () async {
      file('.gradle/caches/v1', '1234');
      file('Library/Developer/Xcode/DerivedData/app/a', '12');
      file('Library/Developer/Xcode/DerivedData/app/b', '12345');
      file('Library/Developer/Xcode/Archives/private', '123456789');
      file('Documents/secret', '123456789');
      final data = await inventory(root);
      expect(data.rows.map((r) => r.bytes), [7, 4]);
      expect(data.rows.first.files, 2);
      expect(data.rows.first.location.tool, Tool.xcode);
      expect(data.skipped, 0);
    },
  );
  test('Supports selecting just Library, Gradle and a single cache', () async {
    file('Library/Caches/CocoaPods/a', '123');
    file('.gradle/wrapper/dists/a', '12345');
    for (final path in [
      'Library',
      'Library/Caches',
      'Library/Caches/CocoaPods',
    ]) {
      expect((await inventory('$root/$path')).rows.single.bytes, 3);
    }
    expect((await inventory('$root/.gradle')).rows.single.bytes, 5);
  });
  test('Skips symlinked directories and files', () async {
    file('outside/large', 'abcdefg');
    file('.gradle/caches/real', 'abc');
    Link('$root/.gradle/caches/link').createSync('$root/outside/large');
    Link('$root/.android').createSync('$root/outside');
    file('outside/avd/test', 'ab');
    final report = await inventory(root);
    expect(report.rows.single.bytes, 3);
    expect(report.skipped, 1);
  });
}
