import 'job.dart';

import 'dart:io';
import 'dart:isolate';

enum Kind {
  flutter(
    'Flutter',
    'Кэш сборки и тестов создастся заново при следующем запуске.',
  ),
  apk(
    'Debug APK',
    'Отладочный установщик можно собрать заново. Релизы исключены.',
  ),
  web('Node.js', 'Инструменты проекта заново создадут кэш при сборке.');

  const Kind(this.label, this.info);
  final String label, info;
}

const rules = {
  '.dart_tool/flutter_build': Kind.flutter,
  'build/test_cache': Kind.flutter,
  'build/app/outputs/apk/debug/app-debug.apk': Kind.apk,
  'build/app/outputs/flutter-apk/app-debug.apk': Kind.apk,
  'android/app/build/outputs/apk/debug/app-debug.apk': Kind.apk,
  'node_modules/.cache': Kind.web,
};

class Entry {
  const Entry(
    this.project,
    this.key,
    this.bytes,
    this.signature, {
    this.blocked,
  });
  final String? blocked;
  final String project, key;
  final int bytes, signature;
  String get path => '$project/$key';
  Kind get kind => rules[key]!;
  String get name => project.split('/').last;
}

typedef Report = ({List<Entry> entries, int skipped, int projects});

Entry? inspect(String project, String key) {
  final kind = rules[key];
  if (kind == null ||
      Directory(project).resolveSymbolicLinksSync() != project) {
    return null;
  }
  final marker = kind == Kind.web || key.startsWith('android/')
      ? 'package.json'
      : 'pubspec.yaml';
  if (FileSystemEntity.typeSync('$project/$marker', followLinks: false) !=
      FileSystemEntityType.file) {
    return null;
  }
  final path = '$project/$key';
  final entity = kind == Kind.apk ? File(path) : Directory(path);
  if (!entity.existsSync() || entity.resolveSymbolicLinksSync() != path) {
    return null;
  }
  var bytes = 0;
  var signature = 0;
  final cutoff = DateTime.now().subtract(const Duration(minutes: 15));
  String? blocked;
  void add(FileSystemEntity item) {
    if (item is Link) throw const FileSystemException('Symbolic link');
    final stat = item.statSync();
    if (stat.type == FileSystemEntityType.notFound ||
        item.path.endsWith('/.git')) {
      throw const FileSystemException('Unsafe tree');
    }
    if (item is File) {
      bytes += stat.size;
      if (item.path.endsWith('.lock')) blocked = 'Найден файл блокировки';
      if (stat.modified.isAfter(cutoff)) {
        blocked ??= 'Изменялось за последние 15 минут';
      }
    }
    signature ^= Object.hash(
      item.path,
      stat.size,
      stat.modified.microsecondsSinceEpoch,
      stat.changed.microsecondsSinceEpoch,
    );
  }

  add(entity);
  if (entity is Directory) {
    for (final child in entity.listSync(recursive: true, followLinks: false)) {
      add(child);
    }
  }
  return bytes > 0
      ? Entry(project, key, bytes, signature, blocked: blocked)
      : null;
}

Report scanSync(String root, [SendPort? port]) {
  final entries = <Entry>[];
  var skipped = 0, projects = 0;
  void visit(Directory dir, int depth) {
    try {
      final contents = dir.listSync(followLinks: false);
      final names = contents
          .whereType<File>()
          .map((f) => f.path.split('/').last)
          .toSet();
      if (names.contains('pubspec.yaml') || names.contains('package.json')) {
        projects++;
        port?.send('Проект $projects · ${dir.path.split('/').last}');
        for (final key in rules.keys) {
          try {
            final item = inspect(dir.path, key);
            if (item != null) entries.add(item);
          } on FileSystemException {
            skipped++;
          }
        }
      }
      if (depth >= 3) return;
      for (final child in contents.whereType<Directory>()) {
        final name = child.path.split('/').last;
        if (name.startsWith('.') ||
            name.endsWith('.app') ||
            {
              'node_modules',
              'build',
              'Pods',
              'Library',
              'vendor',
              'DerivedData',
              'target',
            }.contains(name)) {
          continue;
        }
        visit(child, depth + 1);
      }
    } on FileSystemException {
      skipped++;
    }
  }

  visit(Directory(root), 0);
  entries.sort((a, b) => b.bytes.compareTo(a.bytes));
  return (entries: entries, skipped: skipped, projects: projects);
}

Future<Report> scan(String root, [ScanControl? control]) =>
    runScan<Report>((port) => scanSync(root, port), control);

Future<bool> unchanged(Entry item) => Isolate.run(() {
  try {
    final next = inspect(item.project, item.key);
    return item.blocked == null &&
        next?.blocked == null &&
        next?.bytes == item.bytes &&
        next?.signature == item.signature;
  } on FileSystemException {
    return false;
  }
});
