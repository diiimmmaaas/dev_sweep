import 'package:flutter/services.dart';

import '../../scanner/scan.dart';
import '../../storage/storage.dart';

class MacStorage implements Storage {
  const MacStorage();
  static const bridge = MethodChannel('devsweep/storage');
  @override
  Future<List<int>> disk() async =>
      await bridge.invokeListMethod<int>('disk') ?? [0, 0];
  @override
  Future<String?> choose() => bridge.invokeMethod<String>('choose');
  @override
  Future<Report> read(String path) => scan(path);
  @override
  Future<bool> reveal(Entry item) async =>
      await bridge.invokeMethod<bool>('reveal', item.path) ?? false;
  @override
  Future<bool> trash(Entry item) async =>
      await unchanged(item) &&
      (await bridge.invokeMethod<bool>('trash', item.path) ?? false);
}
