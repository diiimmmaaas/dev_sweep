import '../../scanner/job.dart';
import '../../scanner/tools.dart';

import 'package:flutter/services.dart';

import '../../scanner/scan.dart';
import '../../storage/storage.dart';

class MacStorage implements Storage {
  @override
  Future<Inventory> tools(String root, ScanControl control) =>
      inventory(root, control);
  const MacStorage();
  static const bridge = MethodChannel('devsweep/storage');
  @override
  Future<List<int>> disk() async =>
      await bridge.invokeListMethod<int>('disk') ?? [0, 0];
  @override
  Future<String?> choose({bool tools = false}) =>
      bridge.invokeMethod<String>('choose', tools);
  @override
  Future<Report> read(String path, ScanControl control) => scan(path, control);
  @override
  Future<bool> reveal(String path) async =>
      await bridge.invokeMethod<bool>('reveal', path) ?? false;
  @override
  Future<Outcome> trash(Entry item) async {
    if (!await unchanged(item)) return Outcome.changed;
    final ok = await bridge.invokeMethod<bool>('trash', item.path);
    return ok == true ? Outcome.moved : Outcome.denied;
  }
}
