import 'package:flutter_test/flutter_test.dart';
import 'package:dev_sweep/app.dart';
import 'package:dev_sweep/scanner/scan.dart';
import 'package:dev_sweep/storage/storage.dart';

class Fake implements Storage {
  int calls = 0;
  @override
  Future<String?> choose() async => '/demo';
  @override
  Future<List<int>> disk() async => [500, 250];
  @override
  Future<Report> read(String path) async => (
    entries: [const Entry('/demo/shop', 'build/test_cache', 450, 1)],
    projects: 1,
    skipped: 0,
  );
  @override
  Future<bool> reveal(Entry item) async => true;
  @override
  Future<bool> trash(Entry item) async {
    calls++;
    return true;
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

    await tap('Выбрать папку');
    await tap('shop');
    await tap('В Корзину');
    await tap('Отмена');
    expect(fake.calls, 0);
    await tap('В Корзину');
    await tap('Переместить в Корзину');
    expect(fake.calls, 1);
  });
}
