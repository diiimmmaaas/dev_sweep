import '../scanner/job.dart';
import '../scanner/tools.dart';
import '../scanner/scan.dart';

abstract interface class Storage {
  Future<Inventory> tools(String root, ScanControl control);
  Future<List<int>> disk();
  Future<String?> choose({bool tools = false});
  Future<Report> read(String path, ScanControl control);
  Future<bool> reveal(String path);
  Future<bool> trash(Entry item);
}
