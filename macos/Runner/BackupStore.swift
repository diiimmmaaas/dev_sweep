import Foundation
import CryptoKit

enum BackupError: String, Error {
  case conflict, damaged, unavailable, unsafe
}

struct Snapshot: Codable {
  let id: String
  let project: String
  let key: String
  let created: Date
  let bytes: Int64
  let digest: Data

  var path: String { project + "/" + key }
  var summary: [String: Any] {
    ["id": id, "path": path, "bytes": bytes,
     "created": Int64(created.timeIntervalSince1970 * 1000)]
  }
}

struct BackupStore {
  static let keys = [
    ".dart_tool/flutter_build", "build/test_cache",
    "build/app/outputs/apk/debug/app-debug.apk", "build/app/outputs/flutter-apk/app-debug.apk",
    "android/app/build/outputs/apk/debug/app-debug.apk", "node_modules/.cache"
  ]
  private let fm = FileManager.default
  private let base: URL

  init(base: URL? = nil) throws {
    let directory = try base ?? FileManager.default.url(
      for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
    ).appendingPathComponent("DevSweep/Backups")
    try fm.createDirectory(at: directory, withIntermediateDirectories: true,
                           attributes: [.posixPermissions: 0o700])
    guard let path = Self.canonical(directory.path) else { throw BackupError.unsafe }
    self.base = URL(fileURLWithPath: path, isDirectory: true)
  }

  static func canonical(_ path: String) -> String? {
    guard !path.utf8.contains(0), let resolved = realpath(path, nil) else { return nil }
    defer { free(resolved) }
    return String(validatingUTF8: resolved)
  }

  private func checkedFolder(_ id: String) throws -> URL {
    guard UUID(uuidString: id)?.uuidString == id else { throw BackupError.unsafe }
    let folder = base.appendingPathComponent(id)
    guard Self.canonical(folder.path) == folder.path else { throw BackupError.unsafe }
    return folder
  }

  func record(_ id: String) throws -> Snapshot {
    let file = try checkedFolder(id).appendingPathComponent("snapshot.json")
    guard Self.canonical(file.path) == file.path else { throw BackupError.damaged }
    let value = try JSONDecoder().decode(Snapshot.self, from: Data(contentsOf: file))
    guard value.id == id, Self.keys.contains(value.key), value.project.hasPrefix("/"),
          !value.project.utf8.contains(0) else { throw BackupError.damaged }
    return value
  }

  func list() throws -> [Snapshot] {
    try fm.contentsOfDirectory(atPath: base.path)
      .filter { UUID(uuidString: $0) != nil }
      .compactMap { try? record($0) }
      .sorted { $0.created > $1.created }
  }

  private func measure(_ root: URL) throws -> (digest: Data, bytes: Int64) {
    var hash = SHA256()
    var total: Int64 = 0
    func visit(_ url: URL, _ relative: String) throws {
      var st = stat()
      guard lstat(url.path, &st) == 0 else { throw BackupError.unavailable }
      let type = st.st_mode & S_IFMT
      guard type == S_IFREG || type == S_IFDIR else { throw BackupError.unsafe }
      hash.update(data: Data("\(type):\(relative.utf8.count):\(relative)".utf8))
      if type == S_IFDIR {
        for name in try fm.contentsOfDirectory(atPath: url.path).sorted() {
          try visit(url.appendingPathComponent(name), relative + "/" + name)
        }
      } else {
        hash.update(data: Data(":\(st.st_size):".utf8))
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        var length: Int64 = 0
        while let chunk = try file.read(upToCount: 1024 * 1024), !chunk.isEmpty {
          length += Int64(chunk.count)
          hash.update(data: chunk)
        }
        guard length == st.st_size else { throw BackupError.damaged }
        total += length
      }
    }
    try visit(root, "")
    return (Data(hash.finalize()), total)
  }

  private func publish(_ staged: URL, to destination: URL) throws {
    guard renamex_np(staged.path, destination.path, UInt32(RENAME_EXCL)) == 0 else {
      throw errno == EEXIST ? BackupError.conflict : BackupError.unavailable
    }
  }

  func create(project: String, key: String, bytes: Int64) throws -> Snapshot {
    let path = project + "/" + key
    guard Self.keys.contains(key), Self.canonical(path) == path,
          !path.hasPrefix(base.path + "/"), !base.path.hasPrefix(path + "/") else {
      throw BackupError.unsafe
    }
    let source = URL(fileURLWithPath: path)
    let id = UUID().uuidString
    let stage = base.appendingPathComponent(".partial-" + id)
    try fm.createDirectory(at: stage, withIntermediateDirectories: false)
    defer { try? fm.removeItem(at: stage) }
    let copy = stage.appendingPathComponent("payload")
    let original = try measure(source)
    guard original.bytes == bytes else { throw BackupError.damaged }
    try fm.copyItem(at: source, to: copy)
    guard try measure(copy) == original else { throw BackupError.damaged }
    let snapshot = Snapshot(id: id, project: project, key: key, created: Date(),
                            bytes: bytes, digest: original.digest)
    try JSONEncoder().encode(snapshot).write(to: stage.appendingPathComponent("snapshot.json"), options: .atomic)
    try publish(stage, to: base.appendingPathComponent(id))
    return snapshot
  }

  func restore(_ id: String, into alternate: String? = nil) throws {
    let snapshot = try record(id)
    let source = try checkedFolder(id).appendingPathComponent("payload")
    let project = alternate ?? snapshot.project
    guard Self.canonical(project) == project, !project.hasPrefix(base.path + "/"),
          project != base.path else { throw BackupError.unsafe }
    guard try measure(source) == (snapshot.digest, snapshot.bytes) else { throw BackupError.damaged }
    var folder = URL(fileURLWithPath: project, isDirectory: true)
    let parts = snapshot.key.components(separatedBy: "/")
    if alternate == nil {
      for name in parts.dropLast() {
        folder.appendPathComponent(name, isDirectory: true)
        if mkdir(folder.path, 0o755) != 0 && errno != EEXIST { throw BackupError.unavailable }
        guard Self.canonical(folder.path) == folder.path else { throw BackupError.unsafe }
      }
    }
    let destination = folder.appendingPathComponent(parts.last!)
    var info = stat()
    guard lstat(destination.path, &info) != 0 && errno == ENOENT else { throw BackupError.conflict }
    let stage = folder.appendingPathComponent(".devsweep-" + UUID().uuidString)
    defer { try? fm.removeItem(at: stage) }
    try fm.copyItem(at: source, to: stage)
    guard try measure(stage) == (snapshot.digest, snapshot.bytes) else { throw BackupError.damaged }
    try publish(stage, to: destination)
  }

  func discard(_ id: String) throws {
    _ = try record(id)
    try fm.trashItem(at: checkedFolder(id), resultingItemURL: nil)
  }
}
