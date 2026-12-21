import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:dev_sweep/app.dart';
import 'package:dev_sweep/scanner/smart.dart';
import 'package:dev_sweep/scanner/job.dart';

import 'fake_storage.dart';

void main() {
  test(
    'Only workspaces and known tool paths, no links or personal files',
    () async {
      final tmp = Directory.systemTemp.createTempSync('smart-test');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final home = tmp.resolveSymbolicLinksSync();
      void file(String path, int size) => File('$home/$path')
        ..createSync(recursive: true)
        ..writeAsBytesSync(List.filled(size, 0));
      file('Work/FlutterProjects/shop/pubspec.yaml', 1);
      file('Work/FlutterProjects/shop/build/test_cache/a', 24);
      file('Projects/app/package.json', 2);
      file('Projects/app/node_modules/.cache/c', 32);
      file('.gradle/caches/a', 9);
      file('Pictures/photo', 900);
      Link('$home/Developer').createSync('$home/Pictures');
      final result = await analyzeHome(home, ScanControl((_) {}));
      expect(result.projects.projects, 2);
      expect(result.projects.entries.map((e) => e.bytes), [32, 24]);
      expect(result.projects.entries.every((e) => e.blocked != null), true);
      expect(result.tools.rows.single.bytes, 9);
      expect(result.large.checked, 4);
      expect(result.large.rows.first.bytes, 32);
      expect(result.projects.skipped, 1);
      final stop = ScanControl((_) {})..cancel();
      await expectLater(analyzeHome(home, stop), throwsA(isA<ScanCancelled>()));
    },
  );
  testWidgets('One click shares results without manual selection or cleanup', (
    tester,
  ) async {
    final storage = FakeStorage();
    await tester.pumpWidget(Sweep(storage: storage));
    await tester.pumpAndSettle();
    Future<void> tap(String text) async {
      await tester.tap(find.text(text).first);
      await tester.pumpAndSettle();
    }

    await tap('Умный анализ');
    expect(find.text('Результаты анализа'), findsOneWidget);
    expect(find.textContaining('450 Б'), findsOneWidget);
    await tap('Кэши проектов');
    expect(find.text('shop'), findsOneWidget);
    await tap('Крупные файлы');
    expect(find.text('disk.img'), findsOneWidget);
    await tap('Обзор');
    await tester.tap(find.byTooltip('Забыть доступ к домашней папке'));
    await tester.pumpAndSettle();
    expect(find.text('Результаты анализа'), findsNothing);
    expect(storage.authorized, false);
    expect(storage.scans, 1);
    expect(storage.choices, 0);
    expect(storage.calls, 0);
    expect(storage.saved, isEmpty);
  });
}
