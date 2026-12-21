import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var root: String?
  private let backupQueue = DispatchQueue(label: "devsweep.backups", qos: .userInitiated)

  private func backupWork(_ reply: @escaping FlutterResult, _ body: @escaping (BackupStore) throws -> Any) {
    backupQueue.async {
      do {
        let result = try body(BackupStore())
        DispatchQueue.main.async { reply(result) }
      } catch {
        let code = (error as? BackupError)?.rawValue ?? "unavailable"
        DispatchQueue.main.async { reply(FlutterError(code: code, message: nil, details: nil)) }
      }
    }
  }

  private func restore(_ id: String, alternate: Bool, reply: @escaping FlutterResult) {
    guard let snapshot = try? BackupStore().record(id) else {
      return reply(FlutterError(code: "damaged", message: nil, details: nil))
    }
    if !alternate, let root = root, !readOnly,
       snapshot.project == root || snapshot.project.hasPrefix(root + "/") {
      backupWork(reply) { store in try store.restore(id); return true }
      return
    }
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.prompt = "Восстановить"
    panel.message = alternate ? "Выберите папку для сохранения копии" :
      "Подтвердите доступ к исходной папке проекта " + snapshot.project
    if !alternate { panel.directoryURL = URL(fileURLWithPath: snapshot.project) }
    panel.beginSheetModal(for: self) { response in
      guard response == .OK, let url = panel.url else { return reply(false) }
      guard let path = BackupStore.canonical(url.path), alternate || path == snapshot.project else {
        return reply(FlutterError(code: "wrongFolder", message: nil, details: nil))
      }
      self.backupWork(reply) { store in
        try store.restore(id, into: alternate ? path : nil)
        return true
      }
    }
  }

  private var readOnly = true
  private var smart = false
  private var approvedProjects = Set<String>()
  private let bookmarkKey = "smartHomeReadOnly"
  private var scopedHome: URL?

  private func releaseHome() {
    scopedHome?.stopAccessingSecurityScopedResource()
    scopedHome = nil
    approvedProjects.removeAll()
    if smart { root = nil; smart = false }
  }

  private func remember(_ url: URL) {
    let data = try? url.bookmarkData(options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess],
                                    includingResourceValuesForKeys: nil, relativeTo: nil)
    UserDefaults.standard.set(data, forKey: bookmarkKey)
  }

  private func smartHome(_ reply: @escaping FlutterResult) {
    guard let user = getpwuid(getuid()) else {
      return reply(FlutterError(code: "home", message: nil, details: nil))
    }
    let home = String(cString: user.pointee.pw_dir)
    func accept() {
      self.approvedProjects.removeAll()
      self.smart = true
      self.readOnly = true
      self.root = home
      reply(home)
    }
    if smart && root == home { return accept() }
    var stale = false
    if let data = UserDefaults.standard.data(forKey: bookmarkKey),
       let url = try? URL(resolvingBookmarkData: data, options: [.withSecurityScope, .withoutUI],
                          relativeTo: nil, bookmarkDataIsStale: &stale),
       url.path == home, url.startAccessingSecurityScopedResource() {
      if BackupStore.canonical(home) == home {
        scopedHome = url
        if stale { remember(url) }
        return accept()
      }
      url.stopAccessingSecurityScopedResource()
    }
    let panel = NSOpenPanel()
    panel.directoryURL = URL(fileURLWithPath: home, isDirectory: true)
    panel.canChooseFiles = false
    panel.canChooseDirectories = true
    panel.prompt = "Разрешить анализ"
    panel.message = "Подтвердите домашнюю папку " + home + ". DevSweep запомнит доступ для чтения. Анализ не удаляет файлы."
    panel.beginSheetModal(for: self) { response in
      guard response == .OK, let url = panel.url else { return reply(nil) }
      guard BackupStore.canonical(url.path) == home else {
        return reply(FlutterError(code: "wrongHome", message: nil, details: nil))
      }
      self.remember(url)
      accept()
    }
  }

  private func canClean(_ project: String) -> Bool {
    guard let root = root else { return false }
    if smart { return approvedProjects.contains(project) }
    return !readOnly && (project == root || project.hasPrefix(root == "/" ? "/" : root + "/"))
  }


  override func awakeFromNib() {
    let controller = FlutterViewController()
    contentViewController = controller
    contentMinSize = NSSize(width: 830, height: 550)
    setContentSize(NSSize(width: 1040, height: 680))
    center()
    let channel = FlutterMethodChannel(name: "devsweep/storage", binaryMessenger: controller.engine.binaryMessenger)
    channel.setMethodCallHandler { [weak self] call, reply in
      guard let self = self else { return reply(nil) }
      switch call.method {
      case "disk":
        let stats = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory())
        reply([stats?[.systemSize] as? NSNumber ?? 0, stats?[.systemFreeSize] as? NSNumber ?? 0])
      case "smartHome": self.smartHome(reply)
      case "hasAccess": reply(UserDefaults.standard.data(forKey: self.bookmarkKey) != nil)
      case "forgetAccess":
        self.releaseHome()
        UserDefaults.standard.removeObject(forKey: self.bookmarkKey)
        reply(nil)
      case "allowCleanup":
        guard self.smart, let home = self.root, let project = call.arguments as? String,
              project.hasPrefix(home + "/"), BackupStore.canonical(project) == project else { return reply(false) }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.directoryURL = URL(fileURLWithPath: project, isDirectory: true)
        panel.prompt = "Разрешить очистку"
        panel.message = "Подтвердите доступ к проекту " + project
        panel.beginSheetModal(for: self) { response in
          guard response == .OK, let url = panel.url, BackupStore.canonical(url.path) == project
          else { return reply(false) }
          self.approvedProjects.insert(project)
          reply(true)
        }
      case "choose":
        let panel = NSOpenPanel()
        let mode = call.arguments as? String
        let tools = mode == "tools"
        panel.message = mode == "large" ? "Выберите папку для поиска крупных файлов, включая скрытые" : tools ? "Выберите домашнюю папку или Library для просмотра размеров. Скрытые папки можно показать через ⌘⇧." : "Выберите папку с проектами"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = "Сканировать"
        panel.beginSheetModal(for: self) { response in
          guard response == .OK, let url = panel.url else { return reply(nil) }
          self.releaseHome()
          self.readOnly = mode != "projects"
          self.root = BackupStore.canonical(url.path)
          reply(self.root)
        }
      case "backups":
        self.backupWork(reply) { store in try store.list().map { $0.summary } }
      case "backup":
        guard let args = call.arguments as? [String: Any],
              let project = args["project"] as? String, let key = args["key"] as? String,
              let bytes = args["bytes"] as? NSNumber, self.canClean(project) else {
          return reply(false)
        }
        self.backupWork(reply) { store in
          _ = try store.create(project: project, key: key, bytes: bytes.int64Value)
          return true
        }
      case "restore", "restoreElsewhere", "discard":
        guard let id = call.arguments as? String else { return reply(false) }
        if call.method == "discard" {
          self.backupWork(reply) { store in try store.discard(id); return true }
        } else {
          self.restore(id, alternate: call.method == "restoreElsewhere", reply: reply)
        }
      case "allocation":
        guard let paths = call.arguments as? [String], paths.count <= 100, let root = self.root, self.readOnly
        else { return reply(nil) }
        DispatchQueue.global(qos: .userInitiated).async {
          var sizes: [String: Int64] = [:]
          for path in paths where path.hasPrefix(root + "/") && path == BackupStore.canonical(path) {
            var info = stat()
            if lstat(path, &info) == 0 && (info.st_mode & S_IFMT) == S_IFREG {
              sizes[path] = Int64(info.st_blocks) * 512
            }
          }
          let result = sizes
          DispatchQueue.main.async { reply(result) }
        }
      case "reveal", "trash":
        guard let path = call.arguments as? String, let root = self.root,
              (path == root || path.hasPrefix(root == "/" ? "/" : root + "/")), path == BackupStore.canonical(path)
        else { return reply(false) }
        let url = URL(fileURLWithPath: path)
        if call.method == "reveal" {
          NSWorkspace.shared.activateFileViewerSelecting([url])
          return reply(true)
        }
        guard path != root,
              BackupStore.keys.contains(where: { key in
                path.hasSuffix("/" + key) && self.canClean(String(path.dropLast(key.count + 1)))
              }) else { return reply(false) }
        do {
          try FileManager.default.trashItem(at: url, resultingItemURL: nil)
          reply(true)
        } catch { reply(false) }
      default: reply(FlutterMethodNotImplemented)
      }
    }
    RegisterGeneratedPlugins(registry: controller)
    super.awakeFromNib()
  }
}
