import Foundation

func run() throws {
  let fm = FileManager.default
  let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try fm.createDirectory(at: root, withIntermediateDirectories: false)
  defer { try? fm.removeItem(at: root) }
  let project = BackupStore.canonical(root.path)!
  let base = root.appendingPathComponent("vault")
  let key = "build/test_cache"
  let folder = root.appendingPathComponent(key)
  let file = folder.appendingPathComponent("nested/.hidden")
  try fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
  try Data("data".utf8).write(to: file)
  let store = try BackupStore(base: base)
  let record = try store.create(project: project,key: key,bytes: 4)
  try fm.removeItem(at: folder.deletingLastPathComponent())
  let reopened = try BackupStore(base: base)
  let ids = try reopened.list().map { $0.id }
  precondition(ids == [record.id])
  try reopened.restore(record.id)
  let recovered = try Data(contentsOf: file)
  precondition(recovered == Data("data".utf8))
  try Data("keep".utf8).write(to: file)
  do { try reopened.restore(record.id); fatalError("overwrite") } catch BackupError.conflict {}
  let unchanged = try Data(contentsOf: file)
  precondition(unchanged == Data("keep".utf8))
  try reopened.restore(record.id, into: project)
  let other = try Data(contentsOf: root.appendingPathComponent("test_cache/nested/.hidden"))
  precondition(other == recovered)
  let payload = base.appendingPathComponent(record.id + "/payload/nested/.hidden")
  try Data("bad!".utf8).write(to: payload)
  try fm.removeItem(at: folder)
  do { try reopened.restore(record.id); fatalError("corruption") } catch BackupError.damaged {}
  precondition(!fm.fileExists(atPath: folder.path))
  try fm.createSymbolicLink(at: folder, withDestinationURL: base)
  do { _ = try store.create(project: project,key:key,bytes:4); fatalError("link") } catch BackupError.unsafe {}
  do { _ = try store.record("../unsafe"); fatalError("path") } catch BackupError.unsafe {}
  let apk = "build/app/outputs/flutter-apk/app-debug.apk"
  let target = root.appendingPathComponent(apk)
  try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories:true)
  try Data("file".utf8).write(to:target)
  let single = try store.create(project:project,key:apk,bytes:4)
  try fm.removeItem(at:target)
  try reopened.restore(single.id)
  let restored = try Data(contentsOf:target)
  precondition(restored == Data("file".utf8))
}
try run()
