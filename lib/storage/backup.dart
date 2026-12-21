class Backup {
  const Backup(this.id, this.path, this.bytes, this.created);
  final String id, path;
  final int bytes;
  final DateTime created;
  factory Backup.decode(Map<dynamic, dynamic> value) => Backup(
    value['id'] as String,
    value['path'] as String,
    value['bytes'] as int,
    DateTime.fromMillisecondsSinceEpoch(value['created'] as int),
  );
}

enum BackupAction { restore, restoreElsewhere, discard }
