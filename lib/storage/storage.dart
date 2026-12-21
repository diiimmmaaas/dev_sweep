import '../scanner/smart.dart';
import 'backup.dart';
import '../scanner/large.dart';
import '../scanner/job.dart';
import '../scanner/tools.dart';
import '../scanner/scan.dart';

enum Outcome {
  moved('Перемещено в Корзину'),
  changed('Объект изменился или недоступен'),
  backupFailed('Копия не создана. Оригинал оставлен на месте'),
  denied('Не удалось переместить в Корзину');

  const Outcome(this.label);
  final String label;
}

enum Scope { projects, tools, large }

abstract interface class Storage {
  Future<String?> smartHome();
  Future<bool> hasAccess();
  Future<void> forgetAccess();
  Future<bool> allowCleanup(String project);
  Future<SmartReport> smart(String home, ScanControl control);
  Future<bool> backup(Entry entry);
  Future<List<Backup>> backups();
  Future<bool> manage(Backup item, BackupAction action);
  Future<LargeReport> large(String root, ScanControl control);
  Future<Inventory> tools(String root, ScanControl control);
  Future<List<int>> disk();
  Future<String?> choose(Scope scope);
  Future<Report> read(String path, ScanControl control);
  Future<bool> reveal(String path);
  Future<Outcome> trash(Entry item);
}

Future<Outcome> cleanEntry(
  Storage storage,
  Entry entry, {
  required bool protect,
}) async {
  if (entry.blocked != null) return Outcome.changed;
  if (protect) {
    try {
      if (!await storage.backup(entry)) return Outcome.backupFailed;
    } catch (_) {
      return Outcome.backupFailed;
    }
  }
  try {
    return await storage.trash(entry);
  } catch (_) {
    return Outcome.denied;
  }
}
