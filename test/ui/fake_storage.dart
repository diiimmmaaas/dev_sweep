import 'package:dev_sweep/storage/backup.dart';
import 'package:dev_sweep/scanner/folder.dart';
import 'package:dev_sweep/scanner/large.dart';
import 'package:dev_sweep/scanner/job.dart';
import 'package:dev_sweep/scanner/tools.dart';
import 'package:dev_sweep/scanner/scan.dart';
import 'package:dev_sweep/storage/storage.dart';

class FakeStorage implements Storage {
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
  @override
  Future<LargeReport> large(String root, ScanControl control) async {
    scans++;
    return (
      tree: Folder('demo')
        ..add('archive/media/a.zip', 2000000)
        ..add('disk.img', 3000000),
      rows: [
        (path: '/demo/disk.img', bytes: 3000000),
        (path: '/demo/a.zip', bytes: 2000000),
      ],
      checked: 2,
      skipped: 0,
      allocated: {'/demo/disk.img': 4096, '/demo/a.zip': 2000000},
    );
  }

  int scans = 0;
  int calls = 0;
  bool failBackup = false;
  final saved = <Backup>[];
  BackupAction? last;
  @override
  Future<bool> backup(Entry item) async {
    if (failBackup) throw StateError('disk full');
    saved.add(Backup('id', item.path, item.bytes, DateTime(2026)));
    return true;
  }

  @override
  Future<List<Backup>> backups() async => saved;
  @override
  Future<bool> manage(Backup item, BackupAction action) async {
    last = action;
    return true;
  }

  @override
  Future<String?> choose(Scope scope) async => '/demo';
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
