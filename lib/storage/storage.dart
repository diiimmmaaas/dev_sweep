import '../scanner/scan.dart';

abstract interface class Storage {
  Future<List<int>> disk();
  Future<String?> choose();
  Future<Report> read(String path);
  Future<bool> reveal(Entry item);
  Future<bool> trash(Entry item);
}
