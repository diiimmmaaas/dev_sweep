import '../../scanner/smart.dart';
import '../../storage/backup.dart';
import '../../scanner/large.dart';
import '../../scanner/job.dart';
import '../../scanner/tools.dart';

import 'package:flutter/services.dart';

import '../../scanner/scan.dart';
import '../../storage/storage.dart';

class MacStorage implements Storage {
  @override
  Future<Inventory> tools(String root, ScanControl control) =>
      inventory(root, control);
  @override
  Future<LargeReport> large(String root, ScanControl control) async {
    return allocated(await largest(root, control));
  }

  @override
  Future<String?> smartHome() => bridge.invokeMethod<String>('smartHome');
  @override
  Future<bool> hasAccess() async =>
      await bridge.invokeMethod<bool>('hasAccess') ?? false;
  @override
  Future<void> forgetAccess() => bridge.invokeMethod<void>('forgetAccess');
  @override
  Future<bool> allowCleanup(String project) async =>
      await bridge.invokeMethod<bool>('allowCleanup', project) ?? false;
  @override
  Future<SmartReport> smart(String home, ScanControl control) async {
    final data = await analyzeHome(home, control);
    return (
      projects: data.projects,
      tools: data.tools,
      large: await allocated(data.large),
    );
  }

  Future<LargeReport> allocated(LargeReport data) async {
    final sizes = await bridge.invokeMapMethod<String, int>(
      'allocation',
      data.rows.map((e) => e.path).toList(),
    );
    return (
      tree: data.tree,
      rows: data.rows,
      checked: data.checked,
      skipped: data.skipped,
      allocated: sizes ?? <String, int>{},
    );
  }

  const MacStorage();
  @override
  Future<bool> backup(Entry entry) async {
    if (!await unchanged(entry)) return false;
    return await bridge.invokeMethod<bool>('backup', {
          'project': entry.project,
          'key': entry.key,
          'bytes': entry.bytes,
        }) ??
        false;
  }

  @override
  Future<List<Backup>> backups() async {
    final rows = await bridge.invokeListMethod<dynamic>('backups');
    return [for (final row in rows!) Backup.decode(row as Map)];
  }

  @override
  Future<bool> manage(Backup item, BackupAction action) async =>
      await bridge.invokeMethod<bool>(action.name, item.id) ?? false;
  static const bridge = MethodChannel('devsweep/storage');
  @override
  Future<List<int>> disk() async =>
      await bridge.invokeListMethod<int>('disk') ?? [0, 0];
  @override
  Future<String?> choose(Scope scope) =>
      bridge.invokeMethod<String>('choose', scope.name);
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
