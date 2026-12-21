import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var root: String?
  private static func canonical(_ path: String) -> String? {
    guard let resolved = realpath(path, nil) else { return nil }
    defer { free(resolved) }
    return String(validatingUTF8: resolved)
  }

  private var readOnly = true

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
      case "choose":
        let panel = NSOpenPanel()
        let tools = call.arguments as? Bool ?? true
        panel.message = tools ? "Выберите домашнюю папку или Library для просмотра размеров. Скрытые папки можно показать через ⌘⇧." : "Выберите папку с проектами"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = "Сканировать"
        panel.beginSheetModal(for: self) { response in
          guard response == .OK, let url = panel.url else { return reply(nil) }
          self.readOnly = tools
          self.root = Self.canonical(url.path)
          reply(self.root)
        }
      case "reveal", "trash":
        guard let path = call.arguments as? String, let root = self.root,
              (path == root || path.hasPrefix(root == "/" ? "/" : root + "/")), path == Self.canonical(path)
        else { return reply(false) }
        let url = URL(fileURLWithPath: path)
        if call.method == "reveal" {
          NSWorkspace.shared.activateFileViewerSelecting([url])
          return reply(true)
        }
        let suffixes = ["/.dart_tool/flutter_build", "/build/test_cache",
          "/build/app/outputs/apk/debug/app-debug.apk", "/build/app/outputs/flutter-apk/app-debug.apk",
          "/android/app/build/outputs/apk/debug/app-debug.apk", "/node_modules/.cache"]
        guard !self.readOnly, path != root, suffixes.contains(where: { path.hasSuffix($0) }) else { return reply(false) }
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
