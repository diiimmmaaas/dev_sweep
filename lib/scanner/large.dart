import 'dart:io';

import 'folder.dart';
import 'job.dart';

typedef LargeFile = ({String path, int bytes});
typedef LargeReport = ({
  Folder tree,
  List<LargeFile> rows,
  int checked,
  int skipped,
  Map<String, int> allocated,
});

Future<LargeReport> largest(
  String root,
  ScanControl control, {
  List<String>? folders,
}) => runScan<LargeReport>((port) async {
  if (root == '/' || Directory(root).resolveSymbolicLinksSync() != root) {
    throw const FileSystemException('Choose a directory below the volume root');
  }
  final tree = Folder(root.split("/").last);
  final rows = <LargeFile>[];
  var checked = 0, skipped = 0;
  for (final path in folders ?? [root]) {
    try {
      if ((folders != null && Directory(path).parent.path != root) ||
          Directory(path).resolveSymbolicLinksSync() != path) {
        skipped++;
        continue;
      }
    } on FileSystemException {
      skipped++;
      continue;
    }
    await for (final child
        in Directory(path)
            .list(recursive: true, followLinks: false)
            .handleError((Object error) {
              skipped++;
            })) {
      if (child is! File) continue;
      final stat = child.statSync();
      if (stat.type != FileSystemEntityType.file) {
        skipped++;
        continue;
      }
      tree.add(child.path.substring(root.length + 1), stat.size);
      checked++;
      if (checked % 4096 == 0) {
        port.send('Проверено файлов — $checked');
      }
      if (stat.size <= 0 ||
          rows.length == 100 && rows.last.bytes >= stat.size) {
        continue;
      }
      final index = rows.indexWhere((f) => f.bytes < stat.size);
      rows.insert(index < 0 ? rows.length : index, (
        path: child.path,
        bytes: stat.size,
      ));
      if (rows.length > 100) rows.removeLast();
    }
  }
  return (
    tree: tree,
    rows: rows,
    checked: checked,
    skipped: skipped,
    allocated: <String, int>{},
  );
}, control);
