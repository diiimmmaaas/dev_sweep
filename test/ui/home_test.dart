import 'package:dev_sweep/scanner/job.dart';
import 'package:dev_sweep/scanner/tools.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dev_sweep/app.dart';
import 'package:dev_sweep/scanner/scan.dart';
import 'package:dev_sweep/storage/storage.dart';

class Fake implements Storage {
  @override
  Future<Inventory> tools(String root, ScanControl control) async => (
    rows: [
      for (final loc in locations)
        (
          location: loc,
          path: '/demo/${loc.key}',
          bytes: 1000,
          files: 1,
          latest: DateTime(2026),
        ),
    ],
    skipped: 0,
  );
  int calls = 0;
  @override
  Future<String?> choose({bool tools = false}) async => '/demo';
  @override
  Future<List<int>> disk() async => [500, 250];
  @override
  Future<Report> read(String path, ScanControl control) async => (
    entries: [const Entry('/demo/shop', 'build/test_cache', 450, 1)],
    projects: 1,
    skipped: 0,
  );
  @override
  Future<bool> reveal(String path) async => true;
  @override
  Future<Outcome> trash(Entry item) async {
    calls++;
    return Outcome.moved;
  }
}

void main() {
  testWidgets('Trash needs an explicit confirmation', (tester) async {
    final fake = Fake();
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
    await tap('Журнал');
    expect(find.text('Перемещено в Корзину'), findsOneWidget);
    expect(find.text('/demo/shop/build/test_cache'), findsOneWidget);
    expect(find.textContaining('Перенесено 450 Б'), findsOneWidget);
  });

  testWidgets('Tools are read-only and can be filtered', (tester) async {
    final fake = Fake();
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
}
