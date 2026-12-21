import 'dart:io';

import 'job.dart';

enum Tool {
  gradle('Gradle'),
  xcode('Xcode'),
  android('Android'),
  packages('Пакеты'),
  editors('Редакторы');

  const Tool(this.label);
  final String label;
}

class Location {
  const Location(this.tool, this.key, this.title, this.effect);
  final Tool tool;
  final String key, title, effect;
}

const locations = [
  Location(
    Tool.gradle,
    '.gradle/caches',
    'Кэши Gradle',
    'Для следующей сборки могут понадобиться сеть и повторная компиляция.',
  ),
  Location(
    Tool.gradle,
    '.gradle/wrapper/dists',
    'Версии Gradle',
    'Wrapper загружает нужную версию при запуске проекта.',
  ),
  Location(
    Tool.android,
    '.android/avd',
    'Данные эмуляторов',
    'Здесь хранятся приложения и авторизации. Управляйте устройствами через Device Manager.',
  ),
  Location(
    Tool.android,
    'Library/Android/sdk/system-images',
    'Образы Android',
    'Проверьте используемые версии в Device Manager перед удалением через SDK Manager.',
  ),
  Location(
    Tool.android,
    'Library/Android/sdk/ndk',
    'Android NDK',
    'Для сборок с нативным кодом могут требоваться конкретные версии NDK.',
  ),
  Location(
    Tool.xcode,
    'Library/Developer/Xcode/DerivedData',
    'Сборки Xcode',
    'Повторная сборка и индексация займут время. Сохраните нужные результаты сборок.',
  ),
  Location(
    Tool.xcode,
    'Library/Developer/Xcode/iOS DeviceSupport',
    'Поддержка iPhone',
    'Эти файлы используются при отладке на физических устройствах.',
  ),
  Location(
    Tool.xcode,
    'Library/Developer/CoreSimulator/Devices',
    'Устройства iOS',
    'Данные приложений и настройки симуляторов. Проверяйте устройства в Xcode.',
  ),
  Location(
    Tool.packages,
    'Library/Caches/CocoaPods',
    'CocoaPods',
    'Для повторной установки зависимостей может понадобиться интернет.',
  ),
  Location(
    Tool.packages,
    'Library/Caches/org.swift.swiftpm',
    'Swift Package Manager',
    'Содержит локальные копии пакетов Swift. Повторная загрузка потребует сети.',
  ),
  Location(
    Tool.packages,
    '.npm/_cacache',
    'npm',
    'Кэш загруженных пакетов. Установка без сети может стать недоступна.',
  ),
  Location(
    Tool.editors,
    'Library/Application Support/Cursor/CachedData',
    'Cursor',
    'Скомпилированный код редактора. После очистки первый запуск займёт больше времени.',
  ),
  Location(
    Tool.editors,
    'Library/Application Support/Code/CachedData',
    'VS Code',
    'Кэш редактора. Первый запуск после очистки займёт больше времени.',
  ),
  Location(
    Tool.editors,
    '.dartServer/.analysis-driver',
    'Анализатор Dart',
    'При следующем открытии проектов потребуется повторный анализ кода.',
  ),
];

typedef Usage = ({
  Location location,
  String path,
  int bytes,
  int files,
  DateTime latest,
});
typedef Inventory = ({List<Usage> rows, int skipped});

String relativeTarget(String root, String key) {
  final segments = key.split('/');
  for (var i = segments.length - 1; i > 0; i--) {
    if (root.endsWith('/${segments.take(i).join('/')}')) {
      return segments.skip(i).join('/');
    }
  }
  return key;
}

Future<Inventory> inventory(String root, [ScanControl? control]) =>
    runScan<Inventory>((port) async {
      final rows = <Usage>[];
      var skipped = 0;
      for (final location in locations) {
        final key = relativeTarget(root, location.key);
        final path = root.endsWith('/${location.key}') ? root : '$root/$key';
        final folder = Directory(path);
        try {
          if (!folder.existsSync()) continue;
          if (folder.resolveSymbolicLinksSync() != path) {
            skipped++;
            continue;
          }
          port.send('Проверяем ${location.title}…');
          var bytes = 0, files = 0;
          var latest = DateTime.fromMillisecondsSinceEpoch(0);
          await for (final child
              in folder.list(recursive: true, followLinks: false).handleError((
                Object error,
              ) {
                skipped++;
              })) {
            if (child is! File) continue;
            final stat = child.statSync();
            if (stat.type != FileSystemEntityType.file) {
              skipped++;
              continue;
            }
            bytes += stat.size;
            files++;
            if (files % 4096 == 0) {
              port.send('${location.title} · файлов $files');
            }
            if (stat.modified.isAfter(latest)) latest = stat.modified;
          }
          if (files > 0) {
            rows.add((
              location: location,
              path: path,
              bytes: bytes,
              files: files,
              latest: latest,
            ));
          }
        } on FileSystemException {
          skipped++;
        }
      }
      rows.sort((a, b) => b.bytes.compareTo(a.bytes));
      return (rows: rows, skipped: skipped);
    }, control);
