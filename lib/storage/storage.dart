import '../scanner/large.dart';
import '../scanner/job.dart';
import '../scanner/tools.dart';
import '../scanner/scan.dart';

enum Outcome {
  moved('Перемещено в Корзину'),
  changed('Объект изменился или недоступен'),
  denied('Не удалось переместить в Корзину');

  const Outcome(this.label);
  final String label;
}

enum Scope { projects, tools, large }

abstract interface class Storage {
  Future<LargeReport> large(String root, ScanControl control);
  Future<Inventory> tools(String root, ScanControl control);
  Future<List<int>> disk();
  Future<String?> choose(Scope scope);
  Future<Report> read(String path, ScanControl control);
  Future<bool> reveal(String path);
  Future<Outcome> trash(Entry item);
}
