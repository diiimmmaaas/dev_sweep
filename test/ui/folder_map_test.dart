import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dev_sweep/ui/folder_map.dart';
import 'package:dev_sweep/app.dart';

import 'fake_storage.dart';

void main() {
  test('Map areas match file lengths and do not overlap', () {
    const weights = [52, 17, 14, 9, 5, 2, 1];
    for (final bounds in [
      const Rect.fromLTWH(0, 0, 410, 158),
      const Rect.fromLTWH(5, 9, 180, 360),
    ]) {
      final tiles = partition(weights, bounds);
      expect(tiles.length, weights.length);
      for (var i = 0; i < tiles.length; i++) {
        final tile = tiles[i];
        expect(
          tile.width * tile.height,
          closeTo(bounds.width * bounds.height * weights[i] / 100, .001),
        );
        for (final other in tiles.skip(i + 1)) {
          expect(tile.overlaps(other), isFalse);
        }
      }
    }
  });
  testWidgets('Map drills down and shares one scan with largest files', (
    tester,
  ) async {
    final storage = FakeStorage();
    await tester.pumpWidget(Sweep(storage: storage));
    await tester.pumpAndSettle();
    Future<void> tap(String label) async {
      await tester.tap(find.text(label).first);
      await tester.pumpAndSettle();
    }

    await tap('Построить карту');
    expect(find.text('/demo'), findsOneWidget);
    expect(find.text('В Корзину'), findsNothing);
    await tap('archive');
    expect(find.text('/demo/archive'), findsOneWidget);
    await tap('media');
    expect(find.text('/demo/archive/media'), findsOneWidget);
    await tester.tap(find.byTooltip('На уровень выше'));
    await tester.pumpAndSettle();
    expect(find.text('/demo/archive'), findsOneWidget);
    await tap('Крупные файлы');
    expect(find.text('disk.img'), findsOneWidget);
    expect(storage.scans, 1);
    expect(storage.calls, 0);
  });
}
