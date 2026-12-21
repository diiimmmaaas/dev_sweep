class Folder {
  Folder(this.name);
  final String name;
  int bytes = 0, files = 0, directBytes = 0, directFiles = 0;
  final _children = <String, Folder>{};
  Iterable<Folder> get children => _children.values;
  void add(String relativePath, int length) {
    var node = this;
    var start = 0;
    while (true) {
      node.bytes += length;
      node.files++;
      final end = relativePath.indexOf('/', start);
      if (end < 0) {
        node.directBytes += length;
        node.directFiles++;
        break;
      }
      final part = relativePath.substring(start, end);
      node = node._children.putIfAbsent(part, () => Folder(part));
      start = end + 1;
    }
  }
}
