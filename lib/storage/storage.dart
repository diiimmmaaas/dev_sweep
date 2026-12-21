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

abstract interface class Storage {
  Future<Inventory> tools(String root, ScanControl control);
  Future<List<int>> disk();
  Future<String?> choose({bool tools = false});
  Future<Report> read(String path, ScanControl control);
  Future<bool> reveal(String path);
  Future<Outcome> trash(Entry item);
}
