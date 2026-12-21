import 'dart:io';

import 'job.dart';
import 'scan.dart';
import 'tools.dart';
import 'large.dart';

typedef SmartReport = ({Report projects, Inventory tools, LargeReport large});
const workspaces = [
  'Work',
  'Projects',
  'Developer',
  'Development',
  'Code',
  'Dev',
  'Repos',
  'Sites',
  'StudioProjects',
  'AndroidStudioProjects',
  'FlutterProjects',
  'IdeaProjects',
  'GitHub',
];

Future<SmartReport> analyzeHome(String home, ScanControl control) async {
  control.progress('1 из 3 · Ищем проекты…');
  final result = await runScan((port) {
    if (home == '/' || Directory(home).resolveSymbolicLinksSync() != home) {
      throw const FileSystemException('Invalid home');
    }
    final folders = <String>[], entries = <Entry>[];
    var projects = 0, skipped = 0;
    for (final name in workspaces) {
      final path = '$home/$name';
      try {
        final dir = Directory(path);
        if (!dir.existsSync()) continue;
        if (dir.resolveSymbolicLinksSync() != path) {
          skipped++;
          continue;
        }
        folders.add(path);
        final data = scanSync(path, port);
        projects += data.projects;
        skipped += data.skipped;
        entries.addAll(data.entries);
      } on FileSystemException {
        skipped++;
      }
    }
    entries.sort((a, b) => b.bytes.compareTo(a.bytes));
    return (
      folders: folders,
      report: (projects: projects, skipped: skipped, entries: entries),
    );
  }, control);
  control.progress('2 из 3 · Проверяем среду разработки…');
  final tools = await inventory(home, control);
  control.progress('3 из 3 · Ищем крупные файлы в рабочих папках…');
  final large = await largest(home, control, folders: result.folders);
  return (projects: result.report, tools: tools, large: large);
}
