import 'package:dev_sweep/scanner/job.dart';
import 'package:dev_sweep/storage/backup.dart';
import 'package:dev_sweep/storage/storage.dart';
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:dev_sweep/app.dart';

import 'fake_storage.dart';

void main() {
  testWidgets('Trash needs an explicit confirmation', (tester) async {
    final fake = FakeStorage();
    await tester.pumpWidget(Sweep(storage: fake));
    await tester.pumpAndSettle();
    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tap('Очистка проектов');
    await tap('Выбрать папку');
    await tap('shop');
    await tap('В Корзину');
    await tap('Отмена');
    expect(fake.calls, 0);
    await tap('В Корзину');
    await tap('Переместить в Корзину');
    expect(fake.calls, 1);
    expect(fake.saved.length, 1);
    await tap('Журнал');
    expect(find.text('Перемещено в Корзину'), findsOneWidget);
    expect(find.text('/demo/shop/build/test_cache'), findsOneWidget);
    expect(find.textContaining('Перенесено 450 Б'), findsOneWidget);
    await tap('Открыть копии');
    await tap('Восстановить');
    await tap('Отмена');
    expect(fake.last, isNull);
    await tap('Восстановить');
    await tester.tap(find.text('Восстановить').last);
    await tester.pumpAndSettle();
    expect(fake.last, BackupAction.restore);
    expect(find.text('Восстановлено на прежнее место'), findsOneWidget);
    expect(fake.saved.length, 1);
  });

  testWidgets('Tools are read-only and can be filtered', (tester) async {
    final fake = FakeStorage();
    await tester.pumpWidget(Sweep(storage: fake));
    await tester.pumpAndSettle();
    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tap('Инструменты');
    await tap('Выбрать папку');
    expect(find.text('В Корзину'), findsNothing);
    expect(find.text('Кэши Gradle'), findsOneWidget);
    await tap('Xcode  3,0 КБ');
    expect(find.text('Кэши Gradle'), findsNothing);
    expect(find.text('Сборки Xcode'), findsOneWidget);
    expect(fake.calls, 0);
  });

  testWidgets(
    'Largest files show disk usage and filter paths without trash actions',
    (tester) async {
      await tester.pumpWidget(Sweep(storage: FakeStorage()));
      await tester.pumpAndSettle();
      Future<void> tap(String text) async {
        await tester.tap(find.text(text));
        await tester.pumpAndSettle();
      }

      await tap('Крупные файлы');
      await tap('Выбрать папку');
      expect(find.text('В Корзину'), findsNothing);
      expect(find.text('На диске 4,1 КБ'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('disk.img')).dy,
        lessThan(tester.getTopLeft(find.text('a.zip')).dy),
      );
      await tap('На диске');
      expect(
        tester.getTopLeft(find.text('disk.img')).dy,
        greaterThan(tester.getTopLeft(find.text('a.zip')).dy),
      );
      await tester.enterText(find.byType(EditableText), 'ZIP');
      await tester.pumpAndSettle();
      expect(find.text('disk.img'), findsNothing);
      expect(find.text('a.zip'), findsOneWidget);
    },
  );

  test('Backup failure blocks cleanup and bypass requires opt out', () async {
    final fake = FakeStorage()..failBackup = true;
    final item = (await fake.read('/demo', ScanControl((_) {}))).entries.single;
    expect(await cleanEntry(fake, item, protect: true), Outcome.backupFailed);
    expect(fake.calls, 0);
    expect(await cleanEntry(fake, item, protect: false), Outcome.moved);
    expect(fake.calls, 1);
  });
}
