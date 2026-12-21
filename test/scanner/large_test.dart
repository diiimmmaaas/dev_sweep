import 'dart:io';

import 'package:dev_sweep/scanner/large.dart';
import 'package:dev_sweep/scanner/job.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Bounded top 100 includes hidden files and ignores linked paths',
    () async {
      final dir = Directory.systemTemp.createTempSync('sweep_top_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final root = dir.resolveSymbolicLinksSync();
      for (var i = 1; i <= 120; i++) {
        File('$root/item$i').writeAsStringSync('x' * i);
      }
      File('$root/.hidden').writeAsStringSync('x' * 200);
      Link('$root/shortcut').createSync('$root/.hidden');
      File('$root/.cache/inner/a')
        ..createSync(recursive: true)
        ..writeAsStringSync('abc');
      File('$root/.cache/b').writeAsStringSync('abcde');
      final data = await largest(root, ScanControl((_) {}));
      expect(data.checked, 123);
      expect(data.tree.files, 123);
      expect(data.tree.bytes, 7468);
      expect(data.tree.directFiles, 121);
      expect(data.tree.children.single.bytes, 8);
      expect(data.tree.children.single.children.single.bytes, 3);
      expect(data.rows.length, 100);
      expect(data.rows.first.path, '$root/.hidden');
      expect(data.rows.last.bytes, 22);
      expect(data.rows.map((e) => e.bytes), [
        200,
        for (var i = 120; i >= 22; i--) i,
      ]);
    },
  );
}
